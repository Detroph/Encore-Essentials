-- Encore Essentials: the Encore window. Opens in the middle of the screen from the minimap button (left-click) or
-- the addon compartment. A card for each module (three to a row): what it does, what it is doing right now, the
-- slash command and its buttons, with a cog for the module's options page. The last card is Encore Essentials itself:
-- the look, Options, What's new and Setup. A module that is turned off gets a Turn on button (one reload).
-- 780 x 440, so it carries the Encore mark (UI.Mark).
local _, ns = ...
local L = ns.L
local Encore = ns.Encore

local MEDIA = "Interface\\AddOns\\EncoreEssentials\\Media\\"
local COG = "Interface\\Buttons\\UI-OptionsButton"

local function stonks() return Encore.modules.Stonks end
local function qol() return Encore.modules.QoL end

local function loadPvP() return Encore:LoadModule("PvP", "EncoreEssentials_PvP", L.PVP_MISSING) end
local function loadProfessions()
    return Encore:LoadModule("Professions", "EncoreEssentials_Professions", L.PROFESSIONS_MISSING)
end

-- The modules shown in the window, in order. New modules are added here.
-- short: one line on what it does; slash: its command; buttons: { label, onClick, tooltip } (label may be a
-- function for a switch); options: returns its options page; needs: the module it can't load without.
Encore.MODULE_LIST = {
    {
        name = "Encore-DB",
        folder = "EncoreEssentials_DB",
        icon = MEDIA .. "encore-db-icon",
        desc = L.MODULE_DB_DESC,
        short = L.SETUP_DB_SHORT,
        slash = "/encore db",
        buttons = { { L.HUB_OPEN, function() Encore:ToggleDB() end } },
        options = function() return Encore.dbOptionsCategory end,
        status = function()
            local q, line
            if Encore.Questie then q, line = Encore.Questie:Status() end
            if q == "old" or line then return L.STATUS_QUESTIE_PROBLEM, "bad" end
            if Encore.modules.DB then return L.STATUS_DB_READY, "good" end
            return L.STATUS_DB_IDLE, "dim"
        end,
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
        name = "Encore-QoL",
        folder = "EncoreEssentials_QoL",
        icon = MEDIA .. "encore-qol-icon",
        desc = L.MODULE_QOL_DESC,
        short = L.SETUP_QOL_SHORT,
        slash = "/eqol",
        missing = L.QOL_MISSING,
        buttons = { { L.HUB_OPEN, function() Encore:ToggleQoL() end } },
        options = function() return qol() and qol().optionsCategory end,
        status = function()
            local q = Encore.modules.QoL
            if not (q and q.order) then return nil end
            local on, bad = 0, 0
            for _, f in ipairs(q.order) do
                if f.active then on = on + 1 end
                if f.status == "error" then bad = bad + 1 end
            end
            if bad > 0 then return L.STATUS_QOL_ERR:format(on, bad), "bad" end
            return L.STATUS_QOL:format(on), on > 0 and "good" or "dim"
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
            local q = _G.EncoreQoL -- the feature engine (in the core), loaded with or without Encore-QoL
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
        },
        status = function()
            local p = Encore.modules.Professions
            if not (p and p.IsOn) then return nil end
            if p:IsOn() then return L.STATUS_PROFESSIONS_ON, "good" end
            return L.STATUS_PROFESSIONS_OFF, "dim"
        end,
    },
}

local WIDTH, HEIGHT = 780, 440
local COLUMNS, GAP, SIDE, FOOT = 3, 10, 16, 44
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

local function cardGeometry()
    local top = -Encore.UI.PaneTop(-66, -40) -- the Encore frame has the portrait in the corner
    local cw = math.floor((WIDTH - 2 * SIDE - (COLUMNS - 1) * GAP) / COLUMNS)
    local ch = math.floor((HEIGHT - top - FOOT - GAP) / 2)
    return top, cw, ch
end

local function placeCard(card, index)
    local top, cw, ch = cardGeometry()
    local col = (index - 1) % COLUMNS
    local line = math.floor((index - 1) / COLUMNS)
    card:SetSize(cw, ch)
    card:SetPoint("TOPLEFT", SIDE + col * (cw + GAP), -(top + line * (ch + GAP)))
end

