-- Encore-Reskin: PallyPower's buff bar redesigned in the Encore look (Det 2026-12-07: "full redesign", "people dont
-- use seals, just keep aura and buffs", "build all three as options"). Three styles:
--   Icon bar      [Aura] [Buff all]  [class][class][class] ...   players pop out above (or below) the hovered tile
--   Status list   an Encore panel: Aura and Buff all on top, one row per class, players beside the hovered row
--   Compact grid  Aura and Buff all on top, a 3-wide grid of big class tiles, players beside the grid
-- Aura and Buff all are round medallions whose ring shows PallyPower's state colour. A class shows its class icon, its
-- blessing as a badge, a red dot counting the players who miss it, a bar draining as the blessing runs out and the
-- time. Tiles keep PallyPower's state colour as their rim, list rows as their tint. The seal and Righteous Fury
-- button is hidden.
-- Only looks and places are changed, from PallyPower's own update calls: its secure buttons (click, right click,
-- mouse wheel), the assignment window (free assign, auto-assign, presets), single blessings set on a player and its
-- saved settings all work as before. Turning the skin off (and reloading) gives PallyPower back exactly as it was.
local _, ns = ...
local R, UI = ns.R, ns.UI

local FLAT = "Interface\\Buttons\\WHITE8X8"
local DISC = UI.MEDIA .. "soft-corner" -- a white disc: kit art, used whole for round shapes and masks
local RING = UI.MEDIA .. "soft-ring"
local GAP, CHIP_W, CHIP_H, CHIP_GAP = 6, 130, 20, 2
local UNDER = 18 -- room under a tile for its timer bar and time

-- the three styles; picked in Encore-Reskin's options page or in PallyPower's own options
R.PALLY_STYLES = { { "bar", "Icon bar" }, { "list", "Status list" }, { "grid", "Compact grid" } }
local STYLE = {
    bar = { tile = 34, med = 42 },
    grid = { tile = 52, med = 42, cols = 3, gap = 8 },
    list = { rowW = 210, rowH = 20, med = 30 },
}
function R.PallyStyle()
    local s = R.DB().pallyStyle
    return STYLE[s] and s or "bar"
end
function R.SetPallyStyle(s, quiet)
    if not STYLE[s] then return end
    R.DB().pallyStyle = s ~= "bar" and s or nil
    if R.Changed then R.Changed() end
    if R.IsOn("pallypower") and not quiet then StaticPopup_Show("ENCORE_RESKIN_RELOAD") end
end
local style, S = "bar", STYLE.bar -- fixed for the session (a change asks for a reload); set when the skin applies
-- the style the bar was drawn in this session (nil before the skin applied)
local applied
function R.PallyStyleLoaded() return applied or R.PallyStyle() end

local FLAT_BACKDROP = { bgFile = FLAT, edgeFile = FLAT, tile = false, tileSize = 8, edgeSize = 1,
    insets = { left = 1, right = 1, top = 1, bottom = 1 } }

local function edgeColour()
    if UI.IsSoft() then return 0.88, 0.79, 0.66, 0.35 end
    return UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 0.9
end

local function region(name) return _G[name] end

local function place(r, ...)
    if not r then return end
    r:ClearAllPoints()
    r:SetPoint(...)
end

local function smallFont(fs, size)
    if not (fs and fs.GetFont) then return end
    local path, _, flags = fs:GetFont()
    if path then fs:SetFont(path, size, flags or "OUTLINE") end
end

