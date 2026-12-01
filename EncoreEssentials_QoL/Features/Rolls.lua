-- Encore-QoL: "Who rolled what". Puts a count on the Need, Greed, Pass (and Disenchant or Transmog) buttons of
-- the game's group loot roll frames, and hovering a button lists who picked it, what each rolled and who won.
-- The game closes its frame when you pick, so a copy can stay in its place until the roll ends. It reads the
-- game's loot history where there is one and the loot roll chat lines otherwise (with the client's own text, so
-- any language works).
local _, ns = ...
local Q = ns.QoL

local CHOICE = {
    need = { text = "Need", icon = "Interface\\Buttons\\UI-GroupLoot-Dice-Up", color = { 0.25, 0.9, 0.3 }, order = 1 },
    greed = { text = "Greed", icon = "Interface\\Buttons\\UI-GroupLoot-Coin-Up", color = { 1, 0.82, 0 }, order = 2 },
    de = { text = "Disenchant", icon = "Interface\\Buttons\\UI-GroupLoot-DE-Up", color = { 0.7, 0.5, 1 }, order = 3 },
    pass = { text = "Pass", icon = "Interface\\Buttons\\UI-GroupLoot-Pass-Up", color = { 0.6, 0.6, 0.6 }, order = 5 },
    transmog = { text = "Transmog", icon = "Interface\\Buttons\\UI-GroupLoot-Coin-Up", color = { 0.95, 0.5, 0.95 }, order = 4 },
}

-- Turns a game format string ("%s has selected Need for: %s", "%1$s ...") into a Lua pattern and the order of its
-- values, so the same code reads every client language.
-- Newer clients start each roll line with a loot history link: "|HlootHistory:%d|h[Loot]|h: ". It carries an
-- extra number, so it's taken off both the format and the chat line before matching.
local function stripHistory(text, isFormat)
    if isFormat then return (text:gsub("^|HlootHistory:%%d|h.-|h:?%s*", "")) end
    return (text:gsub("^|HlootHistory:%d+|h.-|h:?%s*", ""))
end

