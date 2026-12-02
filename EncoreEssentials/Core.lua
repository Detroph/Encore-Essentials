-- Encore Essentials: core module.
-- Owns saved data, the /encore slash command and loading of optional modules such as Encore-DB.
local addonName, ns = ...
local L = ns.L

local Encore = {}
ns.Encore = Encore
_G.EncoreEssentials = Encore -- public handle for Encore modules (EncoreEssentials_DB and later ones)

local tocVersion = C_AddOns.GetAddOnMetadata(addonName, "Version")
-- The packager replaces @project-version@ with the release tag; a copy straight from git shows "dev".
Encore.version = (tocVersion and not tocVersion:find("@", 1, true)) and tocVersion or "dev"
Encore.tocInterface = 16001
Encore.SCHEMA = 1

local CHAT_PREFIX = "|cffeb9339Encore|r: "

-- Key binding names (Bindings.xml)
_G.BINDING_HEADER_ENCORE = L.BIND_HEADER
_G.BINDING_NAME_ENCORE_TOGGLE_HUB = L.BIND_HUB
_G.BINDING_NAME_ENCORE_TOGGLE_DB = L.BIND_DB
_G.BINDING_NAME_ENCORE_TOGGLE_STONKS = L.BIND_STONKS
_G.BINDING_NAME_ENCORE_TOGGLE_QOL = L.BIND_QOL
_G.BINDING_NAME_ENCORE_TOGGLE_PVP = L.BIND_PVP
_G.BINDING_NAME_ENCORE_PVP_HISTORY = L.BIND_PVP_HISTORY
_G.BINDING_NAME_ENCORE_WISHLIST = L.BIND_WISHLIST
---------------------------------------------------------------------------
-- Messages between Encore modules: one module fires, any module listens. Used instead of hooking another
-- module's functions, so who listens to what is written down and a listener can be removed again.
--   STONKS_PRICE (key, price, qty)  Stonks saw a valid auction price (key is Auctionator's item key)
--   STONKS_DATA ()                  Stonks' price data changed (new prices, sync import, keep days)
--   STONKS_PANEL (view)             the Stonks graph panel was opened or switched: "item", "list", "market", "panel"
---------------------------------------------------------------------------
local listeners = {}
function Encore:On(event, fn)
    local list = listeners[event]
    if not list then list = {}; listeners[event] = list end
    list[#list + 1] = fn
    return fn
end
function Encore:Off(event, fn)
    local list = listeners[event]
    if not list then return end
    for i = #list, 1, -1 do if list[i] == fn then table.remove(list, i) end end
end
function Encore:Fire(event, ...)
    local list = listeners[event]
    if not list then return end
    for i = 1, #list do
        local ok, err = pcall(list[i], ...)
        if not ok then geterrorhandler()(err) end
    end
end

function Encore:Print(fmt, ...)
    DEFAULT_CHAT_FRAME:AddMessage(CHAT_PREFIX .. (select("#", ...) > 0 and fmt:format(...) or fmt))
end

---------------------------------------------------------------------------
-- Saved data
-- Only plain values are stored (strings, numbers, booleans, tables of those).
-- WoW writes this table to disk on logout or /reload, not on a crash.
---------------------------------------------------------------------------
local DEFAULTS = {
    schema = Encore.SCHEMA,
    settings = {
        showLoginMessage = false,
        look = "encore", -- the look of every Encore window: "encore" or "modern" (shown as Soft; Kit.lua); applies on reload
        minimap = {
            hide = false,
            detached = false, -- false: on the minimap below the day/night indicator; true: free on screen
            locked = false,   -- detached only: can't be dragged
            square = false,   -- detached only: larger rounded-square button
            size = 40,        -- square button size in UI units (24 to 72)
            -- point = { "CENTER", "BOTTOMLEFT", x, y }, saved when a detached button is dropped
        },
    },
    stats = {
        logins = 0,
    },
}

local function fillDefaults(target, defaults)
    for key, value in pairs(defaults) do
        if type(value) == "table" then
            if type(target[key]) ~= "table" then target[key] = {} end
            fillDefaults(target[key], value)
        elseif target[key] == nil then
            target[key] = value
        end
    end
end

local function migrate(db)
    db.schema = db.schema or 1
    -- The Blizzlike look was dropped (Dec 2026 code audit): its players get the Encore look.
    local s = type(db.settings) == "table" and db.settings
    if s then
        if s.look == "blizz" then s.look = "encore" end
        if s.widgetLook == "blizz" then s.widgetLook = "encore" end
    end
    -- Future schema upgrades go here, one step per version:
    -- if db.schema < 2 then ... db.schema = 2 end
end

function Encore:InitDB()
    if type(EncoreEssentialsDB) ~= "table" then EncoreEssentialsDB = {} end
    migrate(EncoreEssentialsDB)
    fillDefaults(EncoreEssentialsDB, DEFAULTS)
    self.db = EncoreEssentialsDB
    -- The chosen look, before any Encore window is built (modules load after this)
    if self.UI and self.UI.SetLook then self.UI.SetLook(self.db.settings.look) end
end

-- Saves a new look and offers a reload: windows that are already built keep the old look until then.
StaticPopupDialogs["ENCORE_RELOAD_LOOK"] = {
    text = L.LOOK_RELOAD,
    button1 = RELOADUI or "Reload UI",
    button2 = LATER or CANCEL,
    OnAccept = function() ReloadUI() end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}
function Encore:SetLook(key)
    if key == "soft" then key = "modern" end -- Soft replaced Modern; its saved key stays "modern"
    local valid = false
    for _, k in ipairs(self.UI.LOOKS) do if k == key then valid = true end end
    if not valid then
        self:Print(L.LOOK_USAGE)
        return
    end
    if self.db.settings.look == key then return end
    self.db.settings.look = key
    StaticPopup_Show("ENCORE_RELOAD_LOOK")
end

-- Settings only. What Encore has learned is kept: quest rewards seen at quest givers (questRewards), login count
-- and Encore-DB's boss portrait cache.
function Encore:ResetDB()
    local db = EncoreEssentialsDB
    if type(db) ~= "table" then db = {} end
    local old = type(db.settings) == "table" and db.settings or {}
    local dbWindow = type(old.dbWindow) == "table" and old.dbWindow or nil
    db.settings = {}
    if dbWindow and type(dbWindow.displays) == "table" then
        db.settings.dbWindow = { displays = dbWindow.displays, displaysBuild = dbWindow.displaysBuild }
    end
    EncoreEssentialsDB = db
    self:InitDB()
    if self.RefreshMinimapButton then self:RefreshMinimapButton() end
end

-- Forgets the quest rewards Encore noted at quest givers and in the quest log (Encore-DB falls back to its data).
function Encore:ForgetQuestRewards()
    if type(EncoreEssentialsDB) == "table" then EncoreEssentialsDB.questRewards = {} end
    if self.QuestRewards then self.QuestRewards.version = self.QuestRewards.version + 1 end
end

-- A unit's whole name. On WoW Forever UnitName gives the first name and the surname apart, while chat and addon
-- messages carry them joined ("Berya Ebonlocke"); elsewhere the second value is the realm and is left off.
function Encore.FullName(unit)
    local name, second = UnitName(unit or "player")
    if not name then return nil end
    if second and second ~= "" and RegionalUniqueNamesEnabled and RegionalUniqueNamesEnabled() then
        local consts = Constants and Constants.CharacterNameSeparatorConsts
        return name .. (consts and consts.CHARACTERNAME_SURNAME_SEPARATOR or " ") .. second
    end
    return name
end

---------------------------------------------------------------------------
-- Modules
---------------------------------------------------------------------------
Encore.modules = {}

-- Called by each module file when it loads.
function Encore:RegisterModule(name, module)
    self.modules[name] = module
    return module
end

-- Loads a load-on-demand module folder if needed, then returns its module table.
function Encore:LoadModule(name, folder, missingMessage)
    if self.modules[name] then return self.modules[name] end
    if not C_AddOns.DoesAddOnExist(folder) then
        self:Print(missingMessage or L.DB_MISSING)
        return nil
    end
    local loaded, reason = C_AddOns.LoadAddOn(folder)
    if not loaded then
        self:Print(L.MODULE_FAILED, folder, _G["ADDON_" .. tostring(reason)] or tostring(reason))
        return nil
    end
    return self.modules[name]
end

-- Opens or closes Encore-DB, loading it first if needed.
function Encore:ToggleDB()
    local db = self:LoadModule("DB", "EncoreEssentials_DB")
    if db then db:Toggle() end
end

-- Opens or closes Encore-Stonks (auction price graphs). It loads with the game so it can record every scan.
function Encore:ToggleStonks()
    local stonks = self:LoadModule("Stonks", "EncoreEssentials_Stonks", L.STONKS_MISSING)
    if stonks then stonks:Toggle() end
end

-- Opens or closes the Encore-QoL window. It loads with the game, since its features run from login.
function Encore:ToggleQoL()
    local qol = self.modules.QoL or _G.EncoreQoL
    if not qol then
        self:Print(L.QOL_MISSING)
        return
    end
    qol:Toggle()
end

function Encore:ShowInfo()
    local build, buildNumber, _, interface = GetBuildInfo()
    self:Print(L.INFO_ADDON, self.version, self.db.schema)
    self:Print(L.INFO_GAME, build .. "." .. buildNumber, interface, self.tocInterface)
    if interface ~= self.tocInterface then self:Print(L.INFO_MISMATCH) end
    self:Print(L.INFO_LOGINS, self.db.stats.logins)
end

---------------------------------------------------------------------------
-- Slash command
---------------------------------------------------------------------------
local function showHelp()
    Encore:Print(L.HELP_HEADER)
    DEFAULT_CHAT_FRAME:AddMessage(L.HELP_DB)
    DEFAULT_CHAT_FRAME:AddMessage(L.HELP_STONKS)
    DEFAULT_CHAT_FRAME:AddMessage(L.HELP_QOL)
    DEFAULT_CHAT_FRAME:AddMessage(L.HELP_MINIMAP)
    DEFAULT_CHAT_FRAME:AddMessage(L.HELP_OPTIONS)
    DEFAULT_CHAT_FRAME:AddMessage(L.HELP_LOOK)
    DEFAULT_CHAT_FRAME:AddMessage(L.HELP_INFO)
    DEFAULT_CHAT_FRAME:AddMessage(L.HELP_RESET)
    DEFAULT_CHAT_FRAME:AddMessage(L.HELP_FORGET_QUESTS)
    DEFAULT_CHAT_FRAME:AddMessage(L.HELP_WHATSNEW)
    DEFAULT_CHAT_FRAME:AddMessage(L.HELP_SETUP)
    DEFAULT_CHAT_FRAME:AddMessage(L.HELP_WISHLIST)
    DEFAULT_CHAT_FRAME:AddMessage(L.HELP_SHARE)
    DEFAULT_CHAT_FRAME:AddMessage(L.HELP_MODULES)
end

local COMMANDS = {
    [""] = showHelp,
    help = showHelp,
    info = function() Encore:ShowInfo() end,
    reset = function()
        Encore:ResetDB()
        Encore:Print(L.RESET_DONE)
    end,
    forgetquests = function()
        Encore:ForgetQuestRewards()
        Encore:Print(L.FORGET_QUESTS_DONE)
    end,
    whatsnew = function() Encore:ShowWhatsNew() end,
    setup = function() Encore:ShowSetup() end,
    wishlist = function() Encore:ShowWishlist() end,
    export = function() Encore:ShowExport() end,
    import = function() Encore:ShowImport() end,
    db = function() Encore:ToggleDB() end,
    stonks = function() Encore:ToggleStonks() end,
    qol = function() Encore:ToggleQoL() end,
    options = function() Encore:OpenOptions() end,
    look = function(arg)
        if arg == "" then Encore:Print(L.LOOK_USAGE) else Encore:SetLook(arg) end
    end,
    config = function() Encore:OpenOptions() end,
    minimap = function()
        local show = Encore.db.settings.minimap.hide
        Encore:SetMinimapButtonShown(show)
        Encore:Print(show and L.MINIMAP_SHOWN or L.MINIMAP_HIDDEN)
    end,
}

SLASH_ENCOREESSENTIALS1 = "/encore"
SlashCmdList.ENCOREESSENTIALS = function(input)
    local cmd, rest = strtrim(input or ""):lower():match("^(%S*)%s*(.-)$")
    local handler = COMMANDS[cmd]
    if handler then handler(rest or "") else Encore:Print(L.UNKNOWN, cmd) end
end

---------------------------------------------------------------------------
-- Events (handler is set before any registration)
---------------------------------------------------------------------------
local frame = CreateFrame("Frame")
frame:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" and arg1 == addonName then
        Encore:InitDB()
        self:UnregisterEvent("ADDON_LOADED")
    elseif event == "PLAYER_LOGIN" then
        Encore.db.stats.logins = Encore.db.stats.logins + 1
        Encore:RefreshMinimapButton()
        if Encore.db.settings.showLoginMessage then
            Encore:Print(L.LOADED, "Encore Essentials " .. Encore.version, "/encore")
        end
        C_Timer.After(4, function() Encore:CheckWhatsNew() end)
        local dbw = Encore.db.settings.dbWindow
        if type(dbw) == "table" and dbw.loadAtLogin and C_AddOns.DoesAddOnExist("EncoreEssentials_DB") then
            C_Timer.After(2, function() C_AddOns.LoadAddOn("EncoreEssentials_DB") end)
        end
    end
end)
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
