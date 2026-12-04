-- Encore-DB Collections tab, laid out like AtlasLoot's Collections module. Left list, in this order:
--   Tier sets (Tier 0 to 3), Raid sets (Zul'Gurub, Ahn'Qiraj), PvP sets (Rare, Epic), Other sets (Crafted, Dropped),
--   World drops (World Epics, World Rares; Window.lua draws those), Collectibles (mounts, companions, tabards,
--   legendaries) and Class skills (rogue poisons).
-- An item set group opens on a class list (your own class first picked); a class shows its set pieces in slot order with
-- where each drops, whether you have it, and the set bonuses. The PvP tab shows the same PvP set groups (pvpEntries).
-- All data comes from Data/Extras.lua: ns.ItemSets, ns.Collections and ns.ClassSkills. Window.lua calls in here.
local _, ns = ...

local View = {}
ns.CollectionsView = View

local SIDE_TEXT = { A = "Alliance", H = "Horde" }
local OWNED_ICON = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t "
local function ui() return ns.UI end
local function cols() return ns.Collections or {} end
local function classSkills() return ns.ClassSkills or {} end

local CLASS_ORDER = { "Warrior", "Paladin", "Hunter", "Rogue", "Priest", "Shaman", "Mage", "Warlock", "Druid" }
-- Class icon coordinates in the game's class icon sheets (same as CLASS_ICON_TCOORDS, for clients without it)
local CLASS_COORDS = {
    WARRIOR = { 0, 0.25, 0, 0.25 }, MAGE = { 0.25, 0.49609375, 0, 0.25 }, ROGUE = { 0.49609375, 0.7421875, 0, 0.25 },
    DRUID = { 0.7421875, 0.98828125, 0, 0.25 }, HUNTER = { 0, 0.25, 0.25, 0.5 }, SHAMAN = { 0.25, 0.49609375, 0.25, 0.5 },
    PRIEST = { 0.49609375, 0.7421875, 0.25, 0.5 }, WARLOCK = { 0.7421875, 0.98828125, 0.25, 0.5 }, PALADIN = { 0, 0.25, 0.5, 0.75 },
}
local CLASS_CIRCLES = "Interface\\TargetingFrame\\UI-Classes-Circles"
local function classCoords(class)
    local tok = class and class:upper()
    if not tok then return nil end
    return (CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[tok]) or CLASS_COORDS[tok]
end
local function myClass()
    if not UnitClass then return nil end
    local _, tok = UnitClass("player")
    if not tok then return nil end
    for _, c in ipairs(CLASS_ORDER) do if c:upper() == tok then return c end end
end

-- Slot order for a set's pieces: head to feet, then jewellery, then weapons.
local SLOT_ORDER = {
    INVTYPE_HEAD = 1, INVTYPE_NECK = 2, INVTYPE_SHOULDER = 3, INVTYPE_CLOAK = 4, INVTYPE_CHEST = 5, INVTYPE_ROBE = 5,
    INVTYPE_BODY = 6, INVTYPE_TABARD = 7, INVTYPE_WRIST = 8, INVTYPE_HAND = 9, INVTYPE_WAIST = 10, INVTYPE_LEGS = 11,
    INVTYPE_FEET = 12, INVTYPE_FINGER = 13, INVTYPE_TRINKET = 14, INVTYPE_WEAPON = 15, INVTYPE_WEAPONMAINHAND = 15,
    INVTYPE_2HWEAPON = 15, INVTYPE_WEAPONOFFHAND = 16, INVTYPE_SHIELD = 16, INVTYPE_HOLDABLE = 16, INVTYPE_RANGED = 17,
    INVTYPE_RANGEDRIGHT = 17, INVTYPE_THROWN = 17, INVTYPE_RELIC = 17,
}
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
local function slotRank(id)
    local equipLoc = GetItemInfoInstant and select(4, GetItemInfoInstant(id))
    return SLOT_ORDER[equipLoc or ""] or 99
end
local function inSlotOrder(pieces)
    local list = {}
    for i, id in ipairs(pieces) do list[i] = id end
    local rank = {}
    for _, id in ipairs(list) do rank[id] = slotRank(id) end
    table.sort(list, function(a, b)
        if rank[a] ~= rank[b] then return rank[a] < rank[b] end
        return a < b
    end)
    return list
end

local function owned(id)
    local count = GetItemCount and GetItemCount(id, true) or 0
    return count > 0
end