local function createCard(module, index)
    local UI = Encore.UI
    local _, cw = cardGeometry()
    local c = CreateFrame("Frame", nil, frame)
    placeCard(c, index)
    UI.Card(c)

    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetSize(48, 48)
    c.icon:SetPoint("TOPLEFT", 12, -12)
    c.icon:SetTexture(module.icon)

    c.name = UI.Text(c, "GameFontNormalLarge", module.name)
    c.name:SetPoint("TOPLEFT", 70, -14)
    c.name:SetWidth(cw - 70 - 32)
    c.name:SetWordWrap(false)

    c.dot = UI.Dot(c)
    c.dot:SetPoint("TOPLEFT", 71, -42)
    c.status = UI.Text(c, "GameFontHighlightSmall")
    c.status:SetPoint("TOPLEFT", 84, -38)
    c.status:SetWidth(cw - 96)
    c.status:SetWordWrap(false)

    c.short = UI.Text(c, "GameFontHighlightSmall", module.short or module.desc)
    c.short:SetPoint("TOPLEFT", 12, -70)
    c.short:SetWidth(cw - 24)
    c.short:SetSpacing(2)

    c.slash = UI.Text(c, "GameFontHighlightSmall", L.HUB_TYPE:format(module.slash or ""), UI.DIM)
    c.slash:SetPoint("TOPLEFT", 12, -104)

    -- the module's own buttons, and the Turn on / Reload button shown instead while it is off
    c.buttons = {}
    for k, b in ipairs(module.buttons or {}) do
        local label = type(b[1]) == "function" and "" or b[1]
        local button = UI.Button(c, label, function()
            b[2]()
            if frame:IsShown() then Encore:RefreshHub() end
        end, 80, k == 1 and type(b[1]) ~= "function" and "on" or nil)
        button:SetHeight(24)
        button:SetPoint("BOTTOMLEFT", 12 + (k - 1) * 86, 10)
        if b[3] then UI.Tooltip(button, label ~= "" and label or module.name, b[3]) end
        button.label = b[1]
        c.buttons[k] = button
    end
    c.turnOn = UI.Button(c, L.HUB_TURN_ON, function()
        if pending[module.folder] then ReloadUI() return end
        turnOn(module)
        Encore:RefreshHub()
    end, 90, "on")
    c.turnOn:SetHeight(24)
    c.turnOn:SetPoint("BOTTOMLEFT", 12, 10)

    if module.options then
        c.cog = CreateFrame("Button", nil, c)
        c.cog:SetSize(16, 16)
        c.cog:SetPoint("TOPRIGHT", -10, -10)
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

-- The last card: Encore Essentials itself
local function createBaseCard(index)
    local UI = Encore.UI
    local _, cw = cardGeometry()
    local c = CreateFrame("Frame", nil, frame)
    placeCard(c, index)
    UI.Card(c, true)
    local icon = c:CreateTexture(nil, "ARTWORK")
    icon:SetSize(48, 48)
    icon:SetPoint("TOPLEFT", 12, -12)
    icon:SetTexture(MEDIA .. "encore-icon")
    local name = UI.Text(c, "GameFontNormalLarge", "Encore Essentials")
    name:SetPoint("TOPLEFT", 70, -14)
    local sub = UI.Text(c, "GameFontHighlightSmall", L.HUB_BASE_DESC, UI.DIM)
    sub:SetPoint("TOPLEFT", 70, -38)

    local look = UI.Choice(c, L.HUB_LOOK, LOOKS, function(v) Encore:SetLook(v) end, cw - 62)
    look:SetPoint("TOPLEFT", 12, -71)
    look:SetWidth(cw - 24)
    UI.Color(look.label, UI.DIM)
    c.look = look

    local bw = math.floor((cw - 24 - 12) / 3)
    local list = {
        { L.HUB_OPTIONS, function() frame:Hide(); Encore:OpenOptions() end },
        { L.HUB_WHATSNEW, function() frame:Hide(); Encore:ShowWhatsNew() end },
        { L.HUB_SETUP, function() frame:Hide(); Encore:ShowSetup() end },
    }
    for k, b in ipairs(list) do
        local button = UI.Button(c, b[1], b[2], bw)
        button:SetHeight(24)
        button:SetPoint("BOTTOMLEFT", 12 + (k - 1) * (bw + 6), 10)
    end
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
    UI.Color(c.short, on and UI.INK or UI.DIM)
    c.slash:SetShown(on)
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
    frame:SetSize(WIDTH, HEIGHT)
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
    frame.base = createBaseCard(#Encore.MODULE_LIST + 1)

    local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("BOTTOMLEFT", SIDE, 14)
    hint:SetWidth(WIDTH - SIDE - 170)
    hint:SetJustifyH("LEFT")
    hint:SetWordWrap(false)
    frame.hint = hint
    local version = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    version:SetPoint("BOTTOMRIGHT", -26, 14)
    version:SetText("v" .. tostring(Encore.version) .. "  ·  /encore")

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
