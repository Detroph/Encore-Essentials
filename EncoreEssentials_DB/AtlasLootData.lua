-- Encore-DB's loot lists, read live from the installed AtlasLoot Continued addon (Det, 2026-12-04): the Dungeons, Crafting,
-- Factions, PvP and Collections tabs keep Encore-DB's own layout and categories, and their lists come from AtlasLoot's loot
-- modules. Nothing of AtlasLoot is copied or shipped: an AtlasLoot update shows up in Encore-DB without an Encore update.
-- Without AtlasLoot, Encore-DB uses its own data files where a local copy has them (they are not in releases).
--
-- What is used from AtlasLoot (its public tables): AtlasLoot.Loader:LoadModule(name, onLoaded) loads a loot module (they load
-- on demand, and wait for the end of combat); AtlasLoot.ItemDB:Get(module) is the module's table of contents and
-- ItemDB:GetModuleList(module) their order. A content has :GetName(true), :GetContentType(), :GetNameForItemTable(i, true) and
-- .items, a list of pages (bosses) with one list per difficulty ([difficulty] = { { slot, itemID }, ... }).
-- AtlasLoot.Data.Profession / .Recipe give a craft's reagents and skill levels, AtlasLoot.Data.ItemSet a set's pieces.
--
-- The tables below are filled in place (ns.Loot, its items, ns.Recipes): Window.lua and the views hold on to them.
local _, ns = ...
local Feed = {}
ns.AtlasLootData = Feed

local MODULES = {
    dungeons = "AtlasLootContinued_DungeonsAndRaids",
    crafting = "AtlasLootContinued_Crafting",
    factions = "AtlasLootContinued_Factions",
    pvp = "AtlasLootContinued_PvP",
    collections = "AtlasLootContinued_Collections",
}
local ORDER = { "dungeons", "crafting", "factions", "pvp", "collections" }

local GetItemInfo = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo

function Feed.Present()
    return C_AddOns and C_AddOns.DoesAddOnExist and C_AddOns.DoesAddOnExist("AtlasLootContinued") or false
end

-- AtlasLoot, once it is loaded and has its item database
local function atlasLoot()
    local AL = _G.AtlasLoot
    if type(AL) == "table" and type(AL.ItemDB) == "table" and type(AL.ItemDB.Get) == "function" then return AL end
end

local function L(AL, key)
    local loc = AL.Locales
    local ok, text = pcall(function() return loc and loc[key] end)
    return ok and text or key
end

