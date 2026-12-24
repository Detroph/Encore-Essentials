-- Encore Essentials: the Encore window. Opens in the middle of the screen from the minimap button (left-click) or
-- the addon compartment. A row for each module, read top to bottom (Det 2026-12-18, "Launcher list"): its icon, its
-- name, what it is doing right now, one line on what it does, and its buttons on the right, always in the same place,
-- with a cog for its options page. A click anywhere on a row opens the module. Under the modules is Encore Essentials
-- itself: Modules..., Options, What's new and Setup. Modules... turns the rows into on/off switches; a module turned
-- on or off waits in a bar under the window until Reload now. The look is chosen in Options and Setup.
local _, ns = ...
local L = ns.L
local Encore = ns.Encore

local MEDIA = "Interface\\AddOns\\EncoreEssentials\\Media\\"

local function stonks() return Encore.modules.Stonks end
local function farm() return Encore.modules.Farm end
local function reskin() return Encore.modules.Reskin end

local function loadPvP() return Encore:LoadModule("PvP", "EncoreEssentials_PvP", L.PVP_MISSING) end
local function loadProfessions()
    return Encore:LoadModule("Professions", "EncoreEssentials_Professions", L.PROFESSIONS_MISSING)
end

-- The modules shown in the window, in order. New modules are added here.
-- short: one line on what it does (shown on its row); desc: the longer text for the row's tooltip; slash: its command;
-- buttons: { label, onClick, tooltip }, the first is the main one and runs on a click anywhere on the row;
-- switch: { label, tip, get, set } an on/off setting shown in place of a main button (the row then has no click);
-- options: returns its options page (the cog); color: its accent colour; text: the Setup window's tooltip
-- (slashText: what Setup says about its command); auctionator / uses: what Setup says it works with; needs: the addon
-- the game won't load it without (needsText: its status line while that one is missing or off).
Encore.MODULE_LIST = {
    {
        name = "Encore-Stonks",
        color = { 0.36, 0.75, 0.59 }, -- its colour in the minimap fan
        folder = "EncoreEssentials_Stonks",
        icon = MEDIA .. "encore-stonks-icon",
        desc = L.MODULE_STONKS_DESC,
        short = L.SETUP_STONKS_SHORT,
        text = L.SETUP_STONKS_TEXT,
        auctionator = true,
        slash = "/encore stonks",
        missing = L.STONKS_MISSING,
        buttons = {
            { L.HUB_OPEN, function() Encore:ToggleStonks() end },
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
        color = { 0.90, 0.71, 0.27 }, -- its colour in the minimap fan
        folder = "EncoreEssentials_Farm",
        icon = MEDIA .. "encore-farm-icon",
        desc = L.MODULE_FARM_DESC,
        short = L.SETUP_FARM_SHORT,
        text = L.SETUP_FARM_TEXT,
        slashText = L.SETUP_SLASH_FARM,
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
        color = { 0.84, 0.29, 0.24 }, -- its colour in the minimap fan
        folder = "EncoreEssentials_PvP",
        icon = MEDIA .. "encore-pvp-icon",
        desc = L.MODULE_PVP_DESC,
        short = L.SETUP_PVP_SHORT,
        text = L.SETUP_PVP_TEXT,
        slashText = L.SETUP_SLASH_PVP,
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
        options = function() return Encore.modules.PvP and Encore.modules.PvP.optionsCategory end,
        status = function()
            local p = Encore.modules.PvP
            local q = _G.EncoreQoL -- the shared feature engine (in the core)
            if not (p and q and q.features and q.ready) then return nil end
            local on = 0
            for _, f in ipairs(q.order) do if f.tab == "pvp" and f:Saved().on then on = on + 1 end end
            if on == 0 then return L.STATUS_PVP_NONE, "dim" end
            local h = q.features.bgHistory
            local list = type(EncorePvPDB) == "table" and EncorePvPDB.history
            if h and h.active and type(list) == "table" then return L.STATUS_PVP:format(#list), "good" end
            return nil
        end,
    },
    {
        name = "Encore-Professions",
        color = { 0.27, 0.73, 0.76 }, -- its colour in the minimap fan
        folder = "EncoreEssentials_Professions",
        icon = MEDIA .. "encore-professions-icon",
        desc = L.MODULE_PROFESSIONS_DESC,
        short = L.SETUP_PROF_SHORT,
        text = L.SETUP_PROF_TEXT,
        slashText = L.SETUP_SLASH_PROF,
        uses = "GatherLite",
        slash = "/eprof",
        missing = L.PROFESSIONS_MISSING,
        -- the guide beside the profession window is a switch, so a click on the row never turns it on or off
        switch = {
            label = L.HUB_GUIDE,
            tip = L.HUB_GUIDE_TIP,
            get = function()
                local p = Encore.modules.Professions
                return p and p.IsOn and p:IsOn() and true or false
            end,
            set = function()
                local p = loadProfessions()
                if not p then return end
                p:SetOn(not p:IsOn())
                if p:IsOn() then Encore:Print(L.PROFESSIONS_HOW) end
            end,
        },
        buttons = {
            { L.HUB_FISHING, function()
                local p = loadProfessions()
                if p and p.OpenFishing then p.OpenFishing() end
            end, L.HUB_FISHING_TIP },
        },
        options = function() return Encore.modules.Professions and Encore.modules.Professions.optionsCategory end,
        status = function()
            local p = Encore.modules.Professions
            if not (p and p.IsOn) then return nil end
            if p:IsOn() then return L.STATUS_PROFESSIONS_ON, "good" end
            return L.STATUS_PROFESSIONS_OFF, "dim"
        end,
    },
    {
        name = "Encore-AtlasLoot",
        color = { 0.38, 0.58, 0.88 }, -- its colour in the minimap fan
        folder = "EncoreEssentials_AtlasLoot",
        icon = "Interface\\AddOns\\EncoreEssentials_AtlasLoot\\Media\\encore-atlasloot-icon",
        desc = L.MODULE_ATLASLOOT_DESC,
        short = L.SETUP_ATLASLOOT_SHORT,
        text = L.SETUP_ATLASLOOT_TEXT,
        slashText = L.SETUP_SLASH_ATLASLOOT,
        uses = "AtlasLootContinued",
        needs = "AtlasLootContinued",
        needsText = L.HUB_NEEDS_ATLASLOOT,
        slash = "/eal",
        missing = L.ATLASLOOT_MISSING,
        buttons = { { L.HUB_OPEN, function()
            local a = Encore.modules.AtlasLoot
            if a then a.Toggle() else Encore:Print(L.ATLASLOOT_MISSING) end
        end } },
    },
    {
        name = "Encore-Reskin",
        color = { 0.65, 0.49, 0.86 }, -- its colour in the minimap fan
        folder = "EncoreEssentials_Reskin",
        icon = MEDIA .. "encore-reskin-icon",
        desc = L.MODULE_RESKIN_DESC,
        short = L.SETUP_RESKIN_SHORT,
        text = L.SETUP_RESKIN_TEXT,
        slashText = L.SETUP_SLASH_RESKIN,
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


-- Sizes. Every row has the same height and its buttons in the same place: from the right, the cog (or its space),
-- the main button (or the switch), the second button.
local WIDTH, SIDE, ROW_H, GAP = 640, 14, 66, 6
local ICON, TEXT_X = 56, 76
local BTN_W, BTN_H, COG_W = 84, 26, 28
local RIGHT_W = 12 + COG_W + BTN_W + 8 + BTN_W + 12 -- the button block on the right of a row
local BASE_H, BAR_H = 46, 28
local function topY() return -Encore.UI.PaneTop(-66) end -- the Encore frame has the portrait, Soft the medallion
local function rowsH() return #Encore.MODULE_LIST * (ROW_H + GAP) - GAP end

local frame
local wanted = {} -- folder -> on/off as picked in this window; it applies after a reload

-- A module whose needed addon is missing or off counts as not installed: no reload would load it.
local function needMissing(module)
    return module.needs and not Encore:IsModuleEnabled(module.needs)
end

local function isInstalled(module)
    return C_AddOns.DoesAddOnExist(module.folder) and not needMissing(module)
end

-- Running now: modules load with the game, so a loaded module is on until the next reload.
local function isRunning(module)
    return C_AddOns.IsAddOnLoaded(module.folder) and true or false
end

-- On after the next reload: what was picked here, else what the game has saved for this character.
local function isWanted(module)
    if wanted[module.folder] ~= nil then return wanted[module.folder] end
    return Encore:IsModuleEnabled(module.folder)
end

local function changeCount()
    local n = 0
    for _, module in ipairs(Encore.MODULE_LIST) do
        if isInstalled(module) and isWanted(module) ~= isRunning(module) then n = n + 1 end
    end
    return n
end

-- Turns a module on or off for all characters. Nothing reloads here: the change waits in the bar under the window
-- until Reload now.
local function setWanted(module, on)
    pcall(on and C_AddOns.EnableAddOn or C_AddOns.DisableAddOn, module.folder)
    wanted[module.folder] = on
    if C_AddOns.SaveAddOns then pcall(C_AddOns.SaveAddOns) end
    Encore:RefreshHub()
    if Encore.RefreshFan then Encore:RefreshFan() end
end

-- What a module is doing: text and tone ("good", "bad" or nil) for its status line.
local function statusOf(module)
    if not isInstalled(module) then return needMissing(module) and module.needsText or L.HUB_NOT_INSTALLED end
    local running, want = isRunning(module), isWanted(module)
    if want and not running then return L.HUB_AFTER_RELOAD, "good" end
    if running and not want then return L.HUB_OFF_AFTER_RELOAD, "bad" end
    if not running then return L.HUB_TURNED_OFF end
    if module.status then
        local ok, t, tone = pcall(module.status)
        if ok then return t, tone end
    end
end

-- shared with the minimap fan (Fan.lua)
Encore.Hub = { isInstalled = isInstalled, isRunning = isRunning, isWanted = isWanted, setWanted = setWanted,
    changeCount = changeCount, statusOf = statusOf }

local function rowButton(parent, text, onClick, style)
    local b = Encore.UI.Button(parent, text, onClick, BTN_W, style)
    b:SetHeight(BTN_H)
    b:SetNormalFontObject(GameFontNormal)
    b:SetHighlightFontObject(GameFontHighlight)
    return b
end

-- A module button: one that opens a window (Open, History, Fishing) closes this window (Det 2026-12-02).
local function runButton(b)
    b[2]()
    if frame:IsShown() then frame:Hide() end
end

local function createRow(module, index)
    local UI = Encore.UI
    local r = CreateFrame("Button", nil, frame)
    r:SetSize(WIDTH - 2 * SIDE, ROW_H)
    r:SetPoint("TOPLEFT", SIDE, -(topY() + (index - 1) * (ROW_H + GAP)))
    UI.Card(r)
    r:RegisterForClicks("LeftButtonUp")
    local main = not module.switch and module.buttons and module.buttons[1]
    r:SetScript("OnClick", function()
        if frame.manage then
            if isInstalled(module) then setWanted(module, not isWanted(module)) end
        elseif r.on and main then
            PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
            runButton(main)
        end
    end)
    local hover = r:CreateTexture(nil, "BACKGROUND", nil, 7)
    hover:SetPoint("TOPLEFT", 1, -1); hover:SetPoint("BOTTOMRIGHT", -1, 1)
    hover:SetColorTexture(UI.GOLD[1], UI.GOLD[2], UI.GOLD[3], 0.06)
    hover:Hide()
    r:HookScript("OnEnter", function()
        if frame.manage or (r.on and main) then hover:Show(); r:SetPicked(true) end
    end)
    r:HookScript("OnLeave", function() hover:Hide(); r:SetPicked(false) end)
    UI.Tooltip(r, module.name, function()
        if frame.manage then return L.HUB_SWITCH_TIP end
        local text = module.desc or module.short or ""
        if r.on and main then return text .. "\n\n" .. L.HUB_ROW_TIP:format(module.slash or "") end
        return text .. "\n\n" .. L.HUB_TYPE:format(module.slash or "")
    end)

    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(ICON, ICON)
    r.icon:SetPoint("LEFT", 8, 0)
    r.icon:SetTexture(module.icon)

    r.name = UI.Text(r, "GameFontNormalLarge", module.name)
    r.name:SetPoint("TOPLEFT", TEXT_X, -10)
    r.name:SetWordWrap(false)
    -- status: a dot and a short line after the name
    r.dot = UI.Dot(r)
    r.dot:SetPoint("LEFT", r.name, "RIGHT", 12, 0)
    r.status = UI.Text(r, "GameFontHighlightSmall")
    r.status:SetPoint("LEFT", r.dot, "RIGHT", 6, 0)
    r.status:SetJustifyH("LEFT")
    r.status:SetWordWrap(false)
    -- what it does, under the name
    r.short = UI.Text(r, "GameFontHighlightSmall", module.short or "")
    r.short:SetPoint("TOPLEFT", TEXT_X, -38)
    r.short:SetWidth(WIDTH - 2 * SIDE - TEXT_X - RIGHT_W)
    r.short:SetJustifyH("LEFT")
    r.short:SetWordWrap(false)

    -- the button block on the right: cog, main button (or switch), second button
    local x = -12
    if module.options then
        r.cog = CreateFrame("Button", nil, r)
        r.cog:SetSize(18, 18)
        r.cog:SetPoint("RIGHT", x, 0)
        r.cog:SetNormalTexture(MEDIA .. "cogwheel")
        r.cog:SetHighlightTexture(MEDIA .. "cogwheel", "ADD")
        r.cog:SetAlpha(0.8)
        r.cog:SetScript("OnClick", function()
            local category = module.options()
            if not category then return end
            frame:Hide()
            Encore:OpenOptions(category)
        end)
        UI.Tooltip(r.cog, L.HUB_MODULE_OPTIONS:format(module.name))
    end
    x = x - COG_W
    r.buttons = {}
    local list = module.buttons or {}
    if module.switch then
        local sw = module.switch
        r.switch = UI.Switch(r, function()
            sw.set()
            Encore:RefreshHub()
        end)
        r.switch:SetPoint("RIGHT", x - (BTN_W - 38) / 2 + 0, 0)
        UI.Tooltip(r.switch, sw.label, sw.tip)
        r.switchLabel = UI.Text(r, "GameFontHighlightSmall", sw.label)
        r.switchLabel:SetPoint("RIGHT", r.switch, "LEFT", -6, 0)
        x = x - BTN_W - 8
    end
    for k, b in ipairs(list) do
        local button = rowButton(r, b[1], function() runButton(b) end, (k == 1 and not module.switch) and "on" or nil)
        button:SetPoint("RIGHT", x, 0)
        if b[3] then UI.Tooltip(button, b[1], b[3]) end
        r.buttons[k] = button
        x = x - BTN_W - 8
    end
    r.turnOn = rowButton(r, L.HUB_TURN_ON, function() setWanted(module, true) end, "on")
    r.turnOn:SetPoint("RIGHT", -12 - COG_W, 0)

    -- Modules...: an on/off switch for the module itself
    r.moduleSwitch = UI.Switch(r, function() setWanted(module, not isWanted(module)) end)
    r.moduleSwitch:SetPoint("RIGHT", -14, 0)
    r.moduleState = UI.Text(r, "GameFontHighlightSmall")
    r.moduleState:SetPoint("RIGHT", r.moduleSwitch, "LEFT", -8, 0)
    r.module = module
    return r
end

local function refreshRow(r)
    local UI = Encore.UI
    local module = r.module
    local installed = isInstalled(module)
    local running = installed and isRunning(module)
    local want = installed and isWanted(module)
    local on = running and want -- working now and staying on
    r.on = on
    local manage = frame.manage

    local lit = running or (manage and want)
    r.icon:SetDesaturated(not lit)
    local shade = lit and 1 or 0.55
    r.icon:SetVertexColor(shade, shade, shade)
    UI.Color(r.name, lit and UI.GOLD or UI.DIM)
    UI.Color(r.short, lit and UI.INK or UI.DIM)

    local text, tone = Encore.Hub.statusOf(module)
    r.dot:SetTone(tone)
    r.dot:SetShown(text ~= nil)
    UI.Color(r.status, tone == "good" and UI.GREEN or tone == "bad" and UI.ToneColor("bad") or UI.DIM)
    r.status:SetText(text or "")
    -- the status stops before the button block (or the switch in Modules...)
    local nameW = math.min(r.name:GetStringWidth() or 0, 200)
    r.name:SetWidth(nameW + 2)
    local room = (WIDTH - 2 * SIDE) - (manage and 110 or RIGHT_W) - (TEXT_X + nameW + 12 + 7 + 6)
    r.status:SetWidth(math.max(40, math.min(room, (r.status:GetStringWidth() or 0) + 2)))

    local normal = not manage
    if r.cog then r.cog:SetShown(normal and on) end
    for _, button in ipairs(r.buttons) do button:SetShown(normal and on) end
    if r.switch then
        r.switch:SetShown(normal and on)
        r.switchLabel:SetShown(normal and on)
        local ok, state = pcall(module.switch.get)
        r.switch:SetOn(ok and state)
    end
    -- off (or waiting for a reload to come on): Turn on, or nothing more to do until the reload
    r.turnOn:SetShown(normal and installed and not want)
    r.moduleSwitch:SetShown(manage and installed)
    r.moduleSwitch:SetOn(want)
    r.moduleState:SetShown(manage and installed)
    r.moduleState:SetText(want and L.HUB_ON or L.HUB_OFF)
    UI.Color(r.moduleState, want and UI.GREEN or UI.DIM)
end

-- Encore Essentials itself: a strip under the modules
local function createBase()
    local UI = Encore.UI
    local c = CreateFrame("Frame", nil, frame)
    c:SetSize(WIDTH - 2 * SIDE, BASE_H)
    c:SetPoint("TOPLEFT", SIDE, -(topY() + rowsH() + 10))
    UI.Card(c, true)
    local icon = c:CreateTexture(nil, "ARTWORK")
    icon:SetSize(36, 36)
    icon:SetPoint("LEFT", 10, 0)
    icon:SetTexture(MEDIA .. "encore-icon")
    local name = UI.Text(c, "GameFontNormal", "Encore Essentials")
    name:SetPoint("TOPLEFT", 54, -9)
    c.version = UI.Text(c, "GameFontHighlightSmall", "", UI.DIM)
    c.version:SetPoint("TOPLEFT", 54, -27)

    c.buttons = {}
    local list = {
        { L.HUB_SETUP, function() frame:Hide(); Encore:ShowSetup() end },
        { L.HUB_WHATSNEW, function() frame:Hide(); Encore:ShowWhatsNew() end },
        { L.HUB_OPTIONS, function() frame:Hide(); Encore:OpenOptions() end },
        { L.HUB_MODULES, function() frame.manage = true; Encore:RefreshHub() end, L.HUB_MODULES_TIP },
    }
    local x = -10
    for k, b in ipairs(list) do
        local button = UI.Button(c, b[1], b[2], 86)
        button:SetHeight(BTN_H)
        button:SetNormalFontObject(GameFontNormal)
        button:SetHighlightFontObject(GameFontHighlight)
        button:SetPoint("RIGHT", x, 0)
        if b[3] then UI.Tooltip(button, b[1], b[3]) end
        c.buttons[k] = button
        x = x - 86 - 6
    end
    c.done = UI.Button(c, L.HUB_DONE, function() frame.manage = false; Encore:RefreshHub() end, 96, "on")
    c.done:SetHeight(BTN_H)
    c.done:SetNormalFontObject(GameFontNormal)
    c.done:SetHighlightFontObject(GameFontHighlight)
    c.done:SetPoint("RIGHT", -10, 0)
    return c
end

-- A bar under Encore Essentials: changes waiting for a reload, or a newer Encore seen in the guild
local function createBar()
    local UI = Encore.UI
    local c = CreateFrame("Frame", nil, frame)
    c:SetSize(WIDTH - 2 * SIDE, BAR_H)
    c:SetPoint("TOPLEFT", SIDE, -(topY() + rowsH() + 10 + BASE_H + 8))
    UI.Card(c)
    c.text = UI.Text(c, "GameFontHighlightSmall")
    c.text:SetPoint("LEFT", 12, 0)
    c.text:SetPoint("RIGHT", -110, 0)
    c.text:SetJustifyH("LEFT")
    c.text:SetWordWrap(false)
    c.reload = UI.Button(c, L.HUB_RELOAD_NOW, function() ReloadUI() end, 96, "on")
    c.reload:SetHeight(22)
    c.reload:SetPoint("RIGHT", -4, 0)
    return c
end

function Encore:RefreshHub()
    if not frame then return end
    for _, r in ipairs(frame.rows) do refreshRow(r) end
    local manage = frame.manage
    for _, b in ipairs(frame.base.buttons) do b:SetShown(not manage) end
    frame.base.done:SetShown(manage and true or false)
    frame.base.version:SetText("v" .. tostring(self.version):gsub("^[vV]", "") .. "  ·  /encore")

    local n, bar = changeCount(), frame.bar
    if n > 0 then
        bar.text:SetText(n == 1 and L.HUB_PENDING_ONE or L.HUB_PENDING_MANY:format(n))
        Encore.UI.Color(bar.text, Encore.UI.GREEN)
        bar.reload:Show()
        bar:Show()
    elseif self.newerVersion then
        bar.text:SetText(L.HUB_NEWER:format(self.newerVersion))
        Encore.UI.Color(bar.text, Encore.UI.GOLD)
        bar.reload:Hide()
        bar:Show()
    else
        bar:Hide()
    end
    local h = topY() + rowsH() + 10 + BASE_H + (bar:IsShown() and (8 + BAR_H) or 0) + 14
    frame:SetHeight(h)
end

local function createWindow()
    local UI = Encore.UI
    frame = CreateFrame("Frame", "EncoreEssentialsHubFrame", UIParent, "PortraitFrameTemplate")
    frame:Hide()
    tinsert(UISpecialFrames, "EncoreEssentialsHubFrame") -- Escape closes it
    frame:SetSize(WIDTH, topY() + rowsH() + 10 + BASE_H + 14)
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

    UI.Skin(frame, MEDIA .. "encore-icon")
    frame.title:SetText("|cffeb9339Encore|r Essentials")

    frame.rows = {}
    for i, module in ipairs(Encore.MODULE_LIST) do
        frame.rows[i] = createRow(module, i)
    end
    frame.base = createBase()
    frame.bar = createBar()

    frame:SetScript("OnShow", function(self)
        -- Always open in the middle of the screen, on the modules (not in Modules...)
        self.manage = false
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
