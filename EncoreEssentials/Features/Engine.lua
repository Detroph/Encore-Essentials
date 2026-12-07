-- Encore feature engine: saved settings, the feature list and the switch logic, shared by Encore-PvP (PvP tab)
-- and Encore-Professions (Professions tab: one-button fishing, Train all). It lives in the core so either module
-- works without the other. _G.EncoreQoL stays its handle: Encore-QoL, the module it was written for, was removed
-- in 0.2.11 and its fishing and trainer features moved into Encore-Professions.
--
-- Every feature is registered with Q:Feature{...} by a file of Encore-PvP or Encore-Professions. A feature
-- does nothing and hooks nothing until it is switched on. Before it runs, its conflict check (Detect.lua) asks
-- whether another addon already does the same thing; if one does, Encore stays out and the switch is locked
-- with that addon named. Encore never changes another addon's settings.
local addonName = ...

local Q = {}
_G.EncoreQoL = Q

local PVP, PROF, OLDQOL = "EncoreEssentials_PvP", "EncoreEssentials_Professions", "EncoreEssentials_QoL"
local tocVersion = C_AddOns.GetAddOnMetadata(addonName, "Version")
Q.version = (tocVersion and not tocVersion:find("@", 1, true)) and tocVersion or "dev"
Q.SCHEMA = 1
Q.MEDIA = "Interface\\AddOns\\EncoreEssentials\\Media\\"
Q.ICON = Q.MEDIA .. "encore-icon"

-- The modules that put features in the window. The window and the chat lines carry the name of the module whose
-- tab is open, or of the only module loaded.
Q.loaded = {}
Q.MODULES = {
    pvp = { folder = PVP, name = "Encore-PvP", icon = Q.MEDIA .. "encore-pvp-icon", slash = "/epvp" },
    professions = { folder = PROF, name = "Encore-Professions", icon = Q.MEDIA .. "encore-professions-icon", slash = "/eprof" },
}
local function moduleFor(tab)
    local m = tab and Q.MODULES[tab]
    if m then return m end
    local w = Q.db and type(Q.db.window) == "table" and Q.MODULES[Q.db.window.tab or ""]
    if w then return w end
    local pvp, prof = Q.loaded[PVP], Q.loaded[PROF]
    if pvp and not prof then return Q.MODULES.pvp end
    if prof and not pvp then return Q.MODULES.professions end
    return nil
end
function Q.Name(tab) local m = moduleFor(tab) return m and m.name or "Encore" end
function Q.Icon(tab) local m = moduleFor(tab) return m and m.icon or Q.ICON end
function Q.Slash(tab) local m = moduleFor(tab) return m and m.slash or "/encore" end
-- Kept for older callers: Encore-QoL is never loaded any more.
function Q.HasQoL() return false end

function Q:Print(fmt, ...)
    DEFAULT_CHAT_FRAME:AddMessage("|cffeb9339" .. Q.Name() .. "|r: " .. (select("#", ...) > 0 and fmt:format(...) or fmt))
end

-- Tabs in window order. "overview" is built by the window itself.
Q.TABS = {
    { id = "overview", name = "Overview" },
    { id = "pvp", name = "PvP" },
    { id = "professions", name = "Professions" },
}
local KNOWN_TAB = {}
for _, t in ipairs(Q.TABS) do KNOWN_TAB[t.id] = true end

---------------------------------------------------------------------------
-- Saved data, all account-wide.
--   EncorePvPDB                Encore-PvP's features and frame positions
--   EncoreProfessionsDB.engine the Professions tab's features (fishing, Train all) and the fishing bar position;
--                              copied once from Encore-QoL's EncoreQoLProfDB (see retireQoL)
--   db.features[id] = { on = true|nil, <option> = value, ... }
-- The window state and the CVars Encore changed go to EncoreProfessionsDB.engine when Encore-Professions is
-- loaded, EncorePvPDB.engine otherwise. A module that isn't loaded gets an empty table, never its saved one, so
-- nothing is lost when it comes back.
---------------------------------------------------------------------------
local function initTable(t)
    if type(t) ~= "table" then t = {} end
    t.schema = t.schema or Q.SCHEMA
    if type(t.features) ~= "table" then t.features = {} end
    if type(t.frames) ~= "table" then t.frames = {} end
    return t
