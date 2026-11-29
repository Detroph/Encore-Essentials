-- Encore-DB layout: how the Factions and PvP tabs group their vendors (the tabs follow AtlasLoot's modules).
-- Window.lua is near Lua's limit of 200 file-level locals, so the grouping lives here.
--   Factions: Classic factions, New in WoW Forever, Steamwheedle Cartel, then the other side's factions.
--             Battleground factions (those with a PvP vendor too, e.g. The Defilers) only show in the PvP tab.
--   PvP:      your side's battleground factions, then your side's honor rewards, then the other side's.
local _, ns = ...

local L = {}
ns.Layout = L

local SIDE_TEXT = { A = "Alliance", H = "Horde" }
L.SIDE_TEXT = SIDE_TEXT

-- Steamwheedle Cartel towns (faction IDs): Booty Bay, Everlook, Gadgetzan, Ratchet.
local STEAMWHEEDLE = { [21] = true, [577] = true, [369] = true, [470] = true }
-- Factions WoW Forever added have IDs from here on (Classic's stop below 1000).
local FOREVER_FROM = 2500

local function mySide()
    local f = UnitFactionGroup and UnitFactionGroup("player")
    return f == "Alliance" and "A" or f == "Horde" and "H" or nil
end
L.mySide = mySide

local function otherSide(side)
    local me = mySide()
    return side ~= nil and me ~= nil and side ~= me
end

-- A vendor's name in the list: under the Honor rewards heading, "Honor rewards: armor" shows as "Armor".
function L.vendorName(vendor)
    local rest = (vendor.name or ""):match("^Honor rewards: (.+)$")
    if rest and not otherSide(vendor.side) then return rest:sub(1, 1):upper() .. rest:sub(2) end
    return vendor.name
end

-- { { key, text, list = { vendor index, ... } }, ... } in display order; empty groups are left to the caller.
function L.vendorGroups(vendors, kind)
    local me = mySide()
    local otherText = me == "H" and "Alliance factions" or me == "A" and "Horde factions" or "Other side"
    if kind == "pvp" then
        otherText = me == "H" and "Alliance" or me == "A" and "Horde" or "Other side"
        local mine = { key = "bg", text = "Battleground factions", list = {} }
        local honor = { key = "honor", text = "Honor rewards", list = {} }
        local theirs = { key = "bgOther", text = otherText, list = {} }
        for v, vendor in ipairs(vendors) do
            if vendor.kind == "pvp" then
                local g = otherSide(vendor.side) and theirs or (vendor.name or ""):find("^Honor rewards") and honor or mine
                g.list[#g.list + 1] = v
            end
        end
        return { mine, honor, theirs }
    end
    local pvpFaction = {}
    for _, vendor in ipairs(vendors) do
        if vendor.kind == "pvp" and vendor.faction then pvpFaction[vendor.faction] = true end
    end
    local classic = { key = "classic", text = "Classic factions", list = {} }
    local forever = { key = "forever", text = "New in WoW Forever", list = {} }
    local steam = { key = "steam", text = "Steamwheedle Cartel", list = {} }
    local theirs = { key = "other", text = otherText, list = {} }
    for v, vendor in ipairs(vendors) do
        if vendor.kind == kind and not (vendor.faction and pvpFaction[vendor.faction]) then
            local g
            if otherSide(vendor.side) then g = theirs
            elseif vendor.faction and STEAMWHEEDLE[vendor.faction] then g = steam
            elseif (vendor.faction or 0) >= FOREVER_FROM then g = forever
            else g = classic end
            g.list[#g.list + 1] = v
        end
    end
    return { classic, forever, steam, theirs }
end
