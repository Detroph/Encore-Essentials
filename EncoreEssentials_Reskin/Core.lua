-- Encore-Reskin: gives other popular addons Encore's look, in whichever look Encore uses (Encore or Soft).
--
-- Every skin is OFF until the player turns it on (Det, 2026-12-07), one switch per addon, in Options > AddOns >
-- Encore Essentials > Encore-Reskin. Its own window (Window.lua, /ereskin, a tile in the Encore window) holds the same
-- switches. A switch takes effect after a reload: a skin only ever adds Encore's art to the
-- other addon's frames at runtime, it never changes that addon's files or saved settings, and it is easier to put
-- frames back by reloading than by undoing every change.
--
-- Skins never copy code from the addons they dress (most of them are All Rights Reserved). They only use what the
-- game shows of those addons at runtime: their public APIs where there is one (Baganator's skin listener,
-- RestedXP's theme table, PallyPower's update calls) and their frames otherwise.
local ADDON, ns = ...
local Encore = _G.EncoreEssentials
local R = { skins = {}, order = {} }
ns.R = R
ns.Encore = Encore
ns.UI = Encore and Encore.UI
if Encore and Encore.RegisterModule then Encore:RegisterModule("Reskin", R) end

---------------------------------------------------------------------------
-- Saved settings: EncoreReskinDB.skins[key] = true for a skin that is on (nil = off, the default).
---------------------------------------------------------------------------
function R.DB()
    if type(EncoreReskinDB) ~= "table" then EncoreReskinDB = {} end
    if type(EncoreReskinDB.skins) ~= "table" then EncoreReskinDB.skins = {} end
    return EncoreReskinDB
end

-- What the switch says now (the saved choice).
function R.IsOn(key) return R.DB().skins[key] == true end

-- Whether the skin is dressing frames in this session: its switch was on when the UI loaded. A switch flipped since
-- then waits for the reload.
function R.IsActive(key)
    local s = R.skins[key]
    return s ~= nil and s.active == true
end

StaticPopupDialogs["ENCORE_RESKIN_RELOAD"] = {
    text = "Encore-Reskin: reload the interface now so the change takes effect?",
    button1 = RELOADUI or "Reload UI",
    button2 = LATER or CANCEL,
    OnAccept = function() ReloadUI() end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

-- quiet: no reload question (the Encore-Reskin window has its own Reload UI button).
function R.SetOn(key, on, quiet)
    R.DB().skins[key] = on and true or nil
    if R.Changed then R.Changed() end
    if not quiet then StaticPopup_Show("ENCORE_RESKIN_RELOAD") end
end

-- Whether any switch (or PallyPower's style) differs from what this session loaded: a reload is waiting.
function R.NeedsReload()
    for _, key in ipairs(R.order) do
        local def = R.skins[key]
        if R.Installed(def) and R.IsOn(key) ~= R.IsActive(key) then return true end
    end
    if R.PallyStyleLoaded and R.IsActive("pallypower") and R.PallyStyleLoaded() ~= R.PallyStyle() then return true end
    return false
end

-- Counts for the Encore window's tile: skins on (saved), and skins for installed addons.
function R.Counts()
    local on, installed = 0, 0
    for _, key in ipairs(R.order) do
        if R.Installed(R.skins[key]) then
            installed = installed + 1
            if R.IsOn(key) then on = on + 1 end
        end
    end
    return on, installed
end

---------------------------------------------------------------------------
-- Skins register here. def = {
--   name    shown in Options,
--   addons  folder names; the skin is offered when the first one is installed and runs once each listed one that
--           is installed has loaded,
--   about   one line for the Options tooltip,
--   early   function() run at Encore-Reskin's own ADDON_LOADED while on (before addons that load after it),
--   apply   function() run once while on, as soon as the addons have loaded (at login at the latest) }
---------------------------------------------------------------------------
function R.Register(key, def)
    def.key = key
    R.skins[key] = def
    R.order[#R.order + 1] = key
end

function R.Installed(def)
    local exists = C_AddOns and C_AddOns.DoesAddOnExist
    return exists and def.addons[1] and exists(def.addons[1]) or false
end

local function loaded(name)
    return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(name)
end

local function ready(def)
    for _, name in ipairs(def.addons) do
        if C_AddOns.DoesAddOnExist(name) and not loaded(name) then return false end
    end
    return loaded(def.addons[1])
end

local function run(def, what)
    local ok, err = pcall(def[what])
    if not ok then geterrorhandler()("Encore-Reskin (" .. def.name .. "): " .. tostring(err)) end
end

local function tryApply()
    for _, key in ipairs(R.order) do
        local def = R.skins[key]
        if def.active and not def.applied and def.apply and ready(def) then
            def.applied = true
            run(def, "apply")
        end
    end
end

---------------------------------------------------------------------------
-- Waiting for frames other addons build later (when their window first opens): R.WhenGlobal(name, fn) calls
-- fn(frame) once _G[name] exists. Checked at login and then every half second while anything is still awaited;
-- the check is a few table look-ups.
---------------------------------------------------------------------------
local awaited = {}
local ticker
local function checkGlobals()
    for i = #awaited, 1, -1 do
        local w = awaited[i]
        local f = _G[w.name]
        if type(f) == "table" and f.GetObjectType then
            table.remove(awaited, i)
            local ok, err = pcall(w.fn, f)
            if not ok then geterrorhandler()("Encore-Reskin: " .. tostring(err)) end
        end
    end
    if #awaited == 0 and ticker then ticker:Cancel(); ticker = nil end
end
function R.WhenGlobal(name, fn)
    awaited[#awaited + 1] = { name = name, fn = fn }
    checkGlobals()
    if #awaited > 0 and not ticker and C_Timer and C_Timer.NewTicker then
        ticker = C_Timer.NewTicker(0.5, checkGlobals)
    end
end

-- Runs fn once, out of combat (now, or as combat ends).
local afterCombat = {}
function R.OutOfCombat(fn)
    if not InCombatLockdown() then fn() return end
    afterCombat[#afterCombat + 1] = fn
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" and name == ADDON then
        R.DB()
        for _, key in ipairs(R.order) do
            local def = R.skins[key]
            def.active = R.IsOn(key) and R.Installed(def)
            if def.active and def.early then run(def, "early") end
        end
        tryApply()
    elseif event == "ADDON_LOADED" then
        tryApply()
    elseif event == "PLAYER_LOGIN" then
        tryApply()
        checkGlobals()
    elseif event == "PLAYER_REGEN_ENABLED" then
        local list = afterCombat
        afterCombat = {}
        for _, fn in ipairs(list) do
            local ok, err = pcall(fn)
            if not ok then geterrorhandler()("Encore-Reskin: " .. tostring(err)) end
        end
    end
end)
