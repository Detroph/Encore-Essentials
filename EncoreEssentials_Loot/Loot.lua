-- Encore-Loot: the dungeon journal of Encore Essentials. Boss loot with drop chances, dungeon quests (yellow when in
-- your quest log, green when done), recipes by profession and the game's item categories, item sets, PvP and
-- reputation rewards, and a search over all of it.
-- Its database (Data\*.lua) is built by tools/loot-db/build.py from UnifiedGameData, completed with Encore-DB's drop
-- chances, boss order and levels, set pieces and recipe sources. Boss portraits by Exehn (Dungeon Journal).
-- This file: the module and the questions the views ask (item details, sources, quest progress, professions).
local _, ns = ...
local Encore = _G.EncoreEssentials
local Loot = Encore:RegisterModule("Loot", {})
ns.Loot = Loot
Loot.ns = ns

local GetItemInfo = C_Item and C_Item.GetItemInfo
local GetItemInfoInstant = C_Item and C_Item.GetItemInfoInstant
local RequestItem = C_Item and C_Item.RequestLoadItemDataByID

Loot.PORTRAITS = "Interface\\AddOns\\EncoreEssentials_Loot\\Media\\Portraits\\"
Loot.ICON = "Interface\\AddOns\\EncoreEssentials\\Media\\encore-db-icon"
Loot.SLASH = "/encore loot"