-- The contents of a module that AtlasLoot itself lists for this game (WoW Forever has both the classic lists and its own)
local function contentsOf(AL, moduleName)
    local ok, data = pcall(AL.ItemDB.Get, AL.ItemDB, moduleName)
    if not ok or type(data) ~= "table" then return nil end
    local okList, list = pcall(AL.ItemDB.GetModuleList, AL.ItemDB, moduleName)
    if not okList or type(list) ~= "table" then return nil end
    local gv
    if data.GetAviableGameVersion then
        local okV, v = pcall(data.GetAviableGameVersion, data, AL.FOREVER_VERSION_NUM or AL.CURRENT_VERSION_NUM)
        gv = okV and v or nil
    end
    local out = {}
    for _, key in ipairs(list) do
        local c = data[key]
        if type(c) == "table" and type(c.items) == "table" and (gv == nil or c.gameVersion == gv or c.gameVersion == 0) then
            local okType, typeName = pcall(c.GetContentType, c)
            local okName, name = pcall(c.GetName, c, true)
            out[#out + 1] = { key = key, c = c, type = okType and typeName or "", name = okName and name or tostring(key) }
        end
    end
    return out, data
end

local function pageName(c, i, page)
    local ok, name = pcall(c.GetNameForItemTable, c, i, true)
    name = ok and name or page.name
    return type(name) == "string" and name or ("Page " .. i)
end

-- "Item", "Set", "Profession" or "Dummy": what the numbers in a list are
local function tableType(data, c, page, list)
    local idx = (type(list) == "table" and list.TableType) or page.TableType or c.items.TableType or c.TableType or 1
    local ok, t = pcall(data.GetItemTableType, data, idx)
    return ok and type(t) == "table" and t[1] or "Item"
end

-- { { list, side = "A" | "H" | nil }, ... }: every difficulty list of a page
local function listsOf(data, page)
    local out = {}
    local keys = {}
    for k, v in pairs(page) do
        if type(k) == "number" and (type(v) == "table" or type(v) == "number") then keys[#keys + 1] = k end
    end
    table.sort(keys)
    for _, k in ipairs(keys) do
        local list = page[k]
        if type(list) == "number" then list = page[list] end
        if type(list) == "table" then
            local side
            local ok, d = pcall(data.GetDifficultyData, data, k)
            local u = ok and type(d) == "table" and d.uniqueName
            if u == "alliance" then side = "A" elseif u == "horde" then side = "H" end
            out[#out + 1] = { list = list, side = side }
        end
    end
    return out
end

-- The number an entry stands for (an item, a set or a craft), or nil for headings, icons, links and the like
local function numberOf(e)
    local v = type(e) == "table" and e[2]
    if type(v) == "number" then return v > 0 and v or nil end
    if type(v) == "string" then return tonumber(v:match("^i?(%d+)$")) end
end
local function repMarker(e)
    local v = type(e) == "table" and e[2]
    if type(v) == "string" then
        local f, s = v:match("^f(%d+)rep(%d)$")
        if f then return tonumber(f), tonumber(s) end
    end
end

local function slug(text)
    return ((text or ""):lower():gsub("[^%w]+", "-"):gsub("^%-+", ""):gsub("%-+$", ""))
end

---------------------------------------------------------------------------
-- Builders
---------------------------------------------------------------------------
local seenItems -- every item ID the lists name, so their details can be asked for

local function addItem(items, id)
    if not items[id] then items[id] = {} end
    seenItems[id] = true
end

-- Dungeons & Raids -> ns.Loot.instances
local function buildInstances(AL, items)
    local contents, data = contentsOf(AL, MODULES.dungeons)
    if not contents then return nil end
    local raids = L(AL, "Raids")
    local out = {}
    for _, ct in ipairs(contents) do
        local c = ct.c
        local inst = {
            key = slug(ct.name), name = ct.name, kind = ct.type == raids and "raid" or "dungeon", open = true,
            foreverdb = c.InstanceID, bosses = {}, atlasloot = ct.key,
        }
        inst.size = inst.kind == "raid" and (c.MaxPlayers or 40) or 5
        local lr = c.LevelRange
        if type(lr) == "table" and lr[1] then inst.levels = { lr[2] or lr[1], lr[3] or lr[2] or lr[1] } end
        for i, page in ipairs(c.items) do
            if type(page) == "table" then
                local name = pageName(c, i, page)
                local boss = { name = name, items = {}, level = type(page.Level) == "number" and page.Level < 999 and page.Level or nil }
                local npc = page.npcID
                if type(npc) == "table" then npc = npc[1] end
                if type(npc) == "number" then boss.npc = npc end
                if page.specialType == "rare" then boss.rare = true end
                if page.ExtraList or name:find("Trash") or name == "Misc" then boss.trash = true end
                local seen = {}
                for _, l in ipairs(listsOf(data, page)) do
                    if tableType(data, c, page, l.list) == "Item" then
                        for _, e in ipairs(l.list) do
                            local id = numberOf(e)
                            if id and not seen[id] then
                                seen[id] = true
                                boss.items[#boss.items + 1] = id
                                addItem(items, id)
                            end
                        end
                    end
                end
                if #boss.items > 0 then inst.bosses[#inst.bosses + 1] = boss end
            end
        end
        -- raids and dungeons AtlasLoot has no loot for yet ("Coming soon") are left out
        if #inst.bosses > 0 then out[#out + 1] = inst end
    end
    return out
end

local STANDING_BY_LABEL
local function standingOf(AL, text)
    if not STANDING_BY_LABEL then
        STANDING_BY_LABEL = {}
        for n = 1, 8 do
            local label = _G["FACTION_STANDING_LABEL" .. n]
            if type(label) == "string" then STANDING_BY_LABEL[label] = n end
            STANDING_BY_LABEL["FACTION_STANDING_LABEL" .. n] = n
        end
        local en = { "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }
        for n, word in ipairs(en) do
            STANDING_BY_LABEL[word] = STANDING_BY_LABEL[word] or n
            local ok, loc = pcall(function() return AL.IngameLocales and AL.IngameLocales[word] end)
            if ok and type(loc) == "string" then STANDING_BY_LABEL[loc] = STANDING_BY_LABEL[loc] or n end
        end
    end
    if STANDING_BY_LABEL[text] then return STANDING_BY_LABEL[text] end
    if text == L(AL, "Quest Rewards") or text == "Quest Rewards" then return "q" end
end

local function factionName(AL, id)
    if not id then return nil end
    local ok, name = pcall(function() return AL:Faction_GetFactionName(id) end)
    if ok and type(name) == "string" and name ~= "" then return name end
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local d = C_Reputation.GetFactionDataByID(id)
        if d and d.name then return d.name end
    end
    if GetFactionInfoByID then return (GetFactionInfoByID(id)) end
end

-- Factions and PvP -> ns.Loot.vendors (a battleground's two sides become a vendor each); PvP class sets -> ItemSets
local function buildVendors(AL, items, sets)
    local out = {}
    local function vendorsOf(moduleName, kind)
        local contents, data = contentsOf(AL, moduleName)
        if not contents then return false end
        local bgType = L(AL, "Battlegrounds")
        for _, ct in ipairs(contents) do
            local c = ct.c
            local honor = kind == "pvp" and ct.type ~= bgType and not c.FactionID
            local bySide, order = {}, {}
            local function vendorFor(side, faction)
                local k = side or "both"
                if not bySide[k] then
                    local name = ct.name
                    if honor then
                        name = "Honor rewards: " .. ct.name:lower()
                    elseif faction and faction ~= c.FactionID then
                        name = factionName(AL, faction) or ct.name
                    end
                    bySide[k] = { kind = kind, name = name, faction = faction or c.FactionID, side = side, items = {}, seen = {} }
                    order[#order + 1] = k
                end
                return bySide[k]
            end
            for i, page in ipairs(c.items) do
                if type(page) == "table" then
                    local pname = pageName(c, i, page)
                    local pageStanding = standingOf(AL, pname)
                    for _, l in ipairs(listsOf(data, page)) do
                        local ttype = tableType(data, c, page, l.list)
                        if ttype == "Set" and kind == "pvp" then
                            local quality = (pname == L(AL, "Epic") or pname == "Epic") and "epic" or "rare"
                            sets.pvp[quality] = sets.pvp[quality] or {}
                            for _, e in ipairs(l.list) do
                                local id = numberOf(e)
                                if id then sets.pvp[quality][#sets.pvp[quality] + 1] = { id = id, side = l.side } end
                            end
                        elseif ttype == "Item" then
                            local standing, faction = pageStanding, nil
                            for _, e in ipairs(l.list) do
                                local f, s = repMarker(e)
                                if f then faction, standing = f, s end
                            end
                            local v = vendorFor(l.side, faction)
                            for _, e in ipairs(l.list) do
                                local id = numberOf(e)
                                local mark = id and (tostring(standing) .. ":" .. id)
                                if id and not v.seen[mark] then
                                    v.seen[mark] = true
                                    v.items[#v.items + 1] = { id, standing }
                                    addItem(items, id)
                                end
                            end
                        end
                    end
                end
            end
            for _, k in ipairs(order) do
                local v = bySide[k]
                v.seen = nil
                if #v.items > 0 then out[#out + 1] = v end
            end
        end
        return true
    end
    local a = vendorsOf(MODULES.factions, "faction")
    local b = vendorsOf(MODULES.pvp, "pvp")
    if not (a or b) then return nil end
    return out
end

-- Crafting -> ns.Recipes, by profession (English names, as the Crafting tab lists them)
local PROFESSIONS = {
    Alchemy = "Alchemy", Blacksmithing = "Blacksmithing", Enchanting = "Enchanting", Engineering = "Engineering",
    Leatherworking = "Leatherworking", Tailoring = "Tailoring", Herbalism = "Herbalism", Mining = "Mining",
    Skinning = "Skinning", Cooking = "Cooking", FirstAid = "First Aid", Fishing = "Fishing",
}
local function spellName(spell)
    if C_Spell and C_Spell.GetSpellName then
        local name = C_Spell.GetSpellName(spell)
        if name then return name end
    end
    if GetSpellInfo then
        local name = GetSpellInfo(spell)
        if name then return name end
    end
end

local function buildRecipes(AL, items)
    local contents, data = contentsOf(AL, MODULES.crafting)
    if not contents then return nil end
    local P, R = AL.Data and AL.Data.Profession, AL.Data and AL.Data.Recipe
    if not (P and P.GetProfessionData) then return nil end
    local out = {}
    for _, ct in ipairs(contents) do
        local prof = PROFESSIONS[(ct.key:gsub("Forever$", ""))]
        if prof then
            local list, seen = out[prof] or {}, {}
            out[prof] = list
            for _, page in ipairs(ct.c.items) do
                if type(page) == "table" then
                    for _, l in ipairs(listsOf(data, page)) do
                        -- in a "Profession" list the numbers are crafts; in an item list (herbs, leather) only recipes count
                        local crafts = tableType(data, ct.c, page, l.list) == "Profession"
                        for _, e in ipairs(l.list) do
                            local id = numberOf(e)
                            local spell, recipeItem
                            if id then
                                if crafts and P.GetProfessionData(id) then
                                    spell = id
                                elseif R and R.GetRecipeData then
                                    local rd = R.GetRecipeData(id)
                                    if type(rd) == "table" and type(rd[3]) == "number" and rd[3] > 0 then spell, recipeItem = rd[3], id end
                                end
                            end
                            local pd = spell and P.GetProfessionData(spell)
                            if pd and not seen[spell] then
                                seen[spell] = true
                                if not recipeItem and R and R.GetRecipeForSpell then
                                    local r = R.GetRecipeForSpell(spell)
                                    recipeItem = type(r) == "number" and r or nil
                                end
                                local made = pd[1]
                                -- AtlasLoot gives 0 where it does not know the colours: they are shown at the skill to learn it
                                local learn = pd[3] or 0
                                local low, high = pd[4] or 0, pd[5] or 0
                                if low <= 0 or high <= 0 then low, high = learn, learn end
                                local reagents = {}
                                for i, rid in ipairs(type(pd[6]) == "table" and pd[6] or {}) do
                                    reagents[#reagents + 1] = rid
                                    reagents[#reagents + 1] = (type(pd[7]) == "table" and pd[7][i]) or 1
                                end
                                local name = spellName(spell)
                                if not name and made then name = GetItemInfo(made) end
                                list[#list + 1] = {
                                    spell, name or ("Spell " .. spell), pd[3],
                                    low, math.floor((low + high) / 2), high,
                                    made, pd[8] or 1, reagents, recipeItem,
                                }
                                if made then addItem(items, made) end
                                if recipeItem then addItem(items, recipeItem) end
                            end
                        end
                    end
                end
            end
        end
    end
    return out
end

-- Collections -> ns.Collections, world drops (World Epics and World Blues), and raid and other item sets
local COLLECTION_KEYS = {
    MountsForever = "mounts", CompanionsForever = "companions", TabardsForever = "tabards", LegendarysForever = "legendaries",
}
local CLASS_BITS = {
    [1] = "Warrior", [2] = "Paladin", [4] = "Hunter", [8] = "Rogue", [16] = "Priest", [64] = "Shaman", [128] = "Mage",
    [256] = "Warlock", [1024] = "Druid",
}

local function buildCollections(AL, items, sets)
    local contents, data = contentsOf(AL, MODULES.collections)
    if not contents then return nil end
    local setsType, colType = L(AL, "Sets"), L(AL, "Collections")
    local cols, world = {}, {}
    for _, ct in ipairs(contents) do
        local c = ct.c
        if ct.type == colType then
            local worldQuality = ct.key:find("^WorldEpics") and 4 or ct.key:find("^WorldBlues") and 3 or nil
            local col = { key = COLLECTION_KEYS[ct.key] or slug(ct.name), text = ct.name, groups = {} }
            local seen = {}
            for i, page in ipairs(c.items) do
                if type(page) == "table" then
                    local pname = pageName(c, i, page)
                    local group = { text = pname, items = {} }
                    for _, l in ipairs(listsOf(data, page)) do
                        if tableType(data, c, page, l.list) == "Item" then
                            for _, e in ipairs(l.list) do
                                local id = numberOf(e)
                                if id and not seen[id] then
                                    seen[id] = true
                                    addItem(items, id)
                                    if worldQuality then
                                        world[#world + 1] = id
                                        items[id][2] = items[id][2] or worldQuality
                                    else
                                        group.items[#group.items + 1] = { id, pname }
                                    end
                                end
                            end
                        end
                    end
                    if #group.items > 0 then col.groups[#col.groups + 1] = group end
                end
            end
            if #col.groups > 0 then cols[#cols + 1] = col end
        elseif ct.type == setsType then
            local other = ct.key:find("^Misc") ~= nil
            for i, page in ipairs(c.items) do
                if type(page) == "table" then
                    local pname = pageName(c, i, page)
                    local group = other and sets.other or { text = pname:gsub(" Sets$", ""), cat = "raid", sets = {} }
                    if not other then group.raid = group.text; sets.raid[#sets.raid + 1] = group end
                    for _, l in ipairs(listsOf(data, page)) do
                        for _, e in ipairs(l.list) do
                            local id = numberOf(e)
                            if id then group.sets[#group.sets + 1] = { id = id } end
                        end
                    end
                end
            end
        end
    end
    return cols, world
end

-- { id, side } from the set lists -> Encore's set entries (pieces, name and class from AtlasLoot's set data)
local function finishSets(AL, items, sets)
    local S = AL.Data and AL.Data.ItemSet
    if not (S and S.GetSetItems) then return {} end
    local function convert(list)
        local out, seen = {}, {}
        for _, ref in ipairs(list) do
            local pieces = S.GetSetItems(ref.id)
            if type(pieces) == "table" and #pieces > 0 and not seen[ref.id] then
                seen[ref.id] = true
                local copy = {}
                for i, id in ipairs(pieces) do copy[i] = id; addItem(items, id) end
                local okName, name = pcall(S.GetSetName, ref.id)
                local bits = S.GetSetClassBits and S.GetSetClassBits(ref.id)
                out[#out + 1] = {
                    id = ref.id, name = okName and name or ("Set " .. ref.id), class = CLASS_BITS[bits or 0], side = ref.side,
                    pieces = copy,
                }
            end
        end
        return out
    end
    local groups = {}
    for _, g in ipairs(sets.raid) do
        g.sets = convert(g.sets)
        if #g.sets > 0 then groups[#groups + 1] = g end
    end
    for _, q in ipairs({ "epic", "rare" }) do
        if sets.pvp[q] then
            local g = { text = "PvP sets (" .. q .. ")", cat = "pvp", sets = convert(sets.pvp[q]) }
            if #g.sets > 0 then groups[#groups + 1] = g end
        end
    end
    sets.other.sets = convert(sets.other.sets)
    if #sets.other.sets > 0 then groups[#groups + 1] = sets.other end
    return groups
end

---------------------------------------------------------------------------
-- Building and loading
---------------------------------------------------------------------------
local function replaceInPlace(t, new)
    for k in pairs(t) do t[k] = nil end
    for k, v in pairs(new) do t[k] = v end
end

-- Ask the game for every listed item a few at a time, so names, levels and qualities are there for search and filters
local askQueue, asking = {}, false
local function askItems()
    if asking or not (C_Item and C_Item.RequestLoadItemDataByID and C_Timer) then return end
    asking = true
    local function step()
        local n = 0
        while askQueue[1] and n < 200 do
            pcall(C_Item.RequestLoadItemDataByID, table.remove(askQueue))
            n = n + 1
        end
        if askQueue[1] then C_Timer.After(0.1, step) else
            asking = false
            -- names have arrived: search and the level bands are worked out again
            C_Timer.After(2, function() if ns.UI and ns.UI.dataChanged then ns.UI.dataChanged() end end)
        end
    end
    step()
end

Feed.state = "none" -- none | loading | ready
function Feed.Build()
    local AL = atlasLoot()
    if not AL then return false end
    local Loot = ns.Loot
    local items = Loot.items
    seenItems = {}
    local sets = { raid = {}, pvp = {}, other = { text = "Other sets", cat = "other", sets = {} } }
    local instances = buildInstances(AL, items)
    local vendors = buildVendors(AL, items, sets)
    local recipes = buildRecipes(AL, items)
    local cols, world = buildCollections(AL, items, sets)
    local any = false
    if instances then Loot.allInstances, Loot.instances, any = nil, instances, true end
    if vendors then Loot.vendors, any = vendors, true end
    if recipes then replaceInPlace(ns.Recipes, recipes); any = true end
    if cols then ns.Collections, Loot.world, any = cols, world, true end
    if vendors or cols then ns.ItemSets = finishSets(AL, items, sets) end
    if not any then return false end
    Feed.state = "ready"
    if ns.DB then
        ns.DB.Credit = "Loot lists from AtlasLoot Continued (your AtlasLoot addon)"
        ns.DB.CreditMore = "Read live from the installed AtlasLoot, so its updates show here without an Encore update."
    end
    for id in pairs(seenItems) do
        if not GetItemInfo(id) then askQueue[#askQueue + 1] = id end
    end
    seenItems = nil
    askItems()
    return true
end

-- Loads AtlasLoot's loot modules (at once, or after combat) and builds the lists from them.
local pending = {}
local rebuildQueued = false
local function rebuildSoon()
    if rebuildQueued then return end
    rebuildQueued = true
    local function go()
        rebuildQueued = false
        if Feed.Build() and ns.UI and ns.UI.dataChanged then ns.UI.dataChanged() end
    end
    if C_Timer then C_Timer.After(0, go) else go() end
end

function Feed.Load()
    local AL = atlasLoot()
    if not (AL and AL.Loader and AL.Loader.LoadModule) then return false end
    Feed.state = "loading"
    local waiting = false
    for _, k in ipairs(ORDER) do
        local name = MODULES[k]
        local okLoaded, loaded = pcall(AL.Loader.IsModuleLoaded, AL.Loader, name)
        loaded = okLoaded and loaded
        if not loaded then
            pending[name] = true
            local ok, result = pcall(AL.Loader.LoadModule, AL.Loader, name, function()
                pending[name] = nil
                rebuildSoon()
            end)
            if ok and result == "InCombat" then waiting = true
            elseif not ok or type(result) == "string" then pending[name] = nil end -- missing or turned off
        end
    end
    if Feed.Build() then
        if waiting or next(pending) then Feed.state = "loading" end
        return true
    end
    return false
end

-- Encore-DB loads when it is first opened: AtlasLoot's lists are read then.
Feed.Load()