---------------------------------------------------------------------------
-- Set groups: ns.ItemSets is grouped by source; each group gets a category for the left list.
---------------------------------------------------------------------------
-- Groups may say cat = "tier" | "raid" | "pvp" | "other" in Data/Extras.lua; older groups are told apart by name.
local function catOf(g)
    if g.cat then return g.cat end
    local t = g.text or ""
    if t:find("^PvP") then return "pvp" end
    if t:find("^Tier") then return "tier" end
    if t == "Other sets" then return "other" end
    return "raid"
end
-- "PvP sets (rare)" shows as "Rare" under PvP sets.
local function label(g)
    local q = (g.text or ""):match("^PvP sets %((%a+)%)$")
    if q then return q:sub(1, 1):upper() .. q:sub(2) end
    return g.text
end
local SET_CATS = {
    { cat = "tier", key = "colTier", text = "Tier sets" },
    { cat = "raid", key = "colRaid", text = "Raid sets" },
    { cat = "pvp", key = "colPvP", text = "PvP sets" },
    { cat = "other", key = "colOther", text = "Other sets" },
}

local crafted
local function isCrafted(id)
    if not crafted then
        crafted = {}
        for _, list in pairs(ns.Recipes or {}) do
            for _, r in ipairs(list) do if r[7] then crafted[r[7]] = true end end
        end
    end
    return crafted[id] == true
end