-- a round mask on an icon texture (the kit's disc), so the game's square icon edge never shows
local function roundIcon(owner, tex)
    tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if owner.CreateMaskTexture and tex.AddMaskTexture then
        local mask = owner:CreateMaskTexture()
        mask:SetTexture(DISC, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(tex)
        tex:AddMaskTexture(mask)
    end
end

-- the red count dot (players missing a blessing): a disc behind PallyPower's own count text
local function countDot(b, text, size, ...)
    if not text then return end
    local dot = b:CreateTexture(nil, "OVERLAY", nil, 2)
    dot:SetTexture(DISC)
    dot:SetVertexColor(0.86, 0.22, 0.20, 1)
    dot:SetSize(size, size)
    if select("#", ...) > 0 then dot:SetPoint(...) else dot:SetPoint("CENTER", b, "TOPRIGHT", -3, -3) end
    text:SetDrawLayer("OVERLAY", 3)
    place(text, "CENTER", dot, "CENTER", 0, 0)
    text:SetWidth(size + 6); text:SetJustifyH("CENTER")
    smallFont(text, 10)
    text:SetTextColor(1, 1, 1)
    b.encoreDot = dot
    local function sync()
        local t = text:GetText()
        dot:SetShown(t ~= nil and t ~= "")
    end
    hooksecurefunc(text, "SetText", sync)
    sync()
end

-- the timer bar: a dark track and a fill that drains, coloured like PallyPower's time text
local function timerBar(b, width, height)
    local track = b:CreateTexture(nil, "BACKGROUND", nil, 2)
    track:SetSize(width, height)
    track:SetColorTexture(0, 0, 0, 0.7)
    local fill = b:CreateTexture(nil, "ARTWORK", nil, 2)
    fill:SetPoint("TOPLEFT", track, "TOPLEFT")
    fill:SetHeight(height)
    fill:SetColorTexture(1, 1, 1, 1)
    fill:Hide()
    b.encoreTrack, b.encoreFill, b.encoreBarW = track, fill, width
    return track
end

---------------------------------------------------------------------------
-- Class buttons: square tiles (bar and grid) or rows (list)
---------------------------------------------------------------------------
local function dressTile(b, size)
    local base = b:GetName()
    local icon, buff = region(base .. "ClassIcon"), region(base .. "BuffIcon")
    local time, time2 = region(base .. "Time"), region(base .. "Time2")
    local big = size > 40
    if icon then
        place(icon, "TOPLEFT", b, "TOPLEFT", 3, -3)
        icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -3, 3)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    if buff then
        local s = big and 22 or 16
        local back = b:CreateTexture(nil, "OVERLAY", nil, 0)
        back:SetSize(s + 2, s + 2)
        back:SetPoint("CENTER", b, "BOTTOMRIGHT", -2, 2)
        back:SetColorTexture(edgeColour())
        buff:SetDrawLayer("OVERLAY", 1)
        buff:SetSize(s, s)
        place(buff, "CENTER", back, "CENTER", 0, 0)
        buff:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    countDot(b, region(base .. "Text"), big and 16 or 14)
    local track = timerBar(b, size - 2, 3)
    track:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 1, -3)
    if time then
        place(time, "TOP", track, "BOTTOM", 0, -1)
        time:SetWidth(size + GAP); time:SetJustifyH("CENTER")
        smallFont(time, big and 10 or 9)
    end
    if time2 then R.Hush(time2) end
end

local function dressRow(b)
    local base = b:GetName()
    local icon, buff = region(base .. "ClassIcon"), region(base .. "BuffIcon")
    local time, time2 = region(base .. "Time"), region(base .. "Time2")
    if icon then
        icon:SetSize(16, 16)
        place(icon, "LEFT", b, "LEFT", 3, 0)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    local name = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    name:SetPoint("LEFT", b, "LEFT", 24, 0)
    name:SetWidth(72); name:SetJustifyH("LEFT")
    b.encoreName = name
    if buff then
        buff:SetSize(16, 16)
        place(buff, "LEFT", b, "LEFT", 100, 0)
        buff:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    local track = timerBar(b, 46, 4)
    track:SetPoint("LEFT", b, "LEFT", 122, 0)
    if time then
        place(time, "RIGHT", b, "RIGHT", -24, 0)
        time:SetWidth(34); time:SetJustifyH("RIGHT")
        smallFont(time, 10)
    end
    if time2 then R.Hush(time2) end
    countDot(b, region(base .. "Text"), 14, "CENTER", b, "RIGHT", -11, 0)
end

local function dressClass(b)
    if b.encoreClass then return end
    b.encoreClass = true
    if style == "list" then dressRow(b) else dressTile(b, S.tile) end
end

