-- Encore Essentials: the one place that reads the QuestieDB addon (https://github.com/Questie/QuestieDB, GPL-3.0).
-- Encore-DB (quests, boss levels) and Encore-Professions (trainers, zones, rank and recipe vendors) both read
-- QuestieDB through Encore.Questie, so a change in QuestieDB is fixed here once.
--
-- Public API (LibQuestieDB, QuestieDB's docs/api.md): Lib.Quest, Lib.Npc, Lib.Item, Lib.Object, Lib.Enum and
-- Lib.RequireContract. QuestieDB keeps a few tables only in its Support modules (zone maps, dungeon areas, quest
-- XP); those reads are marked "not public API" below, each guarded, so a QuestieDB refactor turns the matching
-- part off and shows up in Encore.Questie:Status() (Encore-QoL self-test, Encore window) instead of erroring.
local _, ns = ...
local Encore = ns.Encore

local Questie = { CONTRACT = 3 } -- 3: Enum.factionRaceMasks and Enum.raceMaskById
Encore.Questie = Questie

local state, message, lib = nil, nil, nil -- state: nil (not asked yet), "missing", "old", "ready"
local missingParts = {}

local function metadata(addon, key)
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
    if not get then return nil end
    local ok, v = pcall(get, addon, key)
    return ok and v or nil
end

-- QuestieDB keeps some tables as Lua source text; they are QuestieDB's own data, read once each.
function Questie.LoadTable(src)
    if type(src) == "table" then return src end
    if type(src) ~= "string" then return nil end
    local f = loadstring(src)
    if not f then return nil end
    local ok, t = pcall(f)
    return ok and type(t) == "table" and t or nil
end

function Questie.Round1(v) return math.floor(v * 10 + 0.5) / 10 end

-- A QuestieDB ID field as a list of non-zero numbers.
function Questie.IDs(v)
    if type(v) == "number" then return v ~= 0 and { v } or {} end
    if type(v) ~= "table" then return {} end
    local out = {}
    for _, x in pairs(v) do if type(x) == "number" and x ~= 0 then out[#out + 1] = x end end
    return out
end

-- Bit n of a mask wider than 32 bits, without 32-bit bit operations (Skyborne races sit at bits 32 and 33).
function Questie.HasBit(mask, bitValue) return math.floor(mask / bitValue) % 2 == 1 end

-- LibQuestieDB once it is loaded and new enough; nil, state ("missing" or "old") and QuestieDB's message otherwise.
function Questie:Lib()
    if state == "ready" then return lib end
    if state then return nil, state, message end
    if not _G.LibQuestieDB then
        -- An installed QuestieDB normally loads at login; load it now if it is installed as load-on-demand.
        local load = (C_AddOns and C_AddOns.LoadAddOn) or _G.LoadAddOn
        if load then pcall(load, "QuestieDB") end
    end
    local L = _G.LibQuestieDB
    if type(L) ~= "table" or not L.RequireContract or not L.Quest or not L.Npc then
        state = "missing"
        return nil, state
    end
    local ok, msg = L.RequireContract(self.CONTRACT)
    if not ok then
        state, message = "old", msg
        return nil, state, message
    end
    state, lib = "ready", L
    return lib
end

function Questie:Version() return metadata("QuestieDB", "Version") end

local function support(name)
    local L = Questie:Lib()
    local S = L and L.Support
    if not (S and S.Get) then return nil end
    local ok, mod = pcall(S.Get, name)
    return ok and type(mod) == "table" and mod or nil
end

local function note(part, ok)
    missingParts[part] = (not ok) or nil
    return ok
end

-- AreaTable ID -> uiMap ID (not public API: ZoneDB.private.areaIdToUiMapId[Override]). Built once.
local areaToMap
function Questie:AreaToMap()
    if areaToMap then return areaToMap end
    local zp = (support("ZoneDB") or {}).private or {}
    areaToMap = {}
    for _, key in ipairs({ "areaIdToUiMapId", "areaIdToUiMapIdOverride" }) do
        for a, m in pairs(self.LoadTable(zp[key]) or {}) do areaToMap[a] = m end
    end
    note("zone maps", next(areaToMap) ~= nil)
    return areaToMap
end

-- area ID -> { name, { other area IDs } } (not public API: ZoneDB.private.dungeons).
function Questie:Dungeons()
    local zp = (support("ZoneDB") or {}).private or {}
    local t = type(zp.dungeons) == "table" and zp.dungeons or {}
    note("dungeon areas", next(t) ~= nil)
    return t
end

-- zone symbol -> area ID (ZoneDB.zoneIDs, or the public Enum.zoneIDs).
function Questie:ZoneIDs()
    local L = self:Lib()
    local z = support("ZoneDB")
    return (z and z.zoneIDs) or (L and L.Enum and L.Enum.zoneIDs) or {}
end

-- quest ID -> XP (not public API: QuestXP.db, recorded in WoW Forever).
function Questie:QuestXP()
    local xp = support("QuestXP")
    local t = xp and type(xp.db) == "table" and xp.db or {}
    note("quest XP", next(t) ~= nil)
    return t
end

-- An NPC's first spawn on a map: map, x, y.
function Questie:Place(spawns)
    if type(spawns) ~= "table" then return nil end
    local maps = self:AreaToMap()
    local areas = {}
    for k in pairs(spawns) do areas[#areas + 1] = k end
    table.sort(areas)
    for _, area in ipairs(areas) do
        local map, list = maps[area], spawns[area]
        if map and map ~= 0 and type(list) == "table" then
            for _, p in ipairs(list) do
                if type(p) == "table" and type(p[1]) == "number" and p[1] >= 0 and type(p[2]) == "number" then
                    return map, self.Round1(p[1]), self.Round1(p[2])
                end
            end
        end
    end
end

-- Runs fn as a coroutine a slice per frame (fn yields between slices). done(...) gets fn's results;
-- fail(message) is called if it errors.
function Questie.RunSliced(fn, done, fail)
    local co = coroutine.create(fn)
    local function step()
        local res = { coroutine.resume(co) }
        if not res[1] then
            if fail then fail(tostring(res[2])) end
            return
        end
        if coroutine.status(co) == "dead" then
            if done then done(unpack(res, 2)) end
        elseif C_Timer and C_Timer.After then
            C_Timer.After(0, step)
        else
            step()
        end
    end
    step()
end

-- For the self-test and the Encore window: "ready", "missing" or "old"; plus a line when part of QuestieDB's
-- data could not be read (a QuestieDB update moved it), or nil.
function Questie:Status()
    local _, why, msg = self:Lib()
    local parts = {}
    for p in pairs(missingParts) do parts[#parts + 1] = p end
    table.sort(parts)
    local line
    if why == "old" then line = msg
    elseif #parts > 0 then line = table.concat(parts, ", ") end
    return state, line
end