local groupsCache, groupsSource
-- { { key, text, cat, raid?, sets = { set, ... } }, ... }: "Other sets" is split into crafted and dropped sets.
local function setGroups()
    local src = ns.ItemSets or {}
    if groupsCache and groupsSource == src then return groupsCache end
    local out = {}
    for _, gIn in ipairs(src) do
        -- s.level is the set's ITEM level, so only PvP sets are filtered on it: the PvP sets above 60 are Burning
        -- Crusade sets (not in WoW Forever). Raid and other sets have item levels above 60 and always show.
        local g = { key = gIn.key, text = gIn.text, cat = gIn.cat, raid = gIn.raid, sets = {} }
        local cat = catOf(g)
        for _, s in ipairs(gIn.sets) do
            if not (cat == "pvp" and s.level and s.level > 60) then g.sets[#g.sets + 1] = s end
        end
        if cat == "other" then
            local made, dropped = {}, {}
            for _, s in ipairs(g.sets) do
                local any = false
                for _, id in ipairs(s.pieces) do if isCrafted(id) then any = true break end end
                if any then made[#made + 1] = s else dropped[#dropped + 1] = s end
            end
            if #made > 0 then out[#out + 1] = { key = "crafted", text = "Crafted sets", cat = cat, sets = made } end
            if #dropped > 0 then out[#out + 1] = { key = "dropped", text = "Dropped sets", cat = cat, sets = dropped } end
        elseif #g.sets > 0 then
            out[#out + 1] = { key = g.key or g.text, text = label(g), title = g.text, cat = cat, raid = g.raid, sets = g.sets }
        end
    end
    groupsCache, groupsSource = out, src
    return out
end
local function setGroupByKey(key)
    for _, g in ipairs(setGroups()) do if g.key == key then return g end end
end

-- The classes with sets in a group, in CLASS_ORDER, and the sets without a class: { { class, sets } }, { set, ... }
local function byClass(sg)
    local by, classless = {}, {}
    for _, s in ipairs(sg.sets) do
        if s.class then
            by[s.class] = by[s.class] or {}
            table.insert(by[s.class], s)
        else
            classless[#classless + 1] = s
        end
    end
    local list = {}
    for _, c in ipairs(CLASS_ORDER) do if by[c] then list[#list + 1] = { class = c, sets = by[c] } end end
    return list, classless
end

-- The part of a group shown first: your class when it has a set there, else everything.
local function firstPart(sg)
    local me = myClass()
    if not me then return nil end
    for _, s in ipairs(sg.sets) do if s.class == me then return me end end
end

-- The levels a class skill's recipes are learned at, lowest first: { { level, recipes = { ... } } }.
local function skillLevels(k)
    local by, list = {}, {}
    for _, r in ipairs(k.recipes) do
        local lv = r.level or 0
        if not by[lv] then by[lv] = { level = lv, recipes = {} }; list[#list + 1] = by[lv] end
        local t = by[lv].recipes
        t[#t + 1] = r
    end
    table.sort(list, function(a, b) return a.level < b.level end)
    return list
end

local function count(c)
    local n = 0
    for _, g in ipairs(c.groups) do n = n + #g.items end
    return n
end

-- Where the Collections tab and the PvP tab keep their place: { cat, part, setPart(value) }.
-- state.colCat: a collection key, "set:<group key>" for an item set group, "skill<i>" for class skill i, or "world"
-- (Window.lua). state.colPart: a class name or set index in a set group, a group or level index elsewhere, nil = all.
local function place(where)
    local st = ui().state
    if where == "pvp" then
        return { cat = st.pvpSet and ("set:" .. st.pvpSet), part = st.pvpPart, setPart = function(v) st.pvpPart = v end }
    end
    return { cat = st.colCat, part = st.colPart, setPart = function(v) st.colPart = v end }
end

local function current(where)
    local st = ui().state
    local k = place(where).cat
    if k == "world" then return end -- world drops: Window.lua draws those
    if type(k) == "string" then
        local sk = k:match("^set:(.+)$")
        local sg = sk and setGroupByKey(sk)
        if sg then return nil, sg end
        local ki = tonumber(k:match("^skill(%d+)$"))
        if ki and classSkills()[ki] then return nil, nil, classSkills()[ki] end
        for _, c in ipairs(cols()) do if c.key == k then return c end end
    end
    if where == "pvp" then return end
    local first -- the first set group in the order the left list shows them
    for _, c in ipairs(SET_CATS) do
        for _, sg in ipairs(setGroups()) do
            if not first and sg.cat == c.cat then first = sg end
        end
    end
    if first then
        st.colCat, st.colPart = "set:" .. first.key, firstPart(first)
        return nil, first
    end
    if cols()[1] then st.colCat = cols()[1].key; return cols()[1] end
end

---------------------------------------------------------------------------
-- Left list
---------------------------------------------------------------------------
local function setLeaf(sg, selected, onClick)
    return { kind = "leaf", text = sg.text, right = tostring(#sg.sets), selected = selected, onClick = onClick }
end

function View.tree(pick)
    local st = ui().state
    current()
    local groups = {}
    for _, c in ipairs(SET_CATS) do
        local entries = {}
        for _, sg in ipairs(setGroups()) do
            if sg.cat == c.cat then
                local cat = "set:" .. sg.key
                entries[#entries + 1] = setLeaf(sg, st.colCat == cat, function() st.colCat, st.colPart = cat, firstPart(sg); pick() end)
            end
        end
        groups[#groups + 1] = { key = c.key, text = c.text, entries = entries }
    end
    -- World drops (drawn by Window.lua when state.colCat is "world")
    local W = ui().world
    if W then
        local entries = {}
        for _, c in ipairs(W.cats) do
            local n, firstBand = 0, nil
            for b in ipairs(W.bands) do
                local k = #W.items(c.cat, b)
                if k > 0 and not firstBand then firstBand = b end
                n = n + k
            end
            if n > 0 then
                entries[#entries + 1] = {
                    kind = "leaf", text = c.text, right = tostring(n), selected = st.colCat == "world" and st.worldQuality == c.cat,
                    onClick = function()
                        st.colCat, st.worldQuality = "world", c.cat
                        if #W.items(c.cat, st.band or 1) == 0 then st.band = firstBand end
                        pick()
                    end,
                }
            end
        end
        groups[#groups + 1] = { key = "colWorld", text = "World drops", entries = entries }
    end
    local entries = {}
    for _, c in ipairs(cols()) do
        entries[#entries + 1] = {
            kind = "leaf", text = c.text, right = tostring(count(c)), selected = st.colCat == c.key,
            onClick = function() st.colCat, st.colPart = c.key, nil; pick() end,
        }
    end
    groups[#groups + 1] = { key = "colItems", text = "Collectibles", entries = entries }
    if classSkills()[1] then
        entries = {}
        for i, k in ipairs(classSkills()) do
            entries[#entries + 1] = {
                kind = "leaf", text = k.text, right = tostring(#k.recipes), selected = st.colCat == "skill" .. i,
                onClick = function() st.colCat, st.colPart = "skill" .. i, nil; pick() end,
            }
        end
        groups[#groups + 1] = { key = "colSkills", text = "Class skills", entries = entries }
    end
    return groups
end

-- The PvP tab's "PvP sets" entries: the same groups and class lists as under Collections.
function View.pvpEntries(pick)
    local st = ui().state
    local entries = {}
    for _, sg in ipairs(setGroups()) do
        if sg.cat == "pvp" then
            entries[#entries + 1] = setLeaf(sg, st.pvpSet == sg.key, function() st.pvpSet, st.pvpPart = sg.key, firstPart(sg); pick() end)
        end
    end
    return entries
end

---------------------------------------------------------------------------
-- Middle list
---------------------------------------------------------------------------
local function setSub(s)
    local t = {}
    if s.side then t[#t + 1] = SIDE_TEXT[s.side] end
    t[#t + 1] = #s.pieces .. " pieces"
    return table.concat(t, "  ·  ")
end

-- The round icon of a set without a class: its first piece's icon.
local function pieceBadge(s)
    local id = s.pieces[1]
    local tex = id and ((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id)))
    if tex then return tex, nil, 36 end
end

function View.sections(rows, where)
    local p = place(where)
    local function choose(v) return function() p.setPart(v); ui().clearSearch(); ui().renderAll() end end
    local c, sg, k = current(where)
    if c then
        rows[#rows + 1] = { kind = "head", title = c.text, meta = count(c) .. " items  ·  " .. (ns.AtlasLootData and ns.AtlasLootData.state ~= "none" and "from AtlasLoot" or "sources from Wowhead Forever") }
        rows[#rows + 1] = { kind = "sec", text = "All sources", sub = count(c) .. " items", selected = p.part == nil, onClick = choose(nil) }
        for i, g in ipairs(c.groups) do
            rows[#rows + 1] = { kind = "sec", text = g.text, sub = #g.items .. (#g.items == 1 and " item" or " items"), selected = p.part == i, onClick = choose(i) }
        end
    elseif sg then
        local classes, classless = byClass(sg)
        local title = sg.cat == "pvp" and ("PvP sets: " .. sg.text:lower()) or sg.text
        rows[#rows + 1] = { kind = "head", title = title, meta = #sg.sets .. (#sg.sets == 1 and " item set" or " item sets") .. (#classes > 0 and "  ·  by class" or "") }
        rows[#rows + 1] = { kind = "sec", text = #classes > 0 and "All classes" or "All sets", sub = #sg.sets .. " sets", selected = p.part == nil, onClick = choose(nil) }
        for _, e in ipairs(classes) do
            local sub = #e.sets == 1 and e.sets[1].name or (#e.sets .. " sets")
            rows[#rows + 1] = {
                kind = "sec", text = e.class, sub = sub, selected = p.part == e.class, onClick = choose(e.class),
                npc = false, badge = CLASS_CIRCLES, badgeCoords = classCoords(e.class), badgeSize = 56,
            }
        end
        for _, s in ipairs(classless) do
            local i
            for n, x in ipairs(sg.sets) do if x == s then i = n end end
            local badge, coords, size = pieceBadge(s)
            local row = { kind = "sec", text = s.name, sub = setSub(s), selected = p.part == i, onClick = choose(i),
                badge = badge, badgeCoords = coords, badgeSize = size }
            if badge then row.npc = false end -- the round disc without a boss portrait, holding the badge
            rows[#rows + 1] = row
        end
    elseif k then
        rows[#rows + 1] = { kind = "head", title = k.text, meta = #k.recipes .. " recipes  ·  from the " .. k.class:lower() .. " trainer" }
        rows[#rows + 1] = { kind = "sec", text = "All levels", sub = #k.recipes .. " recipes", selected = p.part == nil, onClick = choose(nil) }
        for i, l in ipairs(skillLevels(k)) do
            rows[#rows + 1] = { kind = "sec", text = "Level " .. l.level, sub = #l.recipes .. (#l.recipes == 1 and " recipe" or " recipes"), selected = p.part == i, onClick = choose(i) }
        end
    end
end

---------------------------------------------------------------------------
-- Items
---------------------------------------------------------------------------
-- Set bonus lines ("(2) Set: ...") from a piece's tooltip, when the client offers tooltip data. Nil until cached.
local function setBonuses(s)
    if not (C_TooltipInfo and C_TooltipInfo.GetItemByID) then return nil end
    for _, id in ipairs(s.pieces) do
        local ok, data = pcall(C_TooltipInfo.GetItemByID, id)
        if ok and data and data.lines then
            local out = {}
            for _, line in ipairs(data.lines) do
                local t = line.leftText
                if type(t) == "string" and not (issecretvalue and issecretvalue(t)) and t:find("^%(%d+%) ") then out[#out + 1] = t end
            end
            if #out > 0 then return out end
        end
    end
end

-- Where a piece drops or is sold, from the loot data (first place), for the Source column.
local function sourceOf(id)
    local w = ns.LootData and ns.LootData.Where(id)
    local first = w and w[1]
    return first and first.text or nil
end

function View.blocks(where)
    local U = ui()
    local p = place(where)
    local blocks, shown, total = {}, 0, 0
    local function addGrid(list, fromOf)
        local cells = {}
        for _, e in ipairs(list) do
            total = total + 1
            local id = type(e) == "table" and e[1] or e
            local info = U.itemInfo(id)
            if U.passesInfo(info) then cells[#cells + 1] = U.cellFromInfo(id, info, { from = fromOf and fromOf(e) }) end
        end
        shown = shown + #cells
        if #cells > 0 then blocks[#blocks + 1] = U.grid(cells, { from = "Source" }) end
        return #cells
    end
    local c, sg, k = current(where)
    if c then
        for i, g in ipairs(c.groups) do
            if p.part == nil or p.part == i then
                blocks[#blocks + 1] = U.heading(c.text .. ": " .. g.text:lower())
                if addGrid(g.items, function(e) return e[2] end) == 0 then blocks[#blocks] = nil end
            end
        end
    elseif sg then
        for i, s in ipairs(sg.sets) do
            if p.part == nil or p.part == i or (s.class ~= nil and p.part == s.class) then
                local have = 0
                for _, id in ipairs(s.pieces) do if owned(id) then have = have + 1 end end
                local note = {}
                if s.class and p.part ~= s.class then note[#note + 1] = s.class end
                if s.side then note[#note + 1] = SIDE_TEXT[s.side] end
                note[#note + 1] = ("%d of %d collected"):format(have, #s.pieces)
                blocks[#blocks + 1] = U.heading(s.name .. "  |cff9d9d9d" .. table.concat(note, ", ") .. "|r")
                local n = addGrid(inSlotOrder(s.pieces), function(id)
                    local src = sourceOf(id) or ""
                    return owned(id) and (OWNED_ICON .. src) or src
                end)
                if n == 0 then
                    blocks[#blocks] = nil
                else
                    local bonus = setBonuses(s)
                    if bonus then blocks[#blocks + 1] = U.textLine("|cff9d9d9d" .. table.concat(bonus, "\n") .. "|r") end
                end
            end
        end
        if sg.raid and #blocks > 0 then
            table.insert(blocks, 1, U.textLine("|cff9d9d9dDrops in " .. sg.raid .. ", once WoW Forever opens it.|r"))
        end
    elseif k then
        for i, l in ipairs(skillLevels(k)) do
            if p.part == nil or p.part == i then
                local cells = {}
                for _, r in ipairs(l.recipes) do
                    total = total + 1
                    local cell = U.recipeCell(r, k.class .. " trainer")
                    if U.passesRecipe(r, cell) then cells[#cells + 1] = cell end
                end
                shown = shown + #cells
                if #cells > 0 then
                    blocks[#blocks + 1] = U.heading(k.text .. ": level " .. l.level)
                    blocks[#blocks + 1] = U.grid(cells)
                end
            end
        end
    else
        return { U.emptyLine("No collections recorded in WoW Forever yet.") }, "Collections"
    end
    if shown == 0 then
        blocks = { U.emptyLine(total > 0 and "Nothing here matches the filters. Press Reset to show everything." or "No items.") }
    end
    local name = (c or sg or k).text
    if sg and type(p.part) == "string" then name = name .. ", " .. p.part end
    return blocks, ("%s: %d %s shown"):format(name, shown, k and "recipes" or "items")
end

-- Search: where each item is, for items nothing else lists.
function View.index(where)
    for _, c in ipairs(cols()) do
        for _, g in ipairs(c.groups) do
            for _, e in ipairs(g.items) do
                if not where[e[1]] then where[e[1]] = { text = c.text .. ": " .. e[2], tab = "collections", cat = c.key } end
            end
        end
    end
    for _, g in ipairs(setGroups()) do
        for p, s in ipairs(g.sets) do
            for _, id in ipairs(s.pieces) do
                if not where[id] then where[id] = { text = s.name, tab = "collections", cat = "set:" .. g.key, part = s.class or p } end
            end
        end
    end
    for i, k in ipairs(classSkills()) do
        for p, l in ipairs(skillLevels(k)) do
            for _, r in ipairs(l.recipes) do
                local id = r[7]
                if id and not where[id] then where[id] = { text = k.text .. ": level " .. l.level, tab = "collections", cat = "skill" .. i, part = p } end
            end
        end
    end
end

function View.goTo(w)
    local st = ui().state
    st.colCat, st.colPart = w.cat, w.part
end
