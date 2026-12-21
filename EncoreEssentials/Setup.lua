-- Encore Essentials: the setup window, in three steps down a rail on the left.
--   Look     pick Soft or Encore (a small drawing of a window in each), and the battleground widgets' look
--   Modules  a switch for each module, with what it needs (Auctionator, QuestieDB, ...) and whether that is found
--   Ready    the choices, what's new and where to find things
-- Nothing changes until the button at the bottom of the last step: "Done" when everything is as it was, "Reload UI"
-- when something changed (the game only loads or unloads addons on a reload, and a new look shows after one).
--
-- Shown on the first login after installing Encore, and once on the first login after a full release from
-- SETUP_FROM for players who already had Encore; both times in place of the What's new window (WhatsNew.lua).
-- /encore setup and the Setup button in the Encore window open it any time.
local _, ns = ...
local L = ns.L
local Encore = ns.Encore

local MEDIA = "Interface\\AddOns\\EncoreEssentials\\Media\\"

-- Every module the window can list, in order. A module whose folder isn't installed is left out.
-- needs: the folder this one depends on; while that one is off, this one can't load either.
-- uses: an addon it works with (label, found/missing tone); auctionator: needs Auctionator.
local MODULES = {
    { folder = "EncoreEssentials_Stonks", name = "Encore-Stonks", icon = MEDIA .. "encore-stonks-icon",
      short = L.SETUP_STONKS_SHORT, text = L.SETUP_STONKS_TEXT, auctionator = true, slash = "/encore stonks" },
    { folder = "EncoreEssentials_Farm", name = "Encore-Farm", icon = MEDIA .. "encore-farm-icon",
      short = L.SETUP_FARM_SHORT, text = L.SETUP_FARM_TEXT, slash = "/efarm", slashText = L.SETUP_SLASH_FARM },
    { folder = "EncoreEssentials_PvP", name = "Encore-PvP", icon = MEDIA .. "encore-pvp-icon",
      short = L.SETUP_PVP_SHORT, text = L.SETUP_PVP_TEXT, slash = "/epvp",
      slashText = L.SETUP_SLASH_PVP },
    { folder = "EncoreEssentials_Professions", name = "Encore-Professions", icon = MEDIA .. "encore-professions-icon",
      short = L.SETUP_PROF_SHORT, text = L.SETUP_PROF_TEXT, uses = "GatherLite", slash = "/eprof",
      slashText = L.SETUP_SLASH_PROF },
    { folder = "EncoreEssentials_AtlasLoot", name = "Encore-AtlasLoot",
      icon = "Interface\\AddOns\\EncoreEssentials_AtlasLoot\\Media\\encore-atlasloot-icon",
      short = L.SETUP_ATLASLOOT_SHORT, text = L.SETUP_ATLASLOOT_TEXT, uses = "AtlasLootContinued", slash = "/eal",
      slashText = L.SETUP_SLASH_ATLASLOOT },
    { folder = "EncoreEssentials_Reskin", name = "Encore-Reskin", icon = MEDIA .. "encore-reskin-icon",
      short = L.SETUP_RESKIN_SHORT, text = L.SETUP_RESKIN_TEXT, slash = "/ereskin", slashText = L.SETUP_SLASH_RESKIN },
}
Encore.SETUP_MODULES = MODULES
Encore.SETUP_FROM = "0.2.6" -- the first full release that shows the window to players who already have Encore

local WIDTH, HEIGHT = 780, 560
local RAIL_W, BOTTOM = 176, 52
local VIEW_W = WIDTH - 12 - RAIL_W - 8 - 12
local LOOKS = {
    { key = "modern", name = L.LOOK_MODERN, text = L.SETUP_LOOK_SOFT, sketch = MEDIA .. "setup-look-soft" },
    { key = "encore", name = L.LOOK_ENCORE, text = L.SETUP_LOOK_ENCORE, sketch = MEDIA .. "setup-look-encore" },
}
local SKETCH_U, SKETCH_V = 240 / 256, 225 / 256 -- the drawing's part of its 256 x 256 texture
local STEPS = { L.SETUP_STEP_LOOK, L.SETUP_STEP_MODULES, L.SETUP_STEP_READY }

local frame
local list = {}      -- installed modules
local byFolder = {}
local state = { step = 1, notes = nil, localOnly = false }

local function playerName() return (UnitName("player")) end