-- Saved window settings (size, place, tab, picks and the cog's options).
function Loot:Settings()
    local s = Encore.db.settings
    if type(s.lootWindow) ~= "table" then s.lootWindow = {} end
    return s.lootWindow
end

-- The options in the cog menu: nil means the default.
local DEFAULTS = { autoDungeon = true, questColours = true, hideKnown = false, hideDone = false, prices = true }
function Loot:Opt(key)
    local v = self:Settings()[key]
    if v == nil then return DEFAULTS[key] end
    return v
end
function Loot:SetOpt(key, value) self:Settings()[key] = value end

---------------------------------------------------------------------------
-- Items: the database's details, then the game's own once it has them
---------------------------------------------------------------------------
Loot.QUALITY = {
    [0] = { 0.62, 0.62, 0.62 }, [1] = { 1, 1, 1 }, [2] = { 0.12, 1, 0 }, [3] = { 0, 0.44, 0.87 },
    [4] = { 0.64, 0.21, 0.93 }, [5] = { 1, 0.5, 0 }, [6] = { 0.9, 0.8, 0.5 }, [7] = { 0, 0.8, 1 },
}

local waiting, redrawSoon = {}, false
function Loot:OnItemInfo()
    if redrawSoon then return end
    redrawSoon = true
    C_Timer.After(0.3, function()
        redrawSoon = false
        if Loot.Redraw then Loot:Redraw(true) end
    end)
end

-- { id, name, quality, icon, slot, ilvl, req, bop, link, src } for an item; name may be nil until the game sends it.
local cache = {}
function Loot.Item(id)
    local c = cache[id]
    if c and c.link then return c end
    local d = ns.Items[id] or {}
    c = c or { id = id, src = d.src, bop = d.bop }
    c.name, c.quality, c.slot, c.ilvl, c.req = c.name or d.name, c.quality or d.q, c.slot or d.slot, c.ilvl or d.ilvl, c.req or d.req
    if not c.icon then
        if GetItemInfoInstant then
            local _, _, _, _, icon = GetItemInfoInstant(id)
            c.icon = icon
        end
        if not c.icon and d.icon then c.icon = "Interface\\Icons\\" .. d.icon end
    end
    if GetItemInfo then
        local name, link, quality, ilvl, req, _, subType, _, equipLoc, icon = GetItemInfo(id)
        if name then
            c.name, c.link, c.quality, c.icon = name, link, quality or c.quality, icon or c.icon
            if ilvl and ilvl > 0 then c.ilvl = ilvl end
            if req and req > 0 then c.req = req end
            if not c.slot then
                local slot = equipLoc and equipLoc ~= "" and _G[equipLoc]
                c.slot = slot and subType and subType ~= "" and (slot .. ", " .. subType) or slot or subType
            end
        elseif not waiting[id] and RequestItem then
            waiting[id] = true
            RequestItem(id)
        end
    end
    cache[id] = c
    return c
end

function Loot.ItemName(id)
    local it = Loot.Item(id)
    return it.name or ("Item " .. id)
end

function Loot.QualityColour(q) return Loot.QUALITY[q or 1] or Loot.QUALITY[1] end

-- Tooltip for an item, with where it comes from under the game's own lines.
function Loot.ItemTooltip(id, tip)
    tip = tip or GameTooltip
    tip:SetItemByID(id)
    local first = true
    for _, s in ipairs(Loot.Sources(id)) do
        if first then tip:AddLine(" "); first = false end
        tip:AddDoubleLine(s.label, s.text, 0.85, 0.69, 0.47, 1, 1, 1)
    end
end

-- Shift-click links the item in chat, Ctrl-click tries it on.
function Loot.ItemClick(id, button)
    local it = Loot.Item(id)
    local link = it.link or (C_Item and C_Item.GetItemInfo and select(2, C_Item.GetItemInfo(id)))
    if not link then return false end
    if IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then ChatEdit_InsertLink(link) return true end
    if IsModifiedClick and IsModifiedClick("DRESSUP") and DressUpItemLink then DressUpItemLink(link) return true end
    return false
end

-- Recipe items and patterns: shown apart from gear (the Everything / Gear / Recipes buttons).
function Loot.IsRecipe(id)
    local d = ns.Items[id]
    if d and d.src then
        for _, s in ipairs(d.src) do if s[1] == "recipe" then return true end end
    end
    if GetItemInfoInstant then
        local _, _, _, _, _, classID = GetItemInfoInstant(id)
        return classID == 9
    end
    return false
end

---------------------------------------------------------------------------
-- Auction prices from Encore-Stonks, when it is on
---------------------------------------------------------------------------
local prices = {}
function Loot.Price(id)
    if not Loot:Opt("prices") then return nil end
    local p = prices[id]
    if p == nil then
        p = false
        local stonks = Encore.modules.Stonks
        if stonks and stonks.ItemStats then
            local ok, st = pcall(stonks.ItemStats, stonks, tostring(id))
            if ok and type(st) == "table" then p = st.avg7 or st.avg3 or st.avg14 or false end
        end
        prices[id] = p
    end
    return p or nil
end
Encore:On("STONKS_DATA", function() wipe(prices) end)

---------------------------------------------------------------------------
-- Where an item comes from: { kind, label, text, dungeon, boss, quest, spell, chance } per source
---------------------------------------------------------------------------
local STANDING = { "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }

local function chanceText(c) return c and (c >= 10 and ("%d%%"):format(c + 0.5) or ("%.1f%%"):format(c)) or nil end
Loot.ChanceText = chanceText

function Loot.Sources(id)
    local out = {}
    local d = ns.Items[id]
    for _, s in ipairs(d and d.src or {}) do
        local k = s[1]
        if k == "boss" then
            local where = (s[3] and (s[3] .. ", ") or "") .. s[2]
            out[#out + 1] = { kind = "boss", label = s[3] and "Boss drop" or "Dungeon drop", text = where
                .. (s[4] and ("  " .. chanceText(s[4])) or ""), dungeon = s[2], boss = s[3], chance = s[4] }
        elseif k == "dquest" then
            out[#out + 1] = { kind = "quest", label = "Quest reward", text = s[3] .. ", " .. s[2], dungeon = s[2] }
        elseif k == "quest" then
            local q = ns.Quests[s[2]]
            out[#out + 1] = { kind = "quest", label = s[3] and "Quest reward (choice)" or "Quest reward",
                text = q and (q.name .. (q.dungeon and (", " .. q.dungeon) or "")) or ("Quest " .. s[2]), quest = s[2],
                dungeon = q and q.dungeon }
        elseif k == "craft" then
            local r = ns.Recipes[s[2]]
            out[#out + 1] = { kind = "craft", label = "Crafted", text = r and (ns.Professions[r.prof] or "") or "",
                spell = s[2] }
        elseif k == "recipe" then
            local r = ns.Recipes[s[2]]
            out[#out + 1] = { kind = "recipe", label = "Teaches", text = r and ((r.name or "") .. " ("
                .. (ns.Professions[r.prof] or "") .. (r.skill and (" " .. r.skill) or "") .. ")") or "", spell = s[2] }
        elseif k == "faction" then
            out[#out + 1] = { kind = "faction", label = "Reputation", text = s[2] .. (s[3] and (", " .. s[3]) or ""),
                group = s[2] }
        elseif k == "pvp" then
            out[#out + 1] = { kind = "pvp", label = "PvP", text = s[2], group = s[2] }
        elseif k == "collection" then
            out[#out + 1] = { kind = "collection", label = "Collection", text = s[2], group = s[2] }
        elseif k == "event" then
            out[#out + 1] = { kind = "event", label = "World event", text = s[2] .. " (not in Forever yet)" }
        elseif k == "raid" then
            out[#out + 1] = { kind = "raid", label = "Raid drop", text = s[2] .. " (raids not open yet)" }
        elseif k == "profession" then
            out[#out + 1] = { kind = "profession", label = "Profession", text = (s[2] or "") .. (s[3] and (", " .. s[3]) or "") }
        elseif k == "set" then
            local st = ns.Sets[s[2]]
            out[#out + 1] = { kind = "set", label = "Item set", text = st and st.name or "", set = s[2] }
        end
    end
    return out
end
Loot.STANDING = STANDING

---------------------------------------------------------------------------
-- Dungeons
---------------------------------------------------------------------------
local byName
function Loot.Dungeon(name)
    if not byName then
        byName = {}
        for i, d in ipairs(ns.Dungeons) do d.index = i; byName[d.name] = d end
    end
    return byName[name]
end

local function flat(s) return (s or ""):lower():gsub("^the ", ""):gsub("[^%a]", "") end

-- The dungeon you are in, if Encore-Loot has it (wings: the first wing whose bosses match the sub-zone is not
-- known, so the dungeon's first wing).
function Loot.CurrentDungeon()
    local name, kind = GetInstanceInfo()
    if kind ~= "party" and kind ~= "raid" then return nil end
    local want = flat(name)
    for _, d in ipairs(ns.Dungeons) do
        local f = flat(d.name:gsub(":.*$", ""))
        if f == want or flat(d.name) == want then return d end
    end
    return nil
end

function Loot.BossLevelText(b)
    if b.other then return "Drops with no boss named" end
    local parts = {}
    if b.level then parts[#parts + 1] = "Level " .. b.level .. (b.rare and " rare" or " boss") end
    if b.trash then parts[#parts + 1] = "Trash mobs" end
    return table.concat(parts, " · ")
end

---------------------------------------------------------------------------
-- Quests: done, in your quest log (with progress), or not taken
---------------------------------------------------------------------------
function Loot.QuestState(id)
    if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(id) then return "done" end
    local inLog = C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(id)
    if inLog then
        local parts, finished = {}, true
        local objs = C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(id)
        for _, o in ipairs(objs or {}) do
            if o.text and o.text ~= "" then parts[#parts + 1] = o.text end
            if not o.finished then finished = false end
        end
        return "log", table.concat(parts, ", "), finished and #parts > 0
    end
    return nil
end

-- A quest's rewards: the database's, filled in with what the game showed you at the quest giver or in your quest
-- log (the core addon notes it, EncoreEssentials/QuestRewards.lua). { xp, money, rewards = { itemID, ... }, choice }
function Loot.QuestRewards(id)
    local q = ns.Quests[id] or {}
    local QR = Encore.QuestRewards
    local seen = QR and QR.All and QR:All()[id]
    if type(seen) ~= "table" then seen = nil end
    local out = { xp = q.xp, rewards = q.rewards, choice = q.choice }
    if seen then
        out.xp = out.xp or seen.xp
        -- Money: the database writes it into rewardText ("55s"); otherwise the amount the game showed.
        if seen.money and not (q.rewardText and q.rewardText:find("%d[gsc]")) then out.money = seen.money end
        if not out.rewards and (seen.rewards or seen.choice) then
            local list = {}
            for _, part in ipairs({ seen.rewards or {}, seen.choice or {} }) do
                for _, r in ipairs(part) do list[#list + 1] = type(r) == "table" and r[1] or r end
            end
            out.rewards, out.choice = list, seen.choice ~= nil
        end
    end
    return out
end

-- Group members' quests come from Questie, when it is installed: Questie players in your group send each other
-- their quest logs with each objective's progress (addon messages, prefix "questie"), and Questie keeps what it
-- received in QuestieComms.remoteQuestLogs[questID][player] = { { fulfilled, required, finished }, ... }.
-- Encore only reads that table; it sends nothing itself.
local function questieComms()
    local QL = _G.QuestieLoader
    local mods = type(QL) == "table" and rawget(QL, "_modules")
    local comms = type(mods) == "table" and mods.QuestieComms
    return type(comms) == "table" and type(comms.remoteQuestLogs) == "table" and comms or nil
end

local function shortName(name)
    return (Ambiguate and Ambiguate(name, "short")) or (name:gsub("%-.*$", ""))
end

-- Group members with Questie who have this quest: { { name, have, need, done }, ... } sorted by name, where have
-- and need add up every objective (Questie sends counts per objective).
function Loot.GroupHolders(id)
    local out = {}
    local comms = questieComms()
    local logs = comms and comms.remoteQuestLogs[id]
    if type(logs) ~= "table" then return out end
    for name, objectives in pairs(logs) do
        if type(name) == "string" then
            local have, need, done = 0, 0, true
            for _, o in pairs(type(objectives) == "table" and objectives or {}) do
                if type(o) == "table" then
                    local f, r = tonumber(o.fulfilled) or 0, tonumber(o.required) or 0
                    have, need = have + math.min(f, r), need + r
                    if not (o.finished or (r > 0 and f >= r)) then done = false end
                end
            end
            out[#out + 1] = { name = shortName(name), have = have, need = need, done = done }
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- Draw the quest cards again when Questie takes in a group member's progress (it schedules its party map update).
local hookedQuestie = false
function Loot.HookQuestie()
    if hookedQuestie then return end
    local QL = _G.QuestieLoader
    local mods = type(QL) == "table" and rawget(QL, "_modules")
    local party = type(mods) == "table" and mods.QuestiePartyObjectives
    if type(party) == "table" and type(party.ScheduleUpdate) == "function" then
        hookedQuestie = true
        hooksecurefunc(party, "ScheduleUpdate", function() if Loot.Redraw then Loot:Redraw() end end)
    end
end

function Loot.PlayerSide()
    local f = UnitFactionGroup("player")
    return f == "Alliance" and "A" or f == "Horde" and "H" or nil
end

-- A dungeon's quests for your side.
function Loot.DungeonQuests(d)
    local side, out = Loot.PlayerSide(), {}
    for _, id in ipairs(d.quests or {}) do
        local q = ns.Quests[id]
        if q and (not q.side or not side or q.side == side) then out[#out + 1] = id end
    end
    return out
end

---------------------------------------------------------------------------
-- Professions: your skill in each, and the recipes you know
---------------------------------------------------------------------------
-- English profession names by the client's names (the profession spells).
local SPELLS = { Alchemy = 2259, Blacksmithing = 2018, Enchanting = 7411, Engineering = 4036, Herbalism = 2366,
    Leatherworking = 2108, Mining = 2575, Skinning = 8613, Tailoring = 3908, Cooking = 2550, ["First Aid"] = 3273,
    Fishing = 7620, Jewelcrafting = 25229, Inscription = 45357 }
local english
local function englishName(name)
    if not name then return nil end
    if SPELLS[name] then return name end
    if not english then
        english = {}
        local get = (C_Spell and C_Spell.GetSpellName) or function(id) return (GetSpellInfo and GetSpellInfo(id)) end
        for en, id in pairs(SPELLS) do
            local n = get(id)
            if n then english[n] = en end
        end
    end
    return english[name]
end

-- { [English name] = { skill, max } } for your professions.
function Loot.MySkills()
    local out = {}
    if GetProfessions and GetProfessionInfo then
        for _, i in ipairs({ GetProfessions() }) do
            if i then
                local name, _, skill, max = GetProfessionInfo(i)
                local en = englishName(name)
                if en then out[en] = { skill = skill or 0, max = max or 0 } end
            end
        end
    end
    if next(out) == nil and GetNumSkillLines and GetSkillLineInfo then
        for i = 1, GetNumSkillLines() do
            local name, header, _, skill, _, _, max = GetSkillLineInfo(i)
            local en = not header and englishName(name)
            if en then out[en] = { skill = skill or 0, max = max or 0 } end
        end
    end
    return out
end

-- Recipes seen in your profession windows (per character), for clients where IsPlayerSpell doesn't know them.
local function charKey()
    return (Encore.FullName and Encore.FullName("player") or UnitName("player") or "?") .. "-" .. (GetRealmName() or "")
end
local function knownTable()
    local s = Loot:Settings()
    if type(s.known) ~= "table" then s.known = {} end
    local k = charKey()
    if type(s.known[k]) ~= "table" then s.known[k] = {} end
    return s.known[k]
end

function Loot.Knows(spell)
    if IsPlayerSpell and IsPlayerSpell(spell) then return true end
    return knownTable()[spell] == true
end

local function noteKnownRecipes()
    local T = C_TradeSkillUI
    if not (T and T.GetAllRecipeIDs and T.GetRecipeInfo) then return end
    local ok, ids = pcall(T.GetAllRecipeIDs)
    if not ok or type(ids) ~= "table" then return end
    local known = knownTable()
    for _, id in ipairs(ids) do
        local info = T.GetRecipeInfo(id)
        if info and info.learned then known[id] = true end
    end
end

-- Skill colour of a recipe at your skill: red (can't learn yet), orange, yellow, green, grey.
Loot.SKILL_COLOURS = {
    red = { 1, 0.3, 0.25 }, orange = { 1, 0.5, 0.25 }, yellow = { 1, 1, 0 }, green = { 0.25, 0.75, 0.25 }, grey = { 0.5, 0.5, 0.5 },
}
function Loot.RecipeColour(r, skill)
    if not skill then return nil end
    if r.skill and skill < r.skill then return "red" end
    if r.yellow and skill < r.yellow then return "orange" end
    if r.green and skill < r.green then return "yellow" end
    if r.grey and skill < r.grey then return "green" end
    return "grey"
end

-- The game's category of a recipe: { class, subclass, slot } of the item it makes (as the auction house sorts
-- them); enchants by the slot in their name.
local catCache = {}
function Loot.RecipeCategory(spell)
    local c = catCache[spell]
    if c then return c[1], c[2], c[3] end
    local r = ns.Recipes[spell]
    local a, b, s
    if r and r.makes and GetItemInfoInstant then
        local _, itemType, subType, equipLoc, _, classID = GetItemInfoInstant(r.makes)
        if itemType then
            a = itemType
            if classID == 4 or classID == 2 then
                b = subType
                if classID == 4 and equipLoc and equipLoc ~= "" then s = _G[equipLoc] end
            elseif subType and subType ~= itemType then
                b = subType
            end
        end
    end
    if not a and r then
        local slot = r.name and r.name:match("^Enchant ([^%-]+) %-")
        if slot then a, b = "Enchants", strtrim(slot) else a = "Other" end
    end
    a = a or "Other"
    catCache[spell] = { a, b, s }
    return a, b, s
end

-- Where you learn a recipe: { kind, label, text, where } per place. kind: trainer, boss, drop, rep, vendor, quest, none.
Loot.SOURCE_KINDS = {
    { "trainer", "Trainer" }, { "boss", "Boss drop" }, { "drop", "Mob drop" }, { "rep", "Reputation" },
    { "vendor", "Vendor" }, { "quest", "Quest" }, { "none", "Not known yet" },
}
local mapName = {}
local function zone(map)
    if not map then return nil end
    if mapName[map] == nil then
        local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
        mapName[map] = info and info.name or false
    end
    return mapName[map] or nil
end

function Loot.RecipeSources(spell)
    local r = ns.Recipes[spell]
    local out = {}
    if not r then return out end
    local prof = ns.Professions[r.prof] or ""
    if not r.item then
        out[1] = { kind = "trainer", label = "Trainer", text = prof .. " trainer", where = "Any city trainer" }
        return out
    end
    local side = Loot.PlayerSide()
    for _, s in ipairs(r.src or {}) do
        if not s.side or not side or s.side == side then
            local where = s.where or zone(s.map)
            if s.x and s.y and where then where = ("%s (%.0f, %.0f)"):format(where, s.x, s.y) end
            if s.t == "vendor" then
                out[#out + 1] = { kind = "vendor", label = "Vendor", text = s.name, where = where, price = s.price }
            elseif s.t == "reputation" then
                out[#out + 1] = { kind = "rep", label = "Reputation", text = s.name,
                    where = s.standing and STANDING[s.standing] or where }
            elseif s.t == "quest" then
                out[#out + 1] = { kind = "quest", label = "Quest", text = s.name, where = where }
            elseif s.t == "drop" or s.t == "seen" then
                out[#out + 1] = { kind = "drop", label = "Mob drop", text = s.name, where = where }
            end
        end
    end
    for _, s in ipairs(Loot.Sources(r.item)) do
        if s.kind == "boss" then
            local trash = not s.boss or s.boss:lower():find("trash")
            out[#out + 1] = { kind = trash and "drop" or "boss", label = trash and "Mob drop" or "Boss drop",
                text = s.boss or "Trash mobs", where = s.dungeon }
        elseif s.kind == "quest" then
            out[#out + 1] = { kind = "quest", label = "Quest", text = s.text }
        elseif s.kind == "faction" then
            out[#out + 1] = { kind = "rep", label = "Reputation", text = s.group, where = s.text:match(", (.+)$") }
        elseif s.kind == "pvp" then
            out[#out + 1] = { kind = "vendor", label = "PvP vendor", text = s.text }
        end
    end
    if #out == 0 then out[1] = { kind = "none", label = "Not known yet", text = "", where = "No source in the data yet" } end
    for _, e in ipairs(out) do e.text = e.text or "" end
    return out
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
pcall(Loot.HookQuestie)

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, id)
    if event == "GET_ITEM_INFO_RECEIVED" then
        if id and waiting[id] then
            waiting[id] = nil
            cache[id] = nil
            Loot:OnItemInfo()
        end
    elseif event == "TRADE_SKILL_LIST_UPDATE" or event == "TRADE_SKILL_SHOW" then
        pcall(noteKnownRecipes)
    elseif Loot.Redraw then
        Loot:Redraw()
    end
end)
for _, e in ipairs({ "GET_ITEM_INFO_RECEIVED", "QUEST_LOG_UPDATE", "QUEST_TURNED_IN", "SKILL_LINES_CHANGED",
    "LEARNED_SPELL_IN_TAB", "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE" }) do
    pcall(events.RegisterEvent, events, e)
end