local function pattern(fmt)
    if type(fmt) ~= "string" or fmt == "" then return nil end
    fmt = stripHistory(fmt, true)
    local order, n = {}, 0
    local p = fmt:gsub("[%%%(%)%.%+%-%*%?%[%]%^%$]", "%%%0")
    p = p:gsub("%%%%(%d)%%%$([sd])", function(i, k)
        order[#order + 1] = tonumber(i)
        return k == "d" and "(%d+)" or "(.+)"
    end)
    p = p:gsub("%%%%([sd])", function(k)
        n = n + 1
        order[#order + 1] = n
        return k == "d" and "(%d+)" or "(.+)"
    end)
    return "^" .. p .. "$", order
end

-- { global name, what it means, which values: player, item, roll }
local LINES = {
    { "LOOT_ROLL_NEED", "need", { "who", "item" } },
    { "LOOT_ROLL_GREED", "greed", { "who", "item" } },
    { "LOOT_ROLL_DISENCHANT", "de", { "who", "item" } },
    { "LOOT_ROLL_PASSED", "pass", { "who", "item" } },
    { "LOOT_ROLL_PASSED_AUTO", "pass", { "who", "item" } },
    { "LOOT_ROLL_PASSED_AUTO_FEMALE", "pass", { "who", "item" } },
    { "LOOT_ROLL_NEED_SELF", "need", { "item" }, self = true },
    { "LOOT_ROLL_GREED_SELF", "greed", { "item" }, self = true },
    { "LOOT_ROLL_DISENCHANT_SELF", "de", { "item" }, self = true },
    { "LOOT_ROLL_PASSED_SELF", "pass", { "item" }, self = true },
    { "LOOT_ROLL_PASSED_SELF_AUTO", "pass", { "item" }, self = true },
    { "LOOT_ROLL_ROLLED_NEED", "rolled", { "roll", "item", "who" }, choice = "need" },
    { "LOOT_ROLL_ROLLED_GREED", "rolled", { "roll", "item", "who" }, choice = "greed" },
    { "LOOT_ROLL_ROLLED_DE", "rolled", { "roll", "item", "who" }, choice = "de" },
    { "LOOT_ROLL_WON", "won", { "who", "item" } },
    { "LOOT_ROLL_YOU_WON", "won", { "item" }, self = true },
    { "LOOT_ROLL_ALL_PASSED", "allpassed", { "item" } },
}
local parsers
local function buildParsers()
    parsers = {}
    for _, l in ipairs(LINES) do
        local p, order = pattern(_G[l[1]])
        if p then parsers[#parsers + 1] = { pat = p, order = order, kind = l[2], fields = l[3], self = l.self, choice = l.choice } end
    end
    -- Longest first, so "automatically passed on" is tried before "passed on".
    table.sort(parsers, function(a, b) return #a.pat > #b.pat end)
end

local function parse(msg, loose)
    if not parsers then buildParsers() end
    msg = stripHistory(msg)
    for _, p in ipairs(parsers) do
        local pat = p.pat
        -- Second try: the line may carry extra text around it (a timestamp, a link, another prefix).
        if loose then pat = pat:sub(2, -2) end
        local caps = { msg:match(pat) }
        if caps[1] then
            local out = { kind = p.kind, choice = p.choice }
            -- order[c] = which value of the format the c-th capture is
            for c, arg in ipairs(p.order) do
                local field = p.fields[arg]
                if field then out[field] = caps[c] end
            end
            -- Whatever the order, the item is the value with an item link in it.
            if not (out.item and out.item:find("item:", 1, true)) then
                for _, v in ipairs(caps) do if v:find("item:", 1, true) then out.item = v end end
            end
            if p.self then out.who = Q.FullName("player") end
            if out.who then out.who = Ambiguate(out.who, "none") end
            out.roll = tonumber(out.roll)
            if out.who then out.who = out.who:gsub("^.*|h:?%s*", ""):gsub("^%[[%d:%s]+[AaPp]?[Mm]?%]%s*", "") end
            return out
        end
    end
    if not loose then return parse(msg, true) end
end

local recent = {} -- last loot chat lines with an item, for /eqol rolls

local function itemID(link) return link and tonumber(link:match("item:(%d+)")) end

---------------------------------------------------------------------------
-- Rolls: one per rollID while the game shows it, kept a while after it ends.
---------------------------------------------------------------------------
local rolls = {}   -- rollID -> roll
local order = {}   -- open rolls, oldest first

local function roster()
    local list = {}
    local function add(unit)
        local name = Q.FullName(unit)
        if name then
            local _, class = UnitClass(unit)
            list[name] = class or false
        end
    end
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do add("raid" .. i) end
    else
        add("player")
        for i = 1, GetNumSubgroupMembers() do add("party" .. i) end
    end
    return list
end

-- The roll a chat line belongs to: same item, oldest first, preferring one where this player hasn't chosen yet.
local function rollFor(link, who)
    local id = itemID(link)
    local fallback
    for _, r in ipairs(order) do
        if r.itemID == id and not r.over then
            if not who or not r.players[who] then return r end
            fallback = fallback or r
        end
    end
    if fallback then return fallback end
    -- Results can arrive just after the game closes the roll.
    for i = #order, 1, -1 do
        local r = order[i]
        if r.itemID == id then return r end
    end
end

---------------------------------------------------------------------------
-- Counts on the game's roll buttons, and a tooltip on each that lists who picked it
---------------------------------------------------------------------------
local UI = _G.EncoreEssentials.UI
local CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local feature

local function me() return Q.FullName("player") end

-- Every group loot roll frame the game has made so far.
local function eachLootFrame(fn)
    local seen = {}
    local container = _G.GroupLootContainer
    if type(container) == "table" and type(container.rollFrames) == "table" then
        for _, fr in pairs(container.rollFrames) do
            if type(fr) == "table" and fr.IsShown and not seen[fr] then seen[fr] = true fn(fr) end
        end
    end
    for i = 1, tonumber(NUM_GROUP_LOOT_FRAMES) or 4 do
        local fr = _G["GroupLootFrame" .. i]
        if type(fr) == "table" and fr.IsShown and not seen[fr] then seen[fr] = true fn(fr) end
    end
end

local function lootFrameFor(rollID)
    local found
    eachLootFrame(function(fr)
        if not found and fr.rollID == rollID and fr:IsShown() then found = fr end
    end)
    return found
end

-- Each roll button of a game frame with the choice it stands for. Clients name them differently, and any of
-- them can be missing.
local function rollButtons(fr)
    local name = fr.GetName and fr:GetName()
    local list, seen = {}, {}
    local function add(b, choice)
        if type(b) == "table" and b.HookScript and not seen[b] then
            seen[b] = true
            list[#list + 1] = { b = b, choice = choice }
        end
    end
    add(fr.NeedButton, "need")
    add(fr.GreedButton, "greed")
    add(fr.DisenchantButton, "de")
    add(fr.TransmogButton, "transmog")
    add(fr.PassButton, "pass")
    if name then
        add(_G[name .. "RollButton"], "need")
        add(_G[name .. "NeedButton"], "need")
        add(_G[name .. "GreedButton"], "greed")
        add(_G[name .. "DisenchantButton"], "de")
        add(_G[name .. "PassButton"], "pass")
    end
    return list
end

local function tally(r)
    local n = {}
    for _, p in pairs(r.players) do
        if p.choice then n[p.choice] = (n[p.choice] or 0) + 1 end
    end
    return n
end

-- Group members who haven't picked yet (empty once the roll is decided).
local function waitingFor(r)
    local list = {}
    if r.over or r.winner or r.allPassed then return list end
    if r.history then
        for who in pairs(r.waiting or {}) do list[#list + 1] = who end
    else
        for who in pairs(roster()) do if not r.players[who] then list[#list + 1] = who end end
    end
    table.sort(list)
    return list
end

local function classColor(class)
    local c = class and (CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS)[class]
    return c and { c.r, c.g, c.b } or UI.INK
end

-- The copper count badge on a button's bottom-right corner. Hidden at 0.
local function badge(b)
    if b.encoreBadge then return b.encoreBadge end
    local f = CreateFrame("Frame", nil, b)
    f:SetFrameLevel(b:GetFrameLevel() + 5)
    f:SetPoint("CENTER", b, "BOTTOMRIGHT", -3, 4)
    f.edge = f:CreateTexture(nil, "BACKGROUND")
    f.edge:SetPoint("CENTER")
    f.edge:SetColorTexture(0.12, 0.06, 0.02, 1)
    f.fill = f:CreateTexture(nil, "ARTWORK")
    f.fill:SetPoint("CENTER")
    local c = UI.COPPER
    UI.Fade(f.fill, "VERTICAL", c[1] * 0.8, c[2] * 0.7, c[3] * 0.5, 1,
        math.min(1, c[1] * 1.05), math.min(1, c[2] * 1.2), math.min(1, c[3] * 1.6), 1)
    if f.CreateMaskTexture and f.fill.AddMaskTexture then
        for _, t in ipairs({ f.edge, f.fill }) do
            local m = f:CreateMaskTexture()
            m:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            m:SetAllPoints(t)
            t:AddMaskTexture(m)
        end
    end
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.text:SetPoint("CENTER", 0.5, 0)
    f.text:SetTextColor(0.1, 0.05, 0.01)
    f.text:SetShadowOffset(0, 0)
    b.encoreBadge = f
    return f
end

local function setBadge(b, n)
    if not n or n <= 0 then
        if b.encoreBadge then b.encoreBadge:Hide() end
        return
    end
    local f = badge(b)
    local size = n >= 10 and 19 or 16
    f:SetSize(size, size)
    f.edge:SetSize(size, size)
    f.fill:SetSize(size - 2, size - 2)
    f.text:SetText(tostring(n))
    f:Show()
end

-- Tooltip for one button: who picked it (class coloured), their roll, the winner, and who is still choosing.
local function showTip(owner, r, choice)
    local c = CHOICE[choice]
    if not c then return end
    local list = {}
    for who, p in pairs(r.players) do
        if p.choice == choice then list[#list + 1] = { who = who, p = p } end
    end
    table.sort(list, function(a, b)
        if (a.p.won == true) ~= (b.p.won == true) then return a.p.won == true end
        local ra, rb = a.p.roll or -1, b.p.roll or -1
        if ra ~= rb then return ra > rb end
        return a.who < b.who
    end)
    local G, I, D = UI.GOLD, UI.INK, UI.DIM
    GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
    GameTooltip:AddDoubleLine(c.text, tostring(#list), G[1], G[2], G[3], G[1], G[2], G[3])
    if #list == 0 then GameTooltip:AddLine("Nobody yet", D[1], D[2], D[3]) end
    local members, self = roster(), me()
    for _, e in ipairs(list) do
        local col = classColor(e.p.class or members[e.who])
        local right, rc = "", I
        if e.p.won then
            right, rc = "Won" .. (e.p.roll and (" · " .. e.p.roll) or ""), G
        elseif e.p.roll then
            right = tostring(e.p.roll)
        end
        GameTooltip:AddDoubleLine(e.who == self and (e.who .. " (you)") or e.who, right, col[1], col[2], col[3], rc[1], rc[2], rc[3])
    end
    if feature:Get("waiting") then
        local wait = waitingFor(r)
        if #wait > 0 then
            for i, who in ipairs(wait) do if who == self then wait[i] = "you" end end
            GameTooltip:AddLine("Still choosing: " .. table.concat(wait, ", "), D[1], D[2], D[3], true)
        end
    end
    UI.StyleTooltip()
    GameTooltip:Show()
end

local function tip(owner, r, choice)
    if not (r and feature and feature.active) then return end
    local ok, err = pcall(showTip, owner, r, choice)
    if not ok then geterrorhandler()(err) end
end

---------------------------------------------------------------------------
-- The copy: the game closes its roll frame when you pick. This puts a frame of the same size, with the same
-- buttons, counts and tooltips, in its place until the roll ends.
---------------------------------------------------------------------------
local ghostPool = {}
local layoutGhosts, release -- set further down

-- Where a game frame sits and where its buttons are, in its own units, so the copy can match it.
local function capture(r, fr)
    local left, bottom, w, h = fr:GetLeft(), fr:GetBottom(), fr:GetWidth(), fr:GetHeight()
    if not (left and bottom and w and h and w > 0 and h > 0) then return end
    local scale = fr:GetEffectiveScale()
    local shape = { scale = scale / UIParent:GetEffectiveScale(), left = left, bottom = bottom, w = w, h = h, buttons = {} }
    for _, e in ipairs(rollButtons(fr)) do
        local b = e.b
        local bl, bt = b:GetLeft(), b:GetTop()
        if b:IsShown() and bl and bt then
            local k = b:GetEffectiveScale() / scale
            local t = b.GetNormalTexture and b:GetNormalTexture()
            local atlas = t and t.GetAtlas and t:GetAtlas()
            shape.buttons[#shape.buttons + 1] = {
                choice = e.choice, x = bl * k - left, y = bt * k - (bottom + h),
                w = b:GetWidth() * k, h = b:GetHeight() * k,
                atlas = (atlas and atlas ~= "") and atlas or nil,
                tex = t and t.GetTexture and t:GetTexture() or CHOICE[e.choice].icon,
            }
        end
    end
    if #shape.buttons > 0 then r.shape = shape end
end

local function dismiss(g)
    local r = g.roll
    if r then r.dismissed = true end
    g:Hide()
    if layoutGhosts then layoutGhosts() end
end

local function ghostButton(g, i)
    local b = g.buttons[i]
    if b then return b end
    b = CreateFrame("Button", nil, g)
    b.ring = b:CreateTexture(nil, "BACKGROUND")
    b.ring:SetPoint("CENTER")
    b.ring:SetColorTexture(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 0.9)
    if b.CreateMaskTexture and b.ring.AddMaskTexture then
        local m = b:CreateMaskTexture()
        m:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        m:SetAllPoints(b.ring)
        b.ring:AddMaskTexture(m)
    end
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetAllPoints()
    b:RegisterForClicks("RightButtonUp")
    b:SetScript("OnClick", function() dismiss(g) end)
    b:SetScript("OnEnter", function(self) tip(self, g.roll, self.choice) end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    g.buttons[i] = b
    return b
end

local function newGhost()
    local g = CreateFrame("Frame", nil, UIParent)
    g:SetFrameStrata("HIGH")
    g:SetClampedToScreen(true)
    g:EnableMouse(true)
    UI.Panel(g, 0.94)
    g:SetScript("OnMouseUp", function(self, button) if button == "RightButton" then dismiss(self) end end)

    g.icon = CreateFrame("Button", nil, g)
    g.icon:SetPoint("TOPLEFT", 8, -8)
    g.icon.tex = g.icon:CreateTexture(nil, "ARTWORK")
    g.icon.tex:SetAllPoints()
    UI.Border(g.icon, { 0, 0, 0 }, 1)
    g.icon:RegisterForClicks("RightButtonUp")
    g.icon:SetScript("OnClick", function() dismiss(g) end)
    g.icon:SetScript("OnEnter", function(self)
        if not (g.roll and g.roll.link) then return end
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        GameTooltip:SetHyperlink(g.roll.link)
        GameTooltip:AddLine("Right-click to close this copy.", UI.DIM[1], UI.DIM[2], UI.DIM[3])
        GameTooltip:Show()
    end)
    g.icon:SetScript("OnLeave", function() GameTooltip:Hide() end)

    g.title = UI.Text(g, "GameFontNormal", "")
    g.title:SetPoint("TOPLEFT", g.icon, "TOPRIGHT", 7, -2)
    g.title:SetWordWrap(false)
    g.title:SetJustifyH("LEFT")
    g.status = UI.Text(g, "GameFontHighlightSmall", "", UI.DIM)
    g.status:SetPoint("TOPLEFT", g.title, "BOTTOMLEFT", 0, -4)
    g.status:SetWordWrap(false)
    g.status:SetJustifyH("LEFT")

    g.bar = CreateFrame("StatusBar", nil, g)
    g.bar:SetPoint("BOTTOMLEFT", 8, 6)
    g.bar:SetHeight(5)
    g.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    g.bar:SetStatusBarColor(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3])
    g.bar:SetMinMaxValues(0, 1)
    local track = g.bar:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetColorTexture(0, 0, 0, 0.8)

    g.buttons = {}
    return g
end

local function statusText(r)
    local self = me()
    if r.winner then
        local p = r.players[r.winner]
        local roll = p and p.roll and (" · " .. p.roll) or ""
        return (r.winner == self and "You won" or (r.winner .. " won")) .. roll, UI.GOLD
    end
    if r.allPassed then return "Everyone passed", UI.DIM end
    local parts = {}
    local mine = r.players[self]
    if mine and mine.choice and CHOICE[mine.choice] then parts[#parts + 1] = "You: " .. CHOICE[mine.choice].text end
    if feature:Get("waiting") then
        local n = #waitingFor(r)
        if n > 0 then parts[#parts + 1] = n .. " choosing" end
    end
    local left = r.ends and not r.over and math.max(0, math.ceil(r.ends - GetTime())) or nil
    if left then parts[#parts + 1] = string.format("%d:%02d", math.floor(left / 60), left % 60) end
    if #parts == 0 then return "Waiting for the rolls", UI.DIM end
    return table.concat(parts, "  ·  "), UI.DIM
end

local function drawGhost(g)
    local r = g.roll
    if not r then return end
    local name, _, quality = Q.GetItemInfo(r.link)
    local qualityColor = (C_Item and C_Item.GetItemQualityColor) or _G.GetItemQualityColor
    local hex = qualityColor and quality and select(4, qualityColor(quality))
    g.title:SetText((hex and ("|c" .. hex) or "") .. (name or r.link or "?") .. (hex and "|r" or ""))
    local text, colour = statusText(r)
    g.status:SetText(text)
    UI.Color(g.status, colour)
    local n = tally(r)
    local mine = r.players[me()]
    for _, b in ipairs(g.buttons) do
        if b:IsShown() then
            setBadge(b, n[b.choice])
            b.ring:SetShown(mine ~= nil and mine.choice == b.choice)
        end
    end
    if r.ends and r.total and r.total > 0 and not r.over then
        g.bar:SetValue(math.max(0, math.min(1, (r.ends - GetTime()) / r.total)))
        g.bar:Show()
    else
        g.bar:Hide()
    end
end

local function showGhost(r)
    if r.dismissed or not r.shape or not feature:Get("keepAfterPick") then return end
    local g = r.ghost
    if not g then
        g = table.remove(ghostPool) or newGhost()
        r.ghost, g.roll = g, r
    end
    local sh = r.shape
    g:SetScale(sh.scale)
    g:SetSize(sh.w, sh.h)
    local iconSize = math.max(20, math.min(36, sh.h - 22))
    g.icon:SetSize(iconSize, iconSize)
    g.icon.tex:SetTexture(r.texture or (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(r.itemID)) or 134400)
    local minX = sh.w
    for i, sb in ipairs(sh.buttons) do
        local b = ghostButton(g, i)
        b.choice = sb.choice
        b:SetSize(sb.w, sb.h)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", g, "TOPLEFT", sb.x, sb.y)
        b.ring:SetSize(sb.w + 6, sb.h + 6)
        if sb.atlas and b.tex.SetAtlas then b.tex:SetAtlas(sb.atlas) else b.tex:SetTexture(sb.tex) end
        b:Show()
        minX = math.min(minX, sb.x)
    end
    for i = #sh.buttons + 1, #g.buttons do g.buttons[i]:Hide() end
    g.title:SetPoint("RIGHT", g, "LEFT", minX - 6, 0)
    g.status:SetPoint("RIGHT", g, "LEFT", minX - 6, 0)
    g.bar:SetPoint("RIGHT", g, "LEFT", minX - 6, 0)
    g.elapsed = 0
    g:SetScript("OnUpdate", function(self, elapsed)
        self.elapsed = (self.elapsed or 0) + elapsed
        if self.elapsed < 0.25 then return end
        self.elapsed = 0
        local ok, err = pcall(drawGhost, self)
        if not ok then self:SetScript("OnUpdate", nil) geterrorhandler()(err) end
    end)
    drawGhost(g)
    g:Show()
    layoutGhosts()
end

-- Copies stack above the game's roll frames that are still open; with none open, the oldest copy sits where its
-- game frame was.
function layoutGhosts()
    local anchor, top
    eachLootFrame(function(fr)
        if fr:IsShown() then
            local t = fr:GetTop()
            if t then
                t = t * fr:GetEffectiveScale()
                if not top or t > top then top, anchor = t, fr end
            end
        end
    end)
    local prev
    for _, r in ipairs(order) do
        local g = r.ghost
        if g and g:IsShown() then
            g:ClearAllPoints()
            if prev then
                g:SetPoint("BOTTOMLEFT", prev, "TOPLEFT", 0, 4)
            elseif anchor then
                g:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, 4)
            else
                g:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", r.shape.left, r.shape.bottom)
            end
            prev = g
        end
    end
end

-- Counts on the game frame showing this roll (if it's open) and on its copy.
local function redraw(r)
    local fr = lootFrameFor(r.id)
    if fr then
        capture(r, fr)
        local n = tally(r)
        for _, e in ipairs(rollButtons(fr)) do setBadge(e.b, n[e.choice]) end
    end
    if r.ghost and r.ghost:IsShown() then drawGhost(r.ghost) end
end

local function safeRedraw(r)
    local ok, err = pcall(redraw, r)
    if not ok then geterrorhandler()(err) end
end

local hookedFrames = {}
local function rollOf(fr)
    local id = fr.rollID
    return id and rolls[id]
end

local function hookLootFrame(fr)
    if hookedFrames[fr] then return end
    hookedFrames[fr] = true
    for _, e in ipairs(rollButtons(fr)) do
        local choice = e.choice
        e.b:HookScript("OnEnter", function(b) tip(b, rollOf(fr), choice) end)
        e.b:HookScript("OnLeave", function(b) if GameTooltip:IsOwned(b) then GameTooltip:Hide() end end)
    end
    fr:HookScript("OnShow", function(self)
        if not (feature and feature.active) then return end
        -- A frame is reused for the next roll: clear the old counts until this roll's are drawn.
        for _, e in ipairs(rollButtons(self)) do setBadge(e.b, 0) end
        C_Timer.After(0, function()
            local r = rollOf(self)
            if r then safeRedraw(r) end
            layoutGhosts()
        end)
    end)
    fr:HookScript("OnHide", function(self)
        if not (feature and feature.active) then return end
        for _, e in ipairs(rollButtons(self)) do setBadge(e.b, 0) end
        local r = rollOf(self)
        if r and rolls[r.id] == r then
            pcall(capture, r, self) -- still placed while it hides
            local ok, err = pcall(showGhost, r)
            if not ok then geterrorhandler()(err) end
        end
        C_Timer.After(0, layoutGhosts)
    end)
end

local function hookAllLootFrames() eachLootFrame(hookLootFrame) end

function release(r)
    local g = r.ghost
    if g then
        g:Hide()
        g:SetScript("OnUpdate", nil)
        g.roll = nil
        ghostPool[#ghostPool + 1] = g
        r.ghost = nil
    end
    rolls[r.id] = nil
    for i, o in ipairs(order) do if o == r then table.remove(order, i) break end end
    layoutGhosts()
end

local function finish(r)
    if r.over then return end
    r.over = true
    safeRedraw(r)
    C_Timer.After(feature:Get("keep") or 5, function()
        if rolls[r.id] == r then release(r) end
    end)
end

---------------------------------------------------------------------------
-- The game's own loot history (newer clients): every group member's choice and roll, and who is still choosing.
-- When it's there it is the source of truth; the chat lines are the fallback for clients without it.
---------------------------------------------------------------------------
local STATE = { [0] = "need", [1] = "need", [2] = "transmog", [3] = "greed", [5] = "pass" } -- 4 = still choosing

local function syncDrop(encounterID, lootListID)
    local LH = C_LootHistory
    if not (LH and LH.GetSortedInfoForDrop) then return end
    local drop = LH.GetSortedInfoForDrop(encounterID, lootListID)
    if type(drop) ~= "table" or not drop.itemHyperlink then return end
    local key = encounterID .. ":" .. lootListID
    local id = itemID(drop.itemHyperlink)
    local r
    for _, o in ipairs(order) do if o.lootKey == key then r = o break end end
    if not r then
        for _, o in ipairs(order) do
            if not o.lootKey and o.itemID == id and not o.over then r = o break end
        end
    end
    if not r then
        if drop.winner or drop.allPassed then return end -- an old drop, not one rolling now
        local rid = "history:" .. key
        r = { id = rid, link = drop.itemHyperlink, itemID = id, players = {} }
        rolls[rid] = r
        order[#order + 1] = r
    end
    r.lootKey, r.history = key, true
    r.players, r.waiting = {}, {}
    for _, info in ipairs(drop.rollInfos or {}) do
        local who = info.isSelf and Q.FullName("player") or (info.playerName and Ambiguate(info.playerName, "none"))
        if who then
            local choice = STATE[info.state]
            if choice then
                r.players[who] = { choice = choice, roll = info.roll, won = info.isWinner or nil, class = info.playerClass }
            else
                r.waiting[who] = true
            end
        end
    end
    if drop.winner and drop.winner.playerName then
        local w = drop.winner
        r.winner = w.isSelf and Q.FullName("player") or Ambiguate(w.playerName, "none")
        local p = r.players[r.winner] or { choice = STATE[w.state] or "need", roll = w.roll, class = w.playerClass }
        p.won = true
        r.players[r.winner] = p
    end
    if drop.allPassed then r.allPassed = true end
    if r.winner or r.allPassed then
        if not r.over then
            r.over = true
            local keep = feature:Get("keep") or 5
            C_Timer.After(keep, function() if rolls[r.id] == r then release(r) end end)
        end
    end
    safeRedraw(r)
end

local function syncEncounter(encounterID)
    local LH = C_LootHistory
    if not (LH and LH.GetSortedDropsForEncounter) then return end
    for _, drop in ipairs(LH.GetSortedDropsForEncounter(encounterID) or {}) do
        if drop.lootListID then syncDrop(encounterID, drop.lootListID) end
    end
end

local function syncLatest()
    local LH = C_LootHistory
    if not (LH and LH.GetAllEncounterInfos) then return end
    local list = LH.GetAllEncounterInfos() or {}
    local last = list[#list]
    if last and last.encounterID then syncEncounter(last.encounterID) end
end


feature = Q:Feature{
    id = "whoRolled", tab = "qol", section = "Loot and bags", name = "Who rolled what",
    desc = "Counts on the Need, Greed and Pass buttons of each group loot roll. Hover a button to see who picked it, what they rolled and who won.",
    defaults = { keep = 5, waiting = true, keepAfterPick = true },
    options = {
        { kind = "check", key = "waiting", name = "Show who is still choosing", tip = "Lists them at the bottom of each button's tooltip." },
        { kind = "check", key = "keepAfterPick", name = "Keep the roll in view after I pick", tip = "The game closes its roll frame when you click. This puts a copy with the same buttons, counts and tooltips in its place until the roll ends. Right-click the copy to close it." },
        { kind = "slider", key = "keep", name = "Stays after the roll ends", min = 1, max = 60, step = 1, fmt = function(v) return v .. " s" end },
    },
    detect = { { addon = "RollTracker" }, { addon = "RollTrackerClassic" }, { addon = "LootRollTracker" } },
    Enable = function(f)
        hookAllLootFrames()
        f:On("START_LOOT_ROLL", function(_, rollID, rollTime)
            local link = GetLootRollItemLink and GetLootRollItemLink(rollID)
            if not link then return end
            local texture = GetLootRollItemInfo and GetLootRollItemInfo(rollID)
            local total = rollTime and rollTime / 1000 or nil
            local r = { id = rollID, link = link, itemID = itemID(link), texture = texture, players = {},
                ends = total and (GetTime() + total) or nil, total = total }
            rolls[rollID] = r
            order[#order + 1] = r
            -- The game places its frame a moment later.
            C_Timer.After(0.05, function()
                hookAllLootFrames()
                if rolls[rollID] == r then safeRedraw(r) syncLatest() end
                layoutGhosts()
            end)
        end)
        f:On("LOOT_HISTORY_UPDATE_DROP", function(_, encounterID, lootListID) syncDrop(encounterID, lootListID) end)
        f:On("LOOT_HISTORY_UPDATE_ENCOUNTER", function(_, encounterID) syncEncounter(encounterID) end)
        f:On("CANCEL_LOOT_ROLL", function(_, rollID)
            local r = rolls[rollID]
            if r then
                -- Results keep arriving for a few seconds after the game closes the roll.
                C_Timer.After(8, function() if rolls[rollID] == r then finish(r) end end)
            end
        end)
        f:On("CHAT_MSG_LOOT", function(_, msg)
            if _G.issecretvalue and _G.issecretvalue(msg) then return end -- secret chat values can't be read
            local m = msg and parse(msg)
            if msg and msg:find("|Hitem:", 1, true) then
                recent[#recent + 1] = { msg = msg, ok = m and m.kind or false }
                if #recent > 8 then table.remove(recent, 1) end
            end
            if not m or not m.item then return end
            local r = rollFor(m.item, (m.kind ~= "rolled" and m.kind ~= "won") and m.who or nil)
            if not r or r.history then return end -- no roll frame of ours for it, or the loot history has it
            if m.kind == "allpassed" then
                r.allPassed = true
                finish(r)
            elseif m.kind == "won" then
                r.winner = m.who
                local p = r.players[m.who] or { choice = "need" }
                p.won = true
                r.players[m.who] = p
                finish(r)
            elseif m.kind == "rolled" then
                local p = r.players[m.who] or {}
                p.choice, p.roll = m.choice, m.roll
                r.players[m.who] = p
            elseif m.who then
                local p = r.players[m.who] or {}
                p.choice = m.kind
                r.players[m.who] = p
            end
            safeRedraw(r)
        end)
    end,
    OnOption = function(_, key, value)
        if key == "keepAfterPick" and not value then
            for _, r in ipairs(order) do if r.ghost then r.ghost:Hide() end end
            layoutGhosts()
        end
        for _, r in ipairs(order) do safeRedraw(r) end
    end,
    Disable = function()
        for i = #order, 1, -1 do release(order[i]) end
        eachLootFrame(function(fr)
            for _, e in ipairs(rollButtons(fr)) do setBadge(e.b, 0) end
        end)
    end,
}

-- /eqol rolls: what the last loot lines looked like and whether they were read.
function Q:RollDebug()
    local f = self.features.whoRolled
    self:Print("Who rolled what is %s. Last loot lines with an item:", f and f.status or "?")
    if #recent == 0 then self:Print("  none yet (lines are only kept while the feature is on)") end
    for _, l in ipairs(recent) do
        self:Print("  %s -> %s", (l.msg:gsub("|", "||")), l.ok and l.ok or "not a roll line")
    end
    self:Print("  game text for Need: %s", tostring(_G.LOOT_ROLL_NEED):gsub("|", "||"))
end

-- For the preview in tests: parse one chat line.
Q.ParseRollLine = parse
Q.RollsOpen = function() return order end
