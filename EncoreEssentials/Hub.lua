-- Encore Essentials: the Encore window. Opens in the middle of the screen from the minimap button (left-click) or
-- the addon compartment. A tile for each module, side by side: its icon at full size (click it to open the module,
-- hover for what it does and its slash command), its name, what it is doing right now, and big buttons, with a cog
-- for the module's options page. A module that is turned off gets a big Turn on button (one reload). Under the tiles
-- is Encore Essentials itself: the look, Options, What's new and Setup. 822 wide, so it carries the Encore mark.
local _, ns = ...
local L = ns.L
local Encore = ns.Encore

local MEDIA = "Interface\\AddOns\\EncoreEssentials\\Media\\"
local COG = "Interface\\Buttons\\UI-OptionsButton"

local function stonks() return Encore.modules.Stonks end
local function farm() return Encore.modules.Farm end
local function reskin() return Encore.modules.Reskin end

local function loadPvP() return Encore:LoadModule("PvP", "EncoreEssentials_PvP", L.PVP_MISSING) end
local function loadProfessions()
    return Encore:LoadModule("Professions", "EncoreEssentials_Professions", L.PROFESSIONS_MISSING)
end

-- The modules shown in the window, in order. New modules are added here (Encore-Loot's tile goes first, where
-- Encore-DB's was).
-- short: one line on what it does; slash: its command; buttons: { label, onClick, tooltip } (label may be a
-- function for a switch); options: returns its options page; needs: the module it can't load without.
Encore.MODULE_LIST = {
    {
        name = "Encore-Loot",
        folder = "EncoreEssentials_Loot",
        icon = MEDIA .. "encore-db-icon",
        desc = L.MODULE_LOOT_DESC,
        short = L.SETUP_LOOT_SHORT,
        slash = "/encore loot",
        missing = L.LOOT_MISSING,
        buttons = { { L.HUB_OPEN, function() Encore:ToggleLoot() end } },
    },
    {
        name = "Encore-Stonks",
        folder = "EncoreEssentials_Stonks",
        icon = MEDIA .. "encore-stonks-icon",
        desc = L.MODULE_STONKS_DESC,
        short = L.SETUP_STONKS_SHORT,
        slash = "/encore stonks",
        missing = L.STONKS_MISSING,
        buttons = {
            { L.HUB_OPEN, function() Encore:ToggleStonks() end },
            { L.HUB_DEALS, function()
                local s = stonks()
                if not (s and s.Deals and s.Deals.Open and s.Deals.Open()) then Encore:Print(L.HUB_DEALS_AH) end
            end, L.HUB_DEALS_TIP },
        },
        options = function() return stonks() and stonks().optionsCategory end,
        status = function()
            local s = stonks()
            if not s then return nil end
            if s.HasAuctionator and not s:HasAuctionator() then return L.STATUS_STONKS_OFF, "bad" end
            if s.HookProblem and s:HookProblem() then return L.STATUS_STONKS_HOOK, "bad" end
            if s.IsRecording and s:IsRecording() then return L.STATUS_STONKS_ON, "good" end
            return L.STATUS_STONKS_WAIT, "dim"
        end,
    },
    {
        name = "Encore-Farm",
        folder = "EncoreEssentials_Farm",
        icon = MEDIA .. "encore-farm-icon",
        desc = L.MODULE_FARM_DESC,
        short = L.SETUP_FARM_SHORT,
        slash = "/efarm",
        missing = L.FARM_MISSING,
        buttons = {
            { L.HUB_OPEN, function() local f = farm(); if f then f.Toggle() end end },
            { L.HUB_HISTORY, function() local f = farm(); if f then f.ShowHistory() end end },
        },
        options = function() return farm() and farm().optionsCategory end,
        status = function()
            local f = farm()
            if not (f and f.Running) then return nil end
            if f.Running() then
                local t = f.Totals()
                return L.STATUS_FARM_ON:format(Encore.UI.Coins(f.PerHour(t.full), true)), "good"
            end
            return L.STATUS_FARM_OFF, "dim"
        end,
    },
    {
        name = "Encore-PvP",
        folder = "EncoreEssentials_PvP",
        icon = MEDIA .. "encore-pvp-icon",
        desc = L.MODULE_PVP_DESC,
        short = L.SETUP_PVP_SHORT,
        slash = "/epvp",
        missing = L.PVP_MISSING,
        buttons = {
            { L.HUB_OPEN, function()
                local p = loadPvP()
                if p then p:Toggle() end
            end },
            { L.HUB_HISTORY, function()
                local p = loadPvP()
                if p and p.ShowHistory then p:ShowHistory() end
            end },
        },
        status = function()
            local p = Encore.modules.PvP
            local q = _G.EncoreQoL -- the shared feature engine (in the core)
            if not (p and q and q.features) then return nil end
            local h = q.features.bgHistory
            local list = type(EncorePvPDB) == "table" and EncorePvPDB.history
            if h and h.active and type(list) == "table" then return L.STATUS_PVP:format(#list), "good" end
            return nil
        end,
    },
    {
        name = "Encore-Professions",
        folder = "EncoreEssentials_Professions",
        icon = MEDIA .. "encore-professions-icon",
        desc = L.MODULE_PROFESSIONS_DESC,
        short = L.SETUP_PROF_SHORT,
        slash = "/eprof",
        missing = L.PROFESSIONS_MISSING,
        -- one switch: the guide beside the profession window on or off
        buttons = {
            { function()
                local p = Encore.modules.Professions
                return (p and p.IsOn and p:IsOn()) and L.HUB_GUIDE_ON or L.HUB_GUIDE_OFF,
                    (p and p.IsOn and p:IsOn()) and true or false
            end, function()
                local p = loadProfessions()
                if not p then return end
                p:SetOn(not p:IsOn())
                if p:IsOn() then Encore:Print(L.PROFESSIONS_HOW) end
            end, L.HUB_GUIDE_TIP },
            { L.HUB_FISHING, function()
                local p = loadProfessions()
                if p and p.OpenFishing then p.OpenFishing() end
            end, L.HUB_FISHING_TIP },
        },
        status = function()
            local p = Encore.modules.Professions
            if not (p and p.IsOn) then return nil end
            if p:IsOn() then return L.STATUS_PROFESSIONS_ON, "good" end
            return L.STATUS_PROFESSIONS_OFF, "dim"
        end,
    },
    {
        name = "Encore-Reskin",
        folder = "EncoreEssentials_Reskin",
        icon = MEDIA .. "encore-reskin-icon",
        desc = L.MODULE_RESKIN_DESC,
        short = L.SETUP_RESKIN_SHORT,
        slash = "/ereskin",
        missing = L.RESKIN_MISSING,
        buttons = { { L.HUB_OPEN, function() local r = reskin(); if r and r.Show then r.Show() end end } },
        options = function() return reskin() and reskin().optionsCategory end,
        status = function()
            local r = reskin()
            if not (r and r.Counts) then return nil end
            if r.NeedsReload() then return L.STATUS_RESKIN_RELOAD, "good" end
            local on, installed = r.Counts()
            if installed == 0 then return L.STATUS_RESKIN_NONE, "dim" end
            return L.STATUS_RESKIN:format(on, installed), on > 0 and "good" or "dim"
        end,
    },
}

-- The module tiles in rows of three, each led by its icon at full size with big buttons under it; Encore Essentials itself
-- is the bar under them. The window is at least 822 wide (it carries the Encore mark): the tiles share that width,
-- 150 each with five modules; with more it grows so a tile stays 140 wide (922 with six).
local TILE_H, GAP, SIDE, FOOT, BASE_H = 270, 10, 16, 34, 66
local TILES = math.max(1, #Encore.MODULE_LIST)
local COLS = math.min(3, TILES) -- rows of three tiles (Det 2026-12-08)
local ROWS = math.ceil(TILES / COLS)
local WIDTH = math.max(822, COLS * 140 + (COLS - 1) * GAP + 2 * SIDE)
local TILE_W = math.floor((WIDTH - 2 * SIDE - (COLS - 1) * GAP) / COLS)
local TILES_H = ROWS * (TILE_H + GAP) - GAP
local ICON = 96
local function topY() return -Encore.UI.PaneTop(-66) end -- the Encore frame has the portrait, Soft the medallion
local function height() return topY() + TILES_H + GAP + BASE_H + FOOT end
local BIG = 30 -- button height
local LOOKS = { { "modern", L.LOOK_MODERN }, { "encore", L.LOOK_ENCORE } }

local frame
local pending = {} -- folders turned on in this session: they load after a reload

local function isInstalled(module)
    return not module.folder or C_AddOns.DoesAddOnExist(module.folder)
end

local function isOn(module)
    if not module.folder then return true end
    return Encore:IsModuleEnabled(module.folder)
end

StaticPopupDialogs["ENCORE_RELOAD_MODULE"] = {
    text = L.HUB_RELOAD_ON,
    button1 = RELOADUI or "Reload UI",
    button2 = LATER or CANCEL,
    OnAccept = function() ReloadUI() end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

-- Turns a module (and the module it needs) on for all characters; it loads after the reload.
local function turnOn(module)
    local folders = { module.folder }
    if module.needs and not Encore:IsModuleEnabled(module.needs) then folders[2] = module.needs end
    for _, folder in ipairs(folders) do
        pcall(C_AddOns.EnableAddOn, folder)
        pending[folder] = true
    end
    if C_AddOns.SaveAddOns then pcall(C_AddOns.SaveAddOns) end
    StaticPopup_Show("ENCORE_RELOAD_MODULE")
end

local function bigButton(parent, text, onClick, style)
    local b = Encore.UI.Button(parent, text, onClick, TILE_W - 20, style)
    b:SetHeight(BIG)
    b:SetNormalFontObject(GameFontNormal)
    b:SetHighlightFontObject(GameFontHighlight)
    return b
end

-- A module button: one that opens a window (Open, Deals, History) closes this window (Det 2026-12-02); a toggle
-- (a label that changes, like the Professions guide's "Guide: on") keeps it open and refreshes it.
local function runButton(b)
    b[2]()
    if not frame:IsShown() then return end
    if type(b[1]) == "function" then Encore:RefreshHub() else frame:Hide() end
end

local function createCard(module, index)
    local UI = Encore.UI
    -- the whole tile is a button: a click opens the module like its first button (Det 2026-12-02); the cog and the
    -- module's own buttons on it still do their own thing
    local c = CreateFrame("Button", nil, frame)
    c:SetSize(TILE_W, TILE_H)
    local col, row = (index - 1) % COLS, math.floor((index - 1) / COLS)
    c:SetPoint("TOPLEFT", SIDE + col * (TILE_W + GAP), -(topY() + row * (TILE_H + GAP)))
    UI.Card(c)
    c:RegisterForClicks("LeftButtonUp")
    c:SetScript("OnClick", function()
        local first = module.buttons and module.buttons[1]
        if c.on and first then
            PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
            runButton(first)
        end
    end)
    local hover = c:CreateTexture(nil, "BACKGROUND", nil, 7)
    hover:SetPoint("TOPLEFT", 1, -1); hover:SetPoint("BOTTOMRIGHT", -1, 1)
    hover:SetColorTexture(UI.GOLD[1], UI.GOLD[2], UI.GOLD[3], 0.06)
    hover:Hide()

    -- the icon at full size; it glows with the tile while the mouse is over it
    c.iconButton = CreateFrame("Frame", nil, c)
    c.iconButton:SetSize(ICON, ICON)
    c.iconButton:SetPoint("TOP", 0, -12)
    c.icon = c.iconButton:CreateTexture(nil, "ARTWORK")
    c.icon:SetAllPoints()
    c.icon:SetTexture(module.icon)
    local glow = c.iconButton:CreateTexture(nil, "OVERLAY")
    glow:SetAllPoints()
    glow:SetTexture(module.icon)
    glow:SetBlendMode("ADD")
    glow:SetAlpha(0.25)
    glow:Hide()
    UI.Tooltip(c, module.name, function()
        return (module.short or module.desc or "") .. "\n\n" .. L.HUB_TYPE:format(module.slash or "")
    end)
    c:HookScript("OnEnter", function() if c.on then hover:Show(); glow:Show() end end)
    c:HookScript("OnLeave", function() hover:Hide(); glow:Hide() end)

    c.name = UI.Text(c, "GameFontNormalLarge", module.name)
    c.name:SetPoint("TOP", 0, -(12 + ICON + 8))
    c.name:SetWidth(TILE_W - 12)
    c.name:SetWordWrap(false)
    -- a long name (Encore-Professions) on a narrower tile steps down a font size rather than being cut
    if (c.name:GetStringWidth() or 0) > TILE_W - 12 then c.name:SetFontObject(GameFontNormal) end

    -- status: a dot and a short line, centred under the name
    c.statusLine = CreateFrame("Frame", nil, c)
    c.statusLine:SetSize(TILE_W - 12, 14)
    c.statusLine:SetPoint("TOP", 0, -(12 + ICON + 32))
    c.dot = UI.Dot(c.statusLine)
    c.status = UI.Text(c.statusLine, "GameFontHighlightSmall")
    c.status:SetWordWrap(false)

    -- the module's own buttons, full width at the bottom (first button lowest), and Turn on / Reload instead while
    -- it is off
    c.buttons = {}
    local list = module.buttons or {}
    for k, b in ipairs(list) do
        local label = type(b[1]) == "function" and "" or b[1]
        local button = bigButton(c, label, function() runButton(b) end, k == 1 and type(b[1]) ~= "function" and "on" or nil)
        button:SetPoint("BOTTOM", 0, 10 + (k - 1) * (BIG + 6))
        if b[3] then UI.Tooltip(button, label ~= "" and label or module.name, b[3]) end
        button.label = b[1]
        c.buttons[k] = button
    end
    c.turnOn = bigButton(c, L.HUB_TURN_ON, function()
        if pending[module.folder] then ReloadUI() return end
        turnOn(module)
        Encore:RefreshHub()
    end, "on")
    c.turnOn:SetPoint("BOTTOM", 0, 10)

    if module.options then
        c.cog = CreateFrame("Button", nil, c)
        c.cog:SetSize(18, 18)
        c.cog:SetPoint("TOPRIGHT", -8, -8)
        c.cog:SetNormalTexture(COG)
        c.cog:SetHighlightTexture(COG, "ADD")
        c.cog:SetAlpha(0.75)
        c.cog:SetScript("OnClick", function()
            local category = module.options()
            if not category then return end
            frame:Hide()
            Encore:OpenOptions(category)
        end)
        UI.Tooltip(c.cog, L.HUB_MODULE_OPTIONS:format(module.name))
    end
    c.module = module
    return c
end

-- Encore Essentials itself: a bar under the tiles with the look and big Options, What's new and Setup buttons
local function createBaseCard()
    local UI = Encore.UI
    local c = CreateFrame("Frame", nil, frame)
    c:SetSize(WIDTH - 2 * SIDE, BASE_H)
    c:SetPoint("TOPLEFT", SIDE, -(topY() + TILES_H + GAP))
    UI.Card(c, true)
    local icon = c:CreateTexture(nil, "ARTWORK")
    icon:SetSize(52, 52)
    icon:SetPoint("LEFT", 8, 0)
    icon:SetTexture(MEDIA .. "encore-icon")
    local name = UI.Text(c, "GameFontNormalLarge", "Encore Essentials")
    name:SetPoint("TOPLEFT", 70, -14)
    local sub = UI.Text(c, "GameFontHighlightSmall", L.HUB_BASE_DESC, UI.DIM)
    sub:SetPoint("TOPLEFT", 70, -38)

    local bw = 112
    local list = {
        { L.HUB_OPTIONS, function() frame:Hide(); Encore:OpenOptions() end },
        { L.HUB_WHATSNEW, function() frame:Hide(); Encore:ShowWhatsNew() end },
        { L.HUB_SETUP, function() frame:Hide(); Encore:ShowSetup() end },
    }
    local x = -12
    for k = #list, 1, -1 do
        local button = UI.Button(c, list[k][1], list[k][2], bw)
        button:SetHeight(BIG)
        button:SetNormalFontObject(GameFontNormal)
        button:SetHighlightFontObject(GameFontHighlight)
        button:SetPoint("RIGHT", x, 0)
        x = x - bw - 8
    end
    local look = UI.Choice(c, L.HUB_LOOK, LOOKS, function(v) Encore:SetLook(v) end, 140)
    look:SetWidth(190)
    look:SetPoint("RIGHT", x - 8, 0)
    UI.Color(look.label, UI.DIM)
    c.look = look
    return c
end

local function refreshCard(c)
    local UI = Encore.UI
    local module = c.module
    local installed = isInstalled(module)
    local waiting = installed and pending[module.folder]
    local on = installed and isOn(module) and not waiting
        and not (module.needs and not Encore:IsModuleEnabled(module.needs)) -- a module can't load while one it needs is off
    local off = installed and not on

    c.icon:SetDesaturated(not on)
    local shade = on and 1 or 0.55
    c.icon:SetVertexColor(shade, shade, shade)
    UI.Color(c.name, on and UI.GOLD or UI.DIM)
    c.on = on
    if c.cog then c.cog:SetShown(on) end

    local text, tone
    if not installed then
        text = L.HUB_NOT_INSTALLED
    elseif waiting then
        text, tone = L.HUB_AFTER_RELOAD, "good"
    elseif off then
        text = L.HUB_TURNED_OFF
    elseif module.status then
        local ok, t, c2 = pcall(module.status)
        if ok then text, tone = t, c2 end
    end
    c.dot:SetTone(tone)
    c.dot:SetShown(text ~= nil)
    UI.Color(c.status, tone == "good" and UI.GREEN or tone == "bad" and UI.ToneColor("bad") or UI.DIM)
    c.status:SetText(text or "")
    -- centre the dot and the line together
    local w = math.min(TILE_W - 26, c.status:GetStringWidth() or 0)
    c.status:SetWidth(w + 2)
    c.status:ClearAllPoints()
    c.status:SetPoint("CENTER", c.statusLine, "CENTER", (text and 6 or 0), 0)
    c.dot:ClearAllPoints()
    c.dot:SetPoint("RIGHT", c.status, "LEFT", -5, 0)

    for _, button in ipairs(c.buttons) do
        button:SetShown(on)
        if type(button.label) == "function" then
            local ok, label, state = pcall(button.label)
            if ok then
                button:SetText(label)
                button:SetOn(state)
            end
        end
    end
    c.turnOn:SetShown(off)
    c.turnOn:SetText(waiting and L.HUB_RELOAD or L.HUB_TURN_ON)
    return off
end

function Encore:RefreshHub()
    if not frame then return end
    local anyOff = false
    for _, c in ipairs(frame.cards) do
        if refreshCard(c) then anyOff = true end
    end
    frame.base.look:SetValue(self.db.settings.look == "modern" and "modern" or "encore")
    if self.newerVersion then
        frame.hint:SetText(L.HUB_NEWER:format(self.newerVersion))
        frame.hint:SetFontObject(GameFontNormalSmall)
    else
        frame.hint:SetText(anyOff and L.HUB_HINT_OFF or L.HUB_HINT)
        frame.hint:SetFontObject(GameFontDisableSmall)
    end
end

local function createWindow()
    local UI = Encore.UI
    frame = CreateFrame("Frame", "EncoreEssentialsHubFrame", UIParent, "PortraitFrameTemplate")
    frame:Hide()
    tinsert(UISpecialFrames, "EncoreEssentialsHubFrame") -- Escape closes it
    frame:SetSize(WIDTH, height())
    frame:SetPoint("CENTER")
    if frame.SetDontSavePosition then frame:SetDontSavePosition(true) end
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    if frame.CloseButton then
        frame.CloseButton:SetScript("OnClick", function() frame:Hide() end)
    end

    UI.Skin(frame, MEDIA .. "encore-icon") -- the shared Encore frame; large enough for the Encore mark
    frame.title:SetText("|cffeb9339Encore|r Essentials")

    frame.cards = {}
    for i, module in ipairs(Encore.MODULE_LIST) do
        frame.cards[i] = createCard(module, i)
    end
    frame.base = createBaseCard()

    local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("BOTTOMLEFT", SIDE, 12)
    hint:SetWidth(WIDTH - SIDE - 170)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(false)
    frame.hint = hint
    local version = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    version:SetPoint("BOTTOMRIGHT", -26, 12)
    version:SetText("v" .. tostring(Encore.version):gsub("^[vV]", "") .. "  ·  /encore")

    frame:SetScript("OnShow", function(self)
        -- Always open in the middle of the screen
        self:ClearAllPoints()
        self:SetPoint("CENTER")
        Encore:RefreshHub()
        PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_OPEN or 839)
    end)
    frame:SetScript("OnHide", function()
        PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_CLOSE or 840)
    end)
end

function Encore:ToggleHub()
    if not frame then createWindow() end
    frame:SetShown(not frame:IsShown())
end