-- Enabled for this character, either just for it or for all characters. A module that is loaded right now is on.
-- WoW Forever names have a surname: the game may know the character by the whole name, so both are asked.
function Encore:IsModuleEnabled(folder)
    if C_AddOns.IsAddOnLoaded(folder) then return true end
    for _, who in ipairs({ Encore.FullName and Encore.FullName("player") or playerName(), playerName() }) do
        local ok, s = pcall(C_AddOns.GetAddOnEnableState, folder, who)
        if ok and type(s) == "number" and s > 0 then return true end
    end
    return false
end

-- What the player has picked, after dependencies: a module whose required module is off is off too.
local function effective(m)
    if not m.wanted then return false end
    local need = m.needs and byFolder[m.needs]
    if need then return effective(need) end
    return true
end

local function changes()
    local off, on = {}, {}
    for _, m in ipairs(list) do
        if m.wanted ~= m.was then
            if m.wanted then on[#on + 1] = m.name else off[#off + 1] = m.name end
        elseif m.needs and byFolder[m.needs] and not effective(m) and m.was then
            off[#off + 1] = m.name -- stops loading because the module it needs is turned off
        end
    end
    return off, on
end

local function settings() return Encore.db.settings end
local function lookChanged() return state.look ~= (settings().look or "encore") end
local function needsReload()
    local off, on = changes()
    return #off > 0 or #on > 0 or lookChanged()
end

local function apply()
    local character = state.localOnly and playerName() or nil
    local changed = false
    for _, m in ipairs(list) do
        if m.wanted ~= m.was then
            changed = true
            if m.wanted then
                pcall(C_AddOns.EnableAddOn, m.folder, character)
            else
                pcall(C_AddOns.DisableAddOn, m.folder, character)
            end
        end
    end
    settings().widgetLook = state.widgetLook ~= "look" and state.widgetLook or nil
    if lookChanged() then
        settings().look = state.look
        changed = true
    end
    if not changed then
        frame:Hide()
        return
    end
    if C_AddOns.SaveAddOns then pcall(C_AddOns.SaveAddOns) end
    ReloadUI()
end

local function lookName(key)
    for _, l in ipairs(LOOKS) do if l.key == key then return l.name end end
    return key
end

---------------------------------------------------------------------------
-- Step 1: Look
---------------------------------------------------------------------------
local function buildLook(v)
    local UI = Encore.UI
    local page = CreateFrame("Frame", nil, v)
    page:SetAllPoints()
    local title = UI.Text(page, "GameFontNormalLarge", L.SETUP_LOOK_TITLE, UI.GOLD)
    title:SetPoint("TOPLEFT", 4, -2)
    local intro = UI.Text(page, "GameFontHighlight", L.SETUP_LOOK_INTRO, UI.INK)
    intro:SetPoint("TOPLEFT", 4, -28)
    intro:SetWidth(VIEW_W - 8)

    local cw = math.floor((VIEW_W - 10 * (#LOOKS - 1)) / #LOOKS)
    page.cards = {}
    for i, l in ipairs(LOOKS) do
        local c = CreateFrame("Button", nil, page)
        c:SetSize(cw, 300)
        c:SetPoint("TOPLEFT", (i - 1) * (cw + 10), -62)
        UI.Card(c)
        local hl = c:CreateTexture(nil, "HIGHLIGHT")
        hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1)
        hl:SetColorTexture(1, 0.9, 0.6, 0.05)
        local sketch = c:CreateTexture(nil, "ARTWORK")
        sketch:SetPoint("TOP", 0, -12)
        sketch:SetSize(math.floor(150 * SKETCH_U / SKETCH_V + 0.5), 150) -- the drawing keeps its own shape
        sketch:SetTexture(l.sketch)
        sketch:SetTexCoord(0, SKETCH_U, 0, SKETCH_V)
        c.name = UI.Text(c, "GameFontNormalLarge", l.name)
        c.name:SetPoint("TOPLEFT", 12, -176)
        local text = UI.Text(c, "GameFontHighlightSmall", l.text, UI.INK)
        text:SetPoint("TOPLEFT", 12, -202)
        text:SetWidth(cw - 24)
        text:SetSpacing(2)
        -- the radio: a ring, with a dot inside on the picked card
        c.ring = c:CreateTexture(nil, "ARTWORK")
        c.ring:SetTexture(UI.MEDIA .. "soft-ring")
        c.ring:SetSize(18, 18)
        c.ring:SetPoint("BOTTOMLEFT", 12, 14)
        c.dot = UI.Dot(c)
        c.dot:SetSize(8, 8)
        c.dot:SetPoint("CENTER", c.ring)
        c.pick = UI.Text(c, "GameFontHighlightSmall", "")
        c.pick:SetPoint("LEFT", c.ring, "RIGHT", 8, 0)
        c:SetScript("OnClick", function()
            state.look = l.key
            PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
            frame:Refresh()
        end)
        c.key = l.key
        page.cards[i] = c
    end

    if byFolder.EncoreEssentials_PvP then
        local choices = { { "look", L.SETUP_WIDGETS_SAME } }
        for _, l in ipairs(LOOKS) do choices[#choices + 1] = { l.key, l.name } end
        page.widgets = UI.Choice(page, L.SETUP_WIDGETS, choices, function(key)
            state.widgetLook = key
            frame:Refresh()
        end, 200)
        page.widgets:SetWidth(370)
        page.widgets:SetPoint("TOPLEFT", 4, -375)
    end
    local note = UI.Text(page, "GameFontHighlightSmall", L.SETUP_LOOK_NOTE, UI.DIM)
    note:SetPoint("TOPLEFT", 4, -410)

    function page:Refresh()
        for _, c in ipairs(self.cards) do
            local on = c.key == state.look
            c:SetPicked(on)
            UI.Color(c.name, on and UI.GOLD or UI.INK)
            c.ring:SetVertexColor(on and UI.GOLD[1] or 1, on and UI.GOLD[2] or 1, on and UI.GOLD[3] or 1, on and 1 or 0.25)
            c.dot:SetShown(on)
            c.dot:SetVertexColor(UI.GOLD[1], UI.GOLD[2], UI.GOLD[3], 1)
            c.pick:SetText(on and L.SETUP_PICKED or L.SETUP_PICK)
            UI.Color(c.pick, on and UI.GOLD or UI.DIM)
        end
        if self.widgets then self.widgets:SetValue(state.widgetLook) end
    end
    return page
end

---------------------------------------------------------------------------
-- Step 2: Modules
---------------------------------------------------------------------------
-- What a module needs or works with, and whether that is there: text, tone
local function needLine(m)
    if m.needs and byFolder[m.needs] then
        local need = byFolder[m.needs]
        if not effective(need) then return L.SETUP_NEEDS_OFF:format(need.name), "bad" end
        return L.SETUP_NEEDS:format(need.name), "dim"
    end
    if m.auctionator then
        if C_AddOns.DoesAddOnExist("Auctionator") then return L.SETUP_AUCTIONATOR_FOUND, "good" end
        return L.SETUP_AUCTIONATOR_MISSING, "bad"
    end
    if m.uses then
        if C_AddOns.DoesAddOnExist(m.uses) then return L.SETUP_USES_FOUND:format(m.uses), "good" end
        return L.SETUP_USES_MISSING:format(m.uses), "dim"
    end
    return nil
end

local function moduleRow(page, y, icon, name, short)
    local UI = Encore.UI
    local r = CreateFrame("Frame", nil, page)
    r:SetPoint("TOPLEFT", 0, -y)
    r:SetSize(VIEW_W, 50)
    UI.Card(r)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(36, 36)
    r.icon:SetPoint("TOPLEFT", 8, -7)
    r.icon:SetTexture(icon)
    r.name = UI.Text(r, "GameFontHighlight", name)
    r.name:SetPoint("TOPLEFT", 54, -8)
    r.short = UI.Text(r, "GameFontHighlightSmall", short, UI.DIM)
    r.short:SetPoint("TOPLEFT", 54, -27)
    r.short:SetWidth(VIEW_W - 330)
    r.short:SetWordWrap(false)
    r.dot = UI.Dot(r)
    r.dot:SetPoint("TOPRIGHT", -259, -22)
    r.need = UI.Text(r, "GameFontHighlightSmall", "")
    r.need:SetPoint("TOPLEFT", r, "TOPRIGHT", -256, -18)
    r.need:SetWidth(190)
    r.need:SetWordWrap(false)
    r.switch = UI.Switch(r)
    r.switch:SetPoint("TOPRIGHT", -12, -15)
    return r
end

local function buildModules(v)
    local UI = Encore.UI
    local page = CreateFrame("Frame", nil, v)
    page:SetAllPoints()
    local title = UI.Text(page, "GameFontNormalLarge", L.SETUP_MODULES_TITLE, UI.GOLD)
    title:SetPoint("TOPLEFT", 4, -2)
    local intro = UI.Text(page, "GameFontHighlight", L.SETUP_MODULES_INTRO, UI.INK)
    intro:SetPoint("TOPLEFT", 4, -28)
    intro:SetWidth(VIEW_W - 8)

    local y = 58
    local base = moduleRow(page, y, MEDIA .. "encore-icon", "Encore Essentials", L.SETUP_BASE_SHORT)
    base.dot:Hide()
    base.need:SetText(L.SETUP_ALWAYS_ON)
    UI.Color(base.need, UI.DIM)
    base.switch:SetOn(true)
    base.switch:SetLocked(true)
    y = y + 56
    page.rows = {}
    for _, m in ipairs(list) do
        local r = moduleRow(page, y, m.icon, m.name, m.short)
        r.switch:SetScript("OnClick", function(self)
            if self.locked then return end
            m.wanted = not effective(m)
            PlaySound(m.wanted and (SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
                or (SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF or 857))
            frame:Refresh()
        end)
        r:EnableMouse(true)
        UI.Tooltip(r, m.name, m.text)
        r.module = m
        page.rows[#page.rows + 1] = r
        y = y + 56
    end

    local only = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
    only:SetSize(24, 24)
    only:SetPoint("TOPLEFT", 0, -(y + 4))
    local onlyText = only.Text or only.text or only:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    onlyText:ClearAllPoints()
    onlyText:SetPoint("LEFT", only, "RIGHT", 2, 0)
    onlyText:SetFontObject(GameFontHighlightSmall)
    onlyText:SetText(L.SETUP_THIS_CHAR)
    only:SetScript("OnClick", function(self)
        state.localOnly = self:GetChecked() and true or false
        frame:Refresh()
    end)
    UI.Tooltip(only, L.SETUP_THIS_CHAR, L.SETUP_THIS_CHAR_TIP)
    page.only = only

    page.message = CreateFrame("Frame", nil, page)
    page.message:SetPoint("TOPLEFT", 180, -(y + 2))
    page.message:SetSize(VIEW_W - 180, 28)
    UI.Card(page.message, true)
    page.message.text = UI.Text(page.message, "GameFontHighlightSmall", "")
    page.message.text:SetPoint("LEFT", 10, 0)
    page.message.text:SetPoint("RIGHT", -10, 0)
    page.message.text:SetWordWrap(false)

    function page:Refresh()
        for _, r in ipairs(self.rows) do
            local m = r.module
            local on = effective(m)
            local need = m.needs and byFolder[m.needs]
            r.icon:SetDesaturated(not on)
            local shade = on and 1 or 0.55
            r.icon:SetVertexColor(shade, shade, shade)
            UI.Color(r.name, on and { 1, 1, 1 } or UI.DIM)
            r.switch:SetOn(on)
            r.switch:SetLocked(need and not effective(need))
            local text, tone = needLine(m)
            r.dot:SetShown(text ~= nil)
            r.dot:SetTone(tone)
            r.need:SetText(text or "")
            UI.Color(r.need, tone == "good" and UI.GREEN or tone == "bad" and UI.ToneColor("bad") or UI.DIM)
        end
        self.only:SetChecked(state.localOnly)
        local off, on = changes()
        local who = state.localOnly and L.SETUP_WHO_CHAR or L.SETUP_WHO_ALL
        local parts = {}
        if #off > 0 then parts[#parts + 1] = L.SETUP_TURN_OFF:format(who, "|cffff6a5c" .. table.concat(off, ", ") .. "|r") end
        if #on > 0 then parts[#parts + 1] = L.SETUP_TURN_ON:format(who, "|cff73d966" .. table.concat(on, ", ") .. "|r") end
        self.message:SetShown(#parts > 0)
        self.message.text:SetText(table.concat(parts, " ") .. " " .. L.SETUP_RELOADS_END)
    end
    return page
end

---------------------------------------------------------------------------
-- Step 3: Ready
---------------------------------------------------------------------------
local function buildReady(v)
    local UI = Encore.UI
    local page = CreateFrame("Frame", nil, v)
    page:SetAllPoints()
    local title = UI.Text(page, "GameFontNormalLarge", L.SETUP_READY_TITLE, UI.GOLD)
    title:SetPoint("TOPLEFT", 4, -2)
    page.intro = UI.Text(page, "GameFontHighlight", "", UI.INK)
    page.intro:SetPoint("TOPLEFT", 4, -28)

    local half = math.floor((VIEW_W - 10) / 2)
    local a = CreateFrame("Frame", nil, page)
    a:SetPoint("TOPLEFT", 0, -60)
    a:SetSize(half, 150)
    UI.Card(a)
    UI.Text(a, "GameFontNormal", L.SETUP_CHOICES, UI.GOLD):SetPoint("TOPLEFT", 12, -10)
    page.values = {}
    for i, key in ipairs({ L.SETUP_STEP_LOOK, L.SETUP_WIDGETS, L.SETUP_MODULES_ON, L.SETUP_TURNED_OFF }) do
        local k = UI.Text(a, "GameFontHighlightSmall", key, UI.DIM)
        k:SetPoint("TOPLEFT", 12, -(40 + (i - 1) * 24))
        local val = UI.Text(a, "GameFontHighlightSmall", "", { 1, 1, 1 })
        val:SetPoint("TOPRIGHT", -12, -(40 + (i - 1) * 24))
        val:SetWidth(half - 24 - 130)
        val:SetJustifyH("RIGHT")
        val:SetWordWrap(false)
        page.values[i] = val
    end

    local b = CreateFrame("Frame", nil, page)
    b:SetPoint("TOPLEFT", half + 10, -60)
    b:SetSize(half, 150)
    UI.Card(b)
    page.newTitle = UI.Text(b, "GameFontNormal", "", UI.GOLD)
    page.newTitle:SetPoint("TOPLEFT", 12, -10)
    local full = CreateFrame("Button", nil, b)
    full:SetSize(60, 16)
    full:SetPoint("TOPRIGHT", -12, -9)
    full.text = UI.Text(full, "GameFontHighlightSmall", L.SETUP_FULL_LIST, UI.COPPER)
    full.text:SetPoint("RIGHT")
    full:SetScript("OnEnter", function() UI.Color(full.text, UI.GOLD) end)
    full:SetScript("OnLeave", function() UI.Color(full.text, UI.COPPER) end)
    full:SetScript("OnClick", function() Encore:ShowWhatsNew(state.notes) end)
    page.news = {}
    for i = 1, 4 do
        local dot = UI.Dot(b)
        local fs = UI.Text(b, "GameFontHighlightSmall", "", UI.INK)
        fs:SetWidth(half - 40)
        if fs.SetMaxLines then fs:SetMaxLines(2) else fs:SetWordWrap(false) end
        fs.dot = dot
        page.news[i] = fs
    end

    local c = CreateFrame("Frame", nil, page)
    c:SetPoint("TOPLEFT", 0, -220)
    c:SetSize(VIEW_W, 160)
    UI.Card(c)
    UI.Text(c, "GameFontNormal", L.SETUP_WHERE, UI.GOLD):SetPoint("TOPLEFT", 12, -10)
    page.commands = c
    page.cmd = {}

    function page:Refresh()
        local nOff = 0
        for _, m in ipairs(list) do if not effective(m) then nOff = nOff + 1 end end
        self.intro:SetText(needsReload() and L.SETUP_READY_RELOAD or L.SETUP_READY_DONE)
        local offNames = {}
        for _, m in ipairs(list) do if not effective(m) then offNames[#offNames + 1] = m.name end end
        self.values[1]:SetText(lookName(state.look))
        self.values[2]:SetText(state.widgetLook == "look" and L.SETUP_WIDGETS_SAME or lookName(state.widgetLook))
        self.values[3]:SetText(L.SETUP_N_OF:format(#list - nOff, #list))
        self.values[4]:SetText(#offNames > 0 and table.concat(offNames, ", ") or L.SETUP_NONE)

        -- What's new: the first lines of the newest entry
        local entry = state.notes and state.notes[1]
        self.newTitle:SetText(L.SETUP_WHATSNEW:format(entry and entry.version or Encore.version))
        local y = 40
        for i, fs in ipairs(self.news) do
            local text = entry and entry.lines[i]
            fs:SetShown(text ~= nil and y < 136)
            fs.dot:SetShown(fs:IsShown())
            if fs:IsShown() then
                fs:SetText(text)
                fs:ClearAllPoints()
                fs:SetPoint("TOPLEFT", 28, -y)
                fs.dot:ClearAllPoints()
                fs.dot:SetPoint("TOPLEFT", 14, -(y + 4))
                y = y + math.min(fs:GetStringHeight(), 26) + 8
            end
        end

        -- Where to find things: the minimap button and the base command across the top, then two columns
        for _, fs in ipairs(self.cmd) do fs:Hide() end
        local rows = { { L.SETUP_MINIMAP, L.SETUP_MINIMAP_TEXT }, { "/encore", L.SETUP_SLASH_ENCORE } }
        for _, m in ipairs(list) do
            if effective(m) then rows[#rows + 1] = { m.slash, m.slashText or m.name } end
        end
        local n = 0
        local function cell(text, colour, x, top, width)
            n = n + 1
            local fs = self.cmd[n]
            if not fs then
                fs = UI.Text(self.commands, "GameFontHighlightSmall", "")
                fs:SetWordWrap(false)
                self.cmd[n] = fs
            end
            fs:SetText(text)
            UI.Color(fs, colour)
            fs:ClearAllPoints()
            fs:SetPoint("TOPLEFT", x, -top)
            fs:SetWidth(width)
            fs:Show()
        end
        for i, row in ipairs(rows) do
            local col, line = 0, 0
            if i > 1 then col, line = (i - 2) % 2, 1 + math.floor((i - 2) / 2) end
            local x, top = 12 + col * (VIEW_W / 2), 38 + line * 28
            cell(row[1], UI.GOLD, x, top, 96)
            cell(row[2], UI.INK, x + 100, top, i == 1 and VIEW_W - 130 or VIEW_W / 2 - 120)
        end
    end
    return page
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local function buildRail(top)
    local UI = Encore.UI
    local rail = UI.Well(frame)
    rail:SetPoint("TOPLEFT", 12, -top)
    rail:SetPoint("BOTTOMLEFT", 12, BOTTOM)
    rail:SetWidth(RAIL_W)
    local head = UI.Text(rail, "GameFontNormal", "Encore " .. tostring(Encore.version), UI.GOLD)
    head:SetPoint("TOPLEFT", 12, -10)
    rail.steps = {}
    for i, name in ipairs(STEPS) do
        local y = 40 + (i - 1) * 44
        local r = CreateFrame("Button", nil, rail)
        r:SetPoint("TOPLEFT", 6, -y)
        r:SetSize(RAIL_W - 12, 38)
        r.sel = CreateFrame("Frame", nil, r)
        r.sel:SetAllPoints()
        UI.Card(r.sel, true)
        r.sel:SetPicked(true)
        r.circle = UI.Dot(r)
        r.circle:SetSize(22, 22)
        r.circle:SetPoint("LEFT", 8, 0)
        r.num = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        r.num:SetPoint("CENTER", r.circle)
        r.num:SetText(i)
        r.check = r:CreateTexture(nil, "OVERLAY")
        r.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        r.check:SetSize(18, 18)
        r.check:SetPoint("CENTER", r.circle)
        r.label = UI.Text(r, "GameFontHighlight", name)
        r.label:SetPoint("LEFT", 40, 0)
        r:SetScript("OnClick", function()
            state.step = i
            frame:Refresh()
        end)
        if i < #STEPS then
            local line = rail:CreateTexture(nil, "ARTWORK")
            line:SetColorTexture(0.85, 0.69, 0.47, 0.3)
            line:SetSize(1, 6)
            line:SetPoint("TOPLEFT", 24, -(y + 38))
        end
        rail.steps[i] = r
    end
    local again = UI.Text(rail, "GameFontHighlightSmall", L.SETUP_AGAIN, UI.DIM)
    again:SetPoint("BOTTOMLEFT", 12, 10)
    again:SetWidth(RAIL_W - 22)
    again:SetSpacing(2)
    function rail:Refresh()
        for i, r in ipairs(self.steps) do
            local on, done = i == state.step, i < state.step
            r.sel:SetShown(on)
            local c = done and UI.GREEN or on and UI.GOLD or { 0, 0, 0 }
            r.circle:SetVertexColor(c[1], c[2], c[3], (done or on) and 1 or 0.5)
            r.num:SetShown(not done)
            r.num:SetTextColor(on and 0.1 or 0.64, on and 0.07 or 0.57, on and 0.03 or 0.47)
            r.check:SetShown(done)
            r.check:SetVertexColor(0.06, 0.13, 0.05)
            UI.Color(r.label, on and UI.GOLD or done and UI.INK or UI.DIM)
        end
    end
    return rail
end

local function createWindow()
    local UI = Encore.UI
    frame = CreateFrame("Frame", "EncoreEssentialsSetupFrame", UIParent, "PortraitFrameTemplate")
    frame:Hide()
    tinsert(UISpecialFrames, "EncoreEssentialsSetupFrame") -- Escape closes it and keeps everything as it is
    for _, m in ipairs(MODULES) do
        if C_AddOns.DoesAddOnExist(m.folder) then
            list[#list + 1] = m
            byFolder[m.folder] = m
        end
    end
    -- the Modules step has room for five rows; each one more makes the window a row taller
    frame:SetSize(WIDTH, HEIGHT + 56 * math.max(0, #list - 5))
    frame:SetPoint("CENTER")
    if frame.SetDontSavePosition then frame:SetDontSavePosition(true) end
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    if frame.CloseButton then frame.CloseButton:SetScript("OnClick", function() frame:Hide() end) end
    UI.Skin(frame, MEDIA .. "encore-icon") -- the shared Encore frame; large enough for the Encore mark
    frame.title:SetText(L.SETUP_TITLE)

    local top = -UI.PaneTop(-66) -- the Encore frame has the portrait in the corner
    frame.rail = buildRail(top)
    local v = CreateFrame("Frame", nil, frame)
    v:SetPoint("TOPLEFT", 12 + RAIL_W + 8, -top)
    v:SetPoint("BOTTOMRIGHT", -12, BOTTOM)
    frame.pages = { buildLook(v), buildModules(v), buildReady(v) }

    frame.back = UI.Button(frame, L.SETUP_BACK, function()
        state.step = math.max(1, state.step - 1)
        frame:Refresh()
    end, 110)
    frame.back:SetHeight(26)
    frame.back:SetPoint("BOTTOMRIGHT", -140, 14)
    frame.go = UI.Button(frame, L.SETUP_NEXT, function()
        if state.step < #STEPS then
            state.step = state.step + 1
            frame:Refresh()
        else
            apply()
        end
    end, 116, "on")
    frame.go:SetHeight(26)
    frame.go:SetPoint("BOTTOMRIGHT", -16, 14)

    local skip = CreateFrame("Button", nil, frame)
    skip:SetSize(90, 18)
    skip:SetPoint("BOTTOMLEFT", 18, 18)
    skip.text = UI.Text(skip, "GameFontHighlightSmall", L.SETUP_SKIP, UI.DIM)
    skip.text:SetPoint("LEFT")
    skip:SetScript("OnEnter", function() UI.Color(skip.text, UI.INK) end)
    skip:SetScript("OnLeave", function() UI.Color(skip.text, UI.DIM) end)
    skip:SetScript("OnClick", function() frame:Hide() end)

    function frame:Refresh()
        self.rail:Refresh()
        for i, page in ipairs(self.pages) do
            page:SetShown(i == state.step)
            if i == state.step then page:Refresh() end
        end
        self.back:SetShown(state.step > 1)
        if state.step < #STEPS then
            self.go:SetText(L.SETUP_NEXT)
        else
            self.go:SetText(needsReload() and L.SETUP_RELOAD or L.SETUP_DONE)
        end
    end

    frame:SetScript("OnShow", function(self)
        self:ClearAllPoints()
        self:SetPoint("CENTER")
        PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_OPEN or 839)
    end)
    frame:SetScript("OnHide", function() PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_CLOSE or 840) end)
end

-- notes: What's new entries for the Ready step (the launch after an update), or nil for the latest notes.
-- update: true on the launch after an update.
function Encore:ShowSetup(notes, update)
    if not frame then createWindow() end
    for _, m in ipairs(list) do
        m.was = self:IsModuleEnabled(m.folder)
        m.wanted = m.was
    end
    state.notes = (notes and #notes > 0) and notes or (self.WhatsNewEntries and self:WhatsNewEntries()) or nil
    state.update = update
    state.step = 1
    state.localOnly = false
    state.look = settings().look == "modern" and "modern" or "encore"
    state.widgetLook = (settings().widgetLook == "modern" or settings().widgetLook == "encore") and settings().widgetLook or "look"
    frame:Refresh()
    frame:Show()
end