end

local function initPvP()
    if type(_G.EncorePvPDB) ~= "table" then EncorePvPDB = {} end
    Q.pvpDB = initTable(EncorePvPDB)
end

local function initProf()
    if type(_G.EncoreProfessionsDB) ~= "table" then EncoreProfessionsDB = {} end
    EncoreProfessionsDB.engine = initTable(EncoreProfessionsDB.engine)
    Q.profDB = EncoreProfessionsDB.engine
end

local function initLoaded(name)
    Q.loaded[name] = true
    if name == PVP then initPvP() else initProf() end
end

function Q:InitDB()
    for _, name in ipairs({ PVP, PROF }) do
        if C_AddOns.IsAddOnLoaded(name) then initLoaded(name) end
    end
    Q.pvpDB = Q.pvpDB or initTable(nil)
    if Q.loaded[PROF] then
        Q.db = Q.profDB
    elseif Q.loaded[PVP] then
        EncorePvPDB.engine = initTable(EncorePvPDB.engine)
        Q.db = EncorePvPDB.engine
    else
        Q.db = initTable(nil)
    end
    Q.profDB = Q.profDB or initTable(nil)
    if type(Q.db.window) ~= "table" then Q.db.window = {} end
    if type(Q.db.seen) ~= "table" then Q.db.seen = {} end
end

-- Encore-QoL was removed in 0.2.11. If its folder is still in AddOns it loads one last time: its features are not
-- taken in (Q:Feature ignores them), the fishing and Train all settings are copied into Encore-Professions (never
-- over a setting already there), every CVar it changed is put back, its saved data is cleared, and it is turned off
-- for the next /reload.
local function retireQoL()
    if not C_AddOns.IsAddOnLoaded(OLDQOL) then return end
    local prof = type(_G.EncoreQoLProfDB) == "table" and _G.EncoreQoLProfDB
    if prof and Q.loaded[PROF] then
        for id, t in pairs(type(prof.features) == "table" and prof.features or {}) do
            if type(t) == "table" and Q.profDB.features[id] == nil then Q.profDB.features[id] = CopyTable(t) end
        end
        for k, v in pairs(type(prof.frames) == "table" and prof.frames or {}) do
            if Q.profDB.frames[k] == nil then Q.profDB.frames[k] = type(v) == "table" and CopyTable(v) or v end
        end
    end
    local old = type(_G.EncoreQoLDB) == "table" and _G.EncoreQoLDB
    -- Encore-PvP's settings were in EncoreQoLDB before 0.2.9.3; copied the same way if that never happened.
    if old and Q.loaded[PVP] and not Q.pvpDB.fromQoL then
        for _, f in ipairs(Q.order) do
            local t = f.tab == "pvp" and type(old.features) == "table" and old.features[f.id]
            if type(t) == "table" and Q.pvpDB.features[f.id] == nil then Q.pvpDB.features[f.id] = CopyTable(t) end
        end
        for k, v in pairs(type(old.frames) == "table" and old.frames or {}) do
            if Q.pvpDB.frames[k] == nil then Q.pvpDB.frames[k] = type(v) == "table" and CopyTable(v) or v end
        end
        Q.pvpDB.fromQoL = true
    end
    if old and type(old.cvars) == "table" then
        for name, value in pairs(old.cvars) do pcall(C_CVar.SetCVar, name, tostring(value)) end
    end
    _G.EncoreQoLDB, _G.EncoreQoLProfDB = nil, nil
    if C_AddOns.DisableAddOn then pcall(C_AddOns.DisableAddOn, OLDQOL) end
    C_Timer.After(5, function()
        DEFAULT_CHAT_FRAME:AddMessage("|cffeb9339Encore|r: Encore-QoL is no longer part of Encore Essentials. One-button fishing and Train all are in Encore-Professions now, with your settings. Encore-QoL is turned off; /reload to finish, and you can delete the EncoreEssentials_QoL folder.")
    end)
end

---------------------------------------------------------------------------
-- Events: one frame, any number of listeners per event.
---------------------------------------------------------------------------
local eventFrame = CreateFrame("Frame")
local listeners = {}

