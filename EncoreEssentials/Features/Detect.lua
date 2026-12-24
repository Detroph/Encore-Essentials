-- Encore feature engine: conflict detection. Answers "does another addon already do this, and which one?"
--
-- A feature lists checks in f.detect, tried in order; the first that finds an owner wins:
--   { eqol = "autoReleasePvP" }                  Enhance QoL setting on in the character's profile
--   { leatrix = "AutoReleasePvP" }               Leatrix Plus setting set to "On"
--   { addon = "BetterFishing", var = "BetterFishingDB", key = "autoLoot" }   another addon's saved value is truthy
--   { addon = "Capping" }                        the addon being loaded is enough
-- Only saved settings are read; Encore never changes them.
local Q = _G.EncoreQoL

local IsLoaded = C_AddOns.IsAddOnLoaded

local titleCache = {}
function Q.AddonTitle(folder)
    if titleCache[folder] then return titleCache[folder] end
    local title = C_AddOns.GetAddOnMetadata(folder, "Title") or folder
    title = title:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
    title = strtrim(title)
    if title == "" then title = folder end
    titleCache[folder] = title
    return title
end

-- Enhance QoL keeps one profile per character, picked by GUID.
function Q.EQoLProfile()
    if not IsLoaded("EnhanceQoL") then return nil end
    local db = _G.EnhanceQoLDB
    if type(db) ~= "table" or type(db.profiles) ~= "table" then return nil end
    local keys = type(db.profileKeys) == "table" and db.profileKeys or {}
    local name = keys[UnitGUID("player") or ""] or keys[(UnitName("player") or "") .. " - " .. (GetRealmName() or "")] or "Default"
    return db.profiles[name] or db.profiles.Default
end

local function leatrix(key)
    if not IsLoaded("Leatrix_Plus") then return false end
    local db = _G.LeaPlusDB
    return type(db) == "table" and db[key] == "On"
end

local function check(d)
    if d.eqol then
        local profile = Q.EQoLProfile()
        if profile and profile[d.eqol] == true then return "Enhance QoL" end
    elseif d.leatrix then
        if leatrix(d.leatrix) then return "Leatrix Plus" end
    elseif d.addon and IsLoaded(d.addon) then
        if not d.var then return Q.AddonTitle(d.addon) end
        local t = _G[d.var]
        local v = type(t) == "table" and t[d.key] or nil
        if v and v ~= 0 and v ~= "Off" then return Q.AddonTitle(d.addon) end
    end
    return nil
end

function Q:DetectOwner(f)
    if type(f.detect) ~= "table" then return nil end
    for _, d in ipairs(f.detect) do
        local owner = check(d)
        if owner then return owner end
    end
    return nil
end

-- At most one chat line a day: features you turned on that another addon now runs.
function Q:ReportNewOverlaps()
    local today = date("%Y-%m-%d")
    if self.db.seen.overlapDay == today then return end
    local names = {}
    for _, f in ipairs(self.order) do
        if f:Saved().on and f.owner then names[#names + 1] = f.name .. " (" .. f.owner .. ")" end
    end
    if #names == 0 then return end
    self.db.seen.overlapDay = today
    self:Print("Another addon already runs: %s. Turn it off there to use Encore's. %s opens the settings.",
        table.concat(names, ", "), Q.Slash())
end