-- The class name on a list row (WoW's own localised name in the class colour)
local function nameRow(b, classID)
    if not (b and b.encoreName) then return end
    local pp = _G.PallyPower
    local token = pp and pp.ClassID and pp.ClassID[classID]
    local names = _G.LOCALIZED_CLASS_NAMES_MALE
    b.encoreName:SetText(token and (names and names[token] or token) or "")
    local c = token and _G.RAID_CLASS_COLORS and _G.RAID_CLASS_COLORS[token]
    if c then b.encoreName:SetTextColor(c.r, c.g, c.b) else b.encoreName:SetTextColor(1, 1, 1) end
end

-- After PallyPower fills a class button: the bar follows the blessing that is running (the class-wide one, or the
-- single blessings when no class-wide blessing is assigned); the time text shows that one too.
local function paintClass(b, classID, ce, cd, se, sd)
    if not (b and b.encoreFill) then return end
    nameRow(b, classID)
    local base = b:GetName()
    local time, time2 = region(base .. "Time"), region(base .. "Time2")
    local left, full = ce, cd
    if (not ce or ce == 9999) and se and se ~= 9999 then
        left, full = se, sd
        if time and time2 then
            time:SetText(time2:GetText())
            time:SetTextColor(time2:GetTextColor())
        end
    end
    if left and left ~= 9999 and full and full > 0 then
        local ratio = math.max(0, math.min(1, left / full))
        local w = b.encoreBarW * ratio
        if w < 1 then b.encoreFill:Hide() else
            b.encoreFill:SetWidth(w)
            if time then b.encoreFill:SetVertexColor(time:GetTextColor()) end
            b.encoreFill:Show()
        end
    else
        b.encoreFill:Hide()
    end
end

---------------------------------------------------------------------------
-- Player chips (and the Oath of Light chip on Forever)
---------------------------------------------------------------------------
local function dressChip(b)
    if b.encoreChip then return end
    b.encoreChip = true
    local base = b:GetName()
    local buff, time = region(base .. "BuffIcon"), region(base .. "Time")
    local name, rng, dead, tank = region(base .. "Name"), region(base .. "Rng"), region(base .. "Dead"), region(base .. "TankIcon")
    if buff then
        buff:SetSize(14, 14)
        place(buff, "LEFT", b, "LEFT", 4, 0)
        buff:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    if time then
        place(time, "RIGHT", b, "RIGHT", -5, 0)
        time:SetWidth(34); time:SetJustifyH("RIGHT")
        smallFont(time, 10)
    end
    if rng then place(rng, "RIGHT", time or b, time and "LEFT" or "RIGHT", -2, 0); rng:SetWidth(8) end
    if dead then place(dead, "RIGHT", rng or time or b, (rng or time) and "LEFT" or "RIGHT", -1, 0); dead:SetWidth(8) end
    if tank and buff then
        tank:SetSize(10, 10)
        place(tank, "CENTER", buff, "TOPLEFT", 1, -1)
        tank:SetDrawLayer("OVERLAY", 2)
    end
    if name then
        place(name, "LEFT", buff or b, buff and "RIGHT" or "LEFT", 4, 0)
        name:SetPoint("RIGHT", dead or rng or time or b, (dead or rng or time) and "LEFT" or "RIGHT", -2, 0)
        name:SetHeight(14); name:SetJustifyH("LEFT")
        smallFont(name, 10)
    end
    -- the Oath of Light chip carries the class button's regions: no class icon, count left of the time
    local text = region(base .. "Text")
    if text then place(text, "RIGHT", time or b, time and "LEFT" or "RIGHT", -2, 0); text:SetJustifyH("RIGHT") end
    local time2 = region(base .. "Time2")
    if time2 then R.Hush(time2) end
end

---------------------------------------------------------------------------
-- Aura and Buff all medallions
---------------------------------------------------------------------------
local function dressMedallion(b)
    if not b or b.encoreRing then return end
    local base, med = b:GetName(), S.med
    local shadow = b:CreateTexture(nil, "BACKGROUND", nil, 0)
    shadow:SetTexture(DISC); shadow:SetVertexColor(0, 0, 0, 0.5)
    shadow:SetSize(med + 6, med + 6); shadow:SetPoint("CENTER", 0, -1)
    -- the state colour (PallyPower's own preset) shows as a ring round the icon
    local ring = b:CreateTexture(nil, "BACKGROUND", nil, 1)
    ring:SetTexture(DISC); ring:SetAllPoints()
    ring:SetVertexColor(0.3, 0.3, 0.3, 1)
    b.encoreRing = ring
    local inset = med > 36 and 4 or 3
    local icon = region(base .. "Icon")
    if icon then
        place(icon, "TOPLEFT", b, "TOPLEFT", inset, -inset)
        icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -inset, inset)
        roundIcon(b, icon)
    end
    local edge = b:CreateTexture(nil, "OVERLAY", nil, 0)
    edge:SetTexture(RING); edge:SetAllPoints()
    edge:SetVertexColor(edgeColour())
    -- Buff all: count dot and its time; Aura: another paladin in the group on the same aura. Under the medallion,
    -- or beside it in the list's header.
    countDot(b, region(base .. "Text"), med > 36 and 16 or 14)
    local time, p1 = region(base .. "Time"), region(base .. "Player1")
    for _, fs in ipairs({ time, p1 }) do
        if style == "list" then
            place(fs, "LEFT", b, "RIGHT", 4, 0)
            fs:SetWidth(44); fs:SetJustifyH("LEFT")
        else
            place(fs, "TOP", b, "BOTTOM", 0, fs == p1 and -14 or -2)
            fs:SetWidth(med + 30); fs:SetJustifyH("CENTER")
        end
        smallFont(fs, fs == p1 and 9 or 10)
    end
    if region(base .. "Time2") then R.Hush(region(base .. "Time2")) end
    if region(base .. "Player2") then R.Hush(region(base .. "Player2")) end
end

---------------------------------------------------------------------------
-- Places: PallyPower places its buttons in UpdateLayout (out of combat only); they are placed again right after it,
-- relative to PallyPower's own anchor (so moving the bar works as before).
---------------------------------------------------------------------------
-- which way there is room on screen: chips open towards the middle of the screen
local function screenSide(header)
    local x, y = header:GetCenter()
    local ui = UIParent
    if not (x and y and ui and ui.GetHeight) then return true, true end
    local s, us = header:GetEffectiveScale() or 1, ui:GetEffectiveScale() or 1
    return y * s < ui:GetHeight() * us / 2, x * s < ui:GetWidth() * us / 2 -- lower half, left half
end

-- the chips of class i: the Oath of Light chip first (Forever), then the players
local function chips(pp, i)
    local list = {}
    local ob = pp.oathButtons and pp.oathButtons[i]
    if ob then
        dressChip(ob)
        if ob:GetAttribute("Display") == 1 then list[#list + 1] = ob end
    end
    for _, p in ipairs((pp.playerButtons or {})[i] or {}) do
        dressChip(p)
        list[#list + 1] = p
    end
    return list
end

local function placeChips(pp, i, fn)
    for slot, chip in ipairs(chips(pp, i)) do
        chip:SetSize(CHIP_W, CHIP_H)
        local x, y = fn(slot)
        place(chip, "TOPLEFT", pp.Header, "CENTER", x, y)
    end
end

local function listPanel(pp)
    if pp.encorePanel then return pp.encorePanel end
    local p = CreateFrame("Frame", nil, pp.Header)
    p:SetFrameStrata("BACKGROUND")
    UI.Panel(p, 0.9)
    pp.encorePanel = p
    return p
end

local function arrange(pp)
    local h = pp.Header
    if not h or InCombatLockdown() then return end
    local aura, auto, rf = pp.auraButton, pp.autoButton, pp.rfButton
    if rf then rf:Hide() end
    for _, m in ipairs({ aura, auto }) do
        if m then m:SetSize(S.med, S.med); dressMedallion(m) end
    end
    local lower, left = screenSide(h)
    local classes = pp.classButtons or {}

    if style == "bar" then
        place(aura, "TOPLEFT", h, "CENTER", 0, 4)
        place(auto, "TOPLEFT", h, "CENTER", S.med + 6, 4)
        local x0 = 2 * S.med + 6 + 12
        for i, c in ipairs(classes) do
            c:SetSize(S.tile, S.tile); dressClass(c)
            local x = x0 + (i - 1) * (S.tile + GAP)
            place(c, "TOPLEFT", h, "CENTER", x, 0)
            placeChips(pp, i, function(slot)
                if lower then return x, CHIP_H + 6 + (slot - 1) * (CHIP_H + CHIP_GAP) end
                return x, -(S.tile + UNDER + (slot - 1) * (CHIP_H + CHIP_GAP))
            end)
        end

    elseif style == "grid" then
        place(aura, "TOPLEFT", h, "CENTER", 0, 0)
        place(auto, "TOPLEFT", h, "CENTER", S.med + 6, 0)
        local top = -(S.med + 30)
        local stepX, stepY = S.tile + S.gap, S.tile + UNDER + 4
        local width = S.cols * S.tile + (S.cols - 1) * S.gap
        for i, c in ipairs(classes) do
            c:SetSize(S.tile, S.tile); dressClass(c)
            local col, row = (i - 1) % S.cols, math.floor((i - 1) / S.cols)
            local x, y = col * stepX, top - row * stepY
            place(c, "TOPLEFT", h, "CENTER", x, y)
            placeChips(pp, i, function(slot)
                local cx = left and (width + 8) or -(CHIP_W + 8)
                return cx, y - (slot - 1) * (CHIP_H + CHIP_GAP)
            end)
        end

    else -- list
        local panel = listPanel(pp)
        local pad, head = 6, S.med + 10
        place(aura, "TOPLEFT", h, "CENTER", pad + 2, -5)
        place(auto, "TOPLEFT", h, "CENTER", pad + 2 + S.med + 54, -5)
        local shown = 0
        for i, c in ipairs(classes) do
            c:SetSize(S.rowW, S.rowH); dressClass(c)
            local y = -(head + (i - 1) * (S.rowH + 2))
            place(c, "TOPLEFT", h, "CENTER", pad, y)
            if c:IsShown() then shown = i end
            placeChips(pp, i, function(slot)
                local cx = left and (S.rowW + 2 * pad + 4) or -(CHIP_W + 4)
                return cx, y - (slot - 1) * (CHIP_H + CHIP_GAP)
            end)
        end
        place(panel, "TOPLEFT", h, "CENTER", 0, 0)
        panel:SetSize(S.rowW + 2 * pad, head + shown * (S.rowH + 2) + pad - 2)
        panel:SetShown((aura and aura:IsShown()) or (auto and auto:IsShown()) or shown > 0)
    end
end

-- The Oath of Light timer sits inside the aura button on Forever (PallyPower puts its icon at the old wide button's
-- middle): moved to a badge on the medallion.
local function placeOathTimer(pp)
    local ot, aura = pp.oathTimer, pp.auraButton
    if not (ot and aura and ot.icon) or ot:GetParent() ~= aura then return end
    ot.icon:SetSize(16, 16)
    place(ot.icon, "CENTER", aura, "BOTTOMRIGHT", -3, 3)
    if ot.time then
        place(ot.time, "BOTTOM", aura, "TOP", 0, 2)
        ot.time:SetJustifyH("CENTER")
        smallFont(ot.time, 9)
    end
end

-- PallyPower's own look pass (texture/border options): flat class buttons and chips with a kit edge; the
-- medallions draw their own shapes, so their square backdrop goes.
local function dressAll()
    local pp = _G.PallyPower
    if not pp then return end
    local er, eg, eb, ea = edgeColour()
    local function flat(b, darkEdge)
        if not (b and b.SetBackdrop) then return end
        local r, g, bl, a
        if b.GetBackdropColor then r, g, bl, a = b:GetBackdropColor() end
        b:SetBackdrop(FLAT_BACKDROP)
        if r then b:SetBackdropColor(r, g, bl, a) end
        if darkEdge then b:SetBackdropBorderColor(0, 0, 0, 0.9) else b:SetBackdropBorderColor(er, eg, eb, ea) end
    end
    for i, c in ipairs(pp.classButtons or {}) do
        flat(c, style ~= "list")
        if pp.oathButtons and pp.oathButtons[i] then flat(pp.oathButtons[i]) end
        for _, p in ipairs((pp.playerButtons or {})[i] or {}) do flat(p) end
    end
    for _, m in ipairs({ pp.auraButton, pp.autoButton }) do
        if m and m.SetBackdrop then pcall(m.SetBackdrop, m, nil) end
    end
end

---------------------------------------------------------------------------
-- The style picker inside PallyPower's own options, next to its layout list (an AceConfig "select" whose values
-- include "Layout 1"). PallyPower's layouts no longer place the bar while the skin is on.
---------------------------------------------------------------------------
local function findLayoutGroup(node, depth)
    if type(node) ~= "table" or (depth or 0) > 8 or type(node.args) ~= "table" then return nil end
    for key, child in pairs(node.args) do
        if type(child) == "table" and child.type == "select" and type(child.values) == "table" and child.values["Layout 1"] then
            return node, key, child
        end
    end
    for _, child in pairs(node.args) do
        local g, k, c = findLayoutGroup(child, (depth or 0) + 1)
        if g then return g, k, c end
    end
end

local function hookOptions(pp)
    local group, _, layout = findLayoutGroup(pp.options)
    if not group or group.args.encoreStyle then return end
    local values = {}
    for _, s in ipairs(R.PALLY_STYLES) do values[s[1]] = s[2] end
    group.args.encoreStyle = {
        type = "select", name = "Encore style", values = values,
        desc = "How Encore-Reskin draws the buff bar (takes effect after a reload). While Encore-Reskin's PallyPower skin is on, it places the bar instead of the layout list.",
        order = (type(layout.order) == "number" and layout.order or 0) + 0.5,
        get = function() return R.PallyStyle() end,
        set = function(_, v) R.SetPallyStyle(v) end,
    }
    local registry = LibStub and LibStub("AceConfigRegistry-3.0", true)
    if registry then registry:NotifyChange("PallyPower") end
end

R.Register("pallypower", {
    name = "PallyPower",
    addons = { "PallyPower" },
    about = "Redesigns PallyPower's buff bar in the Encore look, as an icon bar, a status list or a compact grid (pick the style below or in PallyPower's options). Aura and blessings only: the seal button is hidden. Assigning blessings works as before.",
    apply = function()
        local pp = _G.PallyPower
        if type(pp) ~= "table" then return end
        style = R.PallyStyle(); S = STYLE[style]; applied = style
        -- medallions take PallyPower's state colour on their ring, class buttons keep it as their fill
        if type(pp.ApplyBackdrop) == "function" then
            local own = pp.ApplyBackdrop
            pp.ApplyBackdrop = function(self, button, preset)
                if button and button.encoreRing and type(preset) == "table" then
                    button.encoreRing:SetVertexColor(preset.r or 0.3, preset.g or 0.3, preset.b or 0.3, 1)
                    return
                end
                return own(self, button, preset)
            end
        end
        if type(pp.UpdateButton) == "function" then
            local own = pp.UpdateButton
            pp.UpdateButton = function(self, button, baseName, classID)
                local ce, cd, se, sd, nhave, nneed, nspecial = own(self, button, baseName, classID)
                pcall(paintClass, _G[baseName], classID, ce, cd, se, sd)
                return ce, cd, se, sd, nhave, nneed, nspecial
            end
        end
        if pp.ApplySkin then hooksecurefunc(pp, "ApplySkin", dressAll) end
        if pp.UpdateLayout then hooksecurefunc(pp, "UpdateLayout", function(self) arrange(self); placeOathTimer(self) end) end
        if pp.UpdateOathTimer then hooksecurefunc(pp, "UpdateOathTimer", placeOathTimer) end
        -- the chips open towards the middle of the screen: placed again after the bar is moved
        if pp.DragStop then hooksecurefunc(pp, "DragStop", function(self) if not InCombatLockdown() then arrange(self) end end) end
        -- PallyPower builds its buttons and options as the player logs in; dress and place them once that is done
        local function settle()
            if pp.opt then hookOptions(pp) end
            if not pp.Header then return end
            R.OutOfCombat(function()
                arrange(pp)
                dressAll()
                placeOathTimer(pp)
                if pp.UpdateRoster then pp:UpdateRoster() end
            end)
        end
        if IsLoggedIn and IsLoggedIn() then C_Timer.After(0, settle) else
            local f = CreateFrame("Frame")
            f:RegisterEvent("PLAYER_ENTERING_WORLD")
            f:SetScript("OnEvent", function(self) self:UnregisterAllEvents(); C_Timer.After(0, settle) end)
        end
    end,
})