eventFrame:SetScript("OnEvent", function(_, event, ...)
    local list = listeners[event]
    if not list then return end
    for i = #list, 1, -1 do
        local entry = list[i]
        if entry then
            local ok, err = pcall(entry.fn, event, ...)
            if not ok then geterrorhandler()(err) end
        end
    end
end)

-- Q:On("EVENT", fn [, unit1, unit2]) returns a handle for Q:Off.
function Q:On(event, fn)
    local list = listeners[event]
    if not list then
        list = {}
        listeners[event] = list
        pcall(eventFrame.RegisterEvent, eventFrame, event)
    end
    local entry = { fn = fn, event = event }
    list[#list + 1] = entry
    return entry
end

function Q:Off(entry)
    local list = entry and listeners[entry.event]
    if not list then return end
    for i = #list, 1, -1 do
        if list[i] == entry then table.remove(list, i) end
    end
    if #list == 0 then
        listeners[entry.event] = nil
        pcall(eventFrame.UnregisterEvent, eventFrame, entry.event)
    end
end

-- Work that must wait until combat ends (protected frames, bindings).
local afterCombat = {}
function Q:AfterCombat(key, fn)
    if not InCombatLockdown() then
        fn()
        return
    end
    afterCombat[key] = fn
end
Q:On("PLAYER_REGEN_ENABLED", function()
    local queue = afterCombat
    afterCombat = {}
    for _, fn in pairs(queue) do
        local ok, err = pcall(fn)
        if not ok then geterrorhandler()(err) end
    end
end)

---------------------------------------------------------------------------
-- Features
---------------------------------------------------------------------------
Q.features = {}  -- id -> feature
Q.order = {}     -- registration order

local Feature = {}
Feature.__index = Feature

-- Saved table for this feature (Encore-Professions' table for the Professions tab, Encore-PvP's for PvP).
function Feature:Saved()
    if self.ignored then
        self._saved = self._saved or {}
        return self._saved
    end
    local root = (self.tab == "professions" and Q.profDB) or (self.tab == "pvp" and Q.pvpDB) or Q.db
    local t = root.features[self.id]
    if type(t) ~= "table" then t = {}; root.features[self.id] = t end
    return t
end

function Feature:Get(key)
    local v = self:Saved()[key]
    if v == nil and self.defaults then v = self.defaults[key] end
    return v
end

function Feature:Set(key, value)
    self:Saved()[key] = value
    if self.active and self.OnOption then
        local ok, err = pcall(self.OnOption, self, key, value)
        if not ok then geterrorhandler()(err) end
    end
    Q:Changed(self)
end

-- Listeners and timers made through the feature are dropped automatically when it turns off.
function Feature:On(event, fn)
    self._events = self._events or {}
    local entry = Q:On(event, function(...) if self.active then fn(...) end end)
    self._events[#self._events + 1] = entry
    return entry
end

function Feature:Ticker(seconds, fn)
    self._tickers = self._tickers or {}
    local t = C_Timer.NewTicker(seconds, function() if self.active then fn() end end)
    self._tickers[#self._tickers + 1] = t
    return t
end

-- hooksecurefunc can't be undone, so the hook is made once and only does something while the feature is on.
-- f:Hook("GlobalFunction", fn) or f:Hook(table, "method", fn).
function Feature:Hook(target, method, fn)
    if fn == nil then target, method, fn = _G, target, method end
    if type(target) ~= "table" or type(target[method]) ~= "function" then return end
    self._hooked = self._hooked or {}
    local key = tostring(target) .. ":" .. method
    if self._hooked[key] then return end
    self._hooked[key] = true
    local wrapped = function(...) if self.active then fn(...) end end
    if target == _G then hooksecurefunc(method, wrapped) else hooksecurefunc(target, method, wrapped) end
end

function Feature:HookScript(frame, script, fn)
    if not frame then return end
    self._scripts = self._scripts or {}
    local key = tostring(frame) .. ":" .. script
    if self._scripts[key] then return end
    self._scripts[key] = true
    frame:HookScript(script, function(...) if self.active then fn(...) end end)
end

local function cleanup(f)
    for _, e in ipairs(f._events or {}) do Q:Off(e) end
    for _, t in ipairs(f._tickers or {}) do t:Cancel() end
    f._events, f._tickers = nil, nil
end

-- Q:Feature{ id, tab, section, name, desc, defaults = {}, options = {...},
--            detect = {...} (see Detect.lua), Enable = fn(self), Disable = fn(self), OnOption = fn(self, key, v),
--            needsReload = true when turning off can't be undone without /reload }
function Q:Feature(def)
    assert(def.id and def.tab and def.name, "feature needs id, tab and name")
    local f = setmetatable(def, Feature)
    -- A tab no module shows any more (a left-over Encore-QoL folder), or an id already taken: kept out.
    if not KNOWN_TAB[f.tab] or self.features[f.id] then
        f.status, f.ignored = "off", true
        return f
    end
    f.status = "off"
    self.features[f.id] = f
    self.order[#self.order + 1] = f
    if self.ready then self:Apply(f) end
    return f
end

-- Status: "off", "on" (Encore runs it), "locked" (f.owner names the addon), "replaced", "error".
function Q:Apply(f)
    local wanted = f:Saved().on == true
    local owner, replaced = self:DetectOwner(f)
    if owner then
        f.owner, f.replaced = owner, replaced
        if f.active then self:Stop(f) end
        f.status = replaced and "replaced" or "locked"
        return
    end
    f.owner, f.replaced = nil, nil
    if wanted and not f.active then
        self:Start(f)
    elseif not wanted and f.active then
        self:Stop(f)
    end
    if not f.active and f.status ~= "error" then f.status = "off" end
end

function Q:Start(f)
    f.active = true
    f.status = "on"
    if f.Enable then
        local ok, err = pcall(f.Enable, f)
        if not ok then
            f.active = false
            f.status = "error"
            f.error = err
            cleanup(f)
            geterrorhandler()(err)
        end
    end
end

function Q:Stop(f)
    f.active = false
    if f.Disable then
        local ok, err = pcall(f.Disable, f)
        if not ok then geterrorhandler()(err) end
    end
    cleanup(f)
    f.status = "off"
end

-- Called by the window's switch.
function Q:SetEnabled(id, on)
    local f = self.features[id]
    if not f then return end
    if f.owner then return end -- locked: turn it off in the other addon first
    f:Saved().on = on and true or nil
    self:Apply(f)
    if not on and f.needsReload then self:Print("%s is off. A /reload puts the game's own version fully back.", f.name) end
    self:Changed(f)
end

function Q:IsEnabled(id)
    local f = self.features[id]
    return f and f.active == true
end

function Q:Get(id, key)
    local f = self.features[id]
    return f and f:Get(key)
end

-- The window listens for this to redraw.
Q.callbacks = {}
function Q:Changed(f)
    for _, cb in ipairs(self.callbacks) do pcall(cb, f) end
end

function Q:Recheck()
    for _, f in ipairs(self.order) do self:Apply(f) end
    self:Changed()
end

---------------------------------------------------------------------------
-- Helpers used by several features
---------------------------------------------------------------------------
local GOLD_ICON = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t"
local SILVER_ICON = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t"
local COPPER_ICON = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t"

-- Money as gold, silver and copper with coin icons; zero parts left out.
function Q.Coins(copper)
    copper = math.floor(tonumber(copper) or 0)
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local parts = {}
    if g > 0 then parts[#parts + 1] = BreakUpLargeNumbers and BreakUpLargeNumbers(g) .. GOLD_ICON or g .. GOLD_ICON end
    if s > 0 then parts[#parts + 1] = s .. SILVER_ICON end
    if c > 0 or #parts == 0 then parts[#parts + 1] = c .. COPPER_ICON end
    return table.concat(parts, " ")
end

Q.GetItemInfo = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
Q.GetContainerNumSlots = (C_Container and C_Container.GetContainerNumSlots) or _G.GetContainerNumSlots
Q.GetContainerNumFreeSlots = (C_Container and C_Container.GetContainerNumFreeSlots) or _G.GetContainerNumFreeSlots
Q.GetContainerItemInfo = (C_Container and C_Container.GetContainerItemInfo) or _G.GetContainerItemInfo
Q.UseContainerItem = (C_Container and C_Container.UseContainerItem) or _G.UseContainerItem

function Q.SpellName(id)
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
    return GetSpellInfo and (GetSpellInfo(id)) or nil
end

-- A unit's whole name. On WoW Forever UnitName gives the first name and the surname apart, while chat and addon
-- messages carry them joined ("Berya Ebonlocke"); elsewhere the second value is the realm and is left off.
function Q.FullName(unit)
    local name, second = UnitName(unit or "player")
    if not name then return nil end
    if second and second ~= "" and RegionalUniqueNamesEnabled and RegionalUniqueNamesEnabled() then
        local consts = Constants and Constants.CharacterNameSeparatorConsts
        return name .. (consts and consts.CHARACTERNAME_SURNAME_SEPARATOR or " ") .. second
    end
    return name
end

-- Hides a frame and keeps it hidden when the game shows it again, until restored.
local hidden = {}
function Q.KeepHidden(frame)
    if not frame or hidden[frame] then return end
    hidden[frame] = true
    frame:Hide()
    if not frame.encoreQoLHook then
        frame.encoreQoLHook = true
        hooksecurefunc(frame, "Show", function(self) if hidden[self] then self:Hide() end end)
    end
end
function Q.Unhide(frame, show)
    if not frame or not hidden[frame] then return end
    hidden[frame] = nil
    if show ~= false then frame:Show() end
end

-- Shift held means "not this time" for every automation.
function Q.Skip() return IsShiftKeyDown() end

-- Party or raid chat for announcements, never say.
function Q.GroupChannel()
    if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInRaid() then return "RAID" end
    if IsInGroup() then return "PARTY" end
    return nil
end

-- Remembers a CVar's value the first time Encore changes it, and puts it back later.
-- The original is kept in the saved data (EncoreProfessionsDB.engine.cvars), because the game saves CVars across sessions: a
-- value kept only in memory was lost at the next /reload, and turning the feature off then changed nothing.
-- temporary = true for short boosts (fishing sound): those are put back at logout, and at the next login if the
-- game closed without one.
local memoryCVars = {}
local function cvarStore()
    local db = Q.loaded[PROF] and Q.profDB or Q.db
    if not db then return memoryCVars, {} end
    if type(db.cvars) ~= "table" then db.cvars = {} end
    if type(db.cvarTemp) ~= "table" then db.cvarTemp = {} end
    return db.cvars, db.cvarTemp
end
function Q.SetCVar(name, value, temporary)
    local current = C_CVar.GetCVar(name)
    if current == nil then return false end
    local originals, temp = cvarStore()
    if originals[name] == nil then originals[name] = current end
    if temporary then temp[name] = true end
    C_CVar.SetCVar(name, tostring(value))
    return true
end
function Q.RestoreCVar(name)
    local originals, temp = cvarStore()
    if originals[name] ~= nil then
        C_CVar.SetCVar(name, tostring(originals[name]))
        originals[name] = nil
    end
    temp[name] = nil
end
-- Puts back every temporary change (logout, or a login after the game closed without one).
function Q.RestoreTemporaryCVars()
    local _, temp = cvarStore()
    for name in pairs(temp) do Q.RestoreCVar(name) end
end

---------------------------------------------------------------------------
-- Start-up. The settings load with each module (ADDON_LOADED); features start at login, when all are in.
---------------------------------------------------------------------------
Q:On("ADDON_LOADED", function(_, name)
    if name == PVP or name == PROF then initLoaded(name) end
    if Q.ready then
        -- An addon loaded late may own a feature now.
        C_Timer.After(0.5, function() Q:Recheck() end)
    end
end)

Q:On("PLAYER_LOGIN", function()
    Q:InitDB()
    retireQoL()
    Q.ready = true
    Q.RestoreTemporaryCVars() -- left over when the game closed during a boost
    for _, f in ipairs(Q.order) do Q:Apply(f) end
    if Q.ReportNewOverlaps then Q:ReportNewOverlaps() end
end)

Q:On("PLAYER_LOGOUT", function() Q.RestoreTemporaryCVars() end)

function Q:Toggle()
    if self.ToggleWindow then self:ToggleWindow() end
end
