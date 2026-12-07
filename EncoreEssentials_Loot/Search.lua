-- Encore-Loot, Search all: one search over items, dungeons and bosses, recipes and quests. Type in the box on the
-- left; the kinds of results are listed under it with their counts. Click a result to open it in its tab
-- (an item opens on the boss that drops it); Shift-click an item to link it.
local _, ns = ...
local Encore = _G.EncoreEssentials
local UI = Encore.UI
local Loot, W = ns.Loot, ns.W

local V = { key = "search", name = "Search all" }
Loot.views.search = V

local MAX = 400
local list, main, title, info, grid
local KINDS = { { "all", "Everything" }, { "items", "Items" }, { "bosses", "Dungeons and bosses" }, { "recipes", "Recipes" }, { "quests", "Quests" } }

local SPEC = {
    nameTitle = "Name", nameKey = "name", min = 5000,
    cols = { { title = "Kind", width = 110, key = "kind" }, { title = "Level", width = 50, key = "level", right = true },
        { title = "From", width = 330, key = "from" } },
    empty = "Type at least two letters in the box on the left.",
}

local function S()
    local s = Loot:Settings()
    s.searchKind = s.searchKind or "all"
    return s
end

local function search(q)
    local out = { items = {}, bosses = {}, recipes = {}, quests = {} }
    if #q < 2 then return out end
    for id in pairs(ns.Items) do
        if #out.items >= MAX then break end
        local it = Loot.Item(id)
        if it.name and it.name:lower():find(q, 1, true) then
            local src = Loot.Sources(id)[1]
            out.items[#out.items + 1] = {
                icon = it.icon, name = it.name, nameColour = Loot.QualityColour(it.quality), sub = it.slot,
                cells = { { "Item", UI.DIM }, { it.req and tostring(it.req) or "" }, { src and (src.label .. ": " .. src.text) or "", UI.DIM } },
                sortValues = { name = it.name, kind = "Item", level = it.req, from = src and src.text },
                tooltip = function(tip) Loot.ItemTooltip(id, tip) end,
                onClick = function(button) if not Loot.ItemClick(id, button) then Loot:ShowItem(id) end end,
            }
        end
    end
    for _, d in ipairs(ns.Dungeons) do
        if d.name:lower():find(q, 1, true) then
            out.bosses[#out.bosses + 1] = {
                icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01", name = d.name, sub = d.location,
                cells = { { "Dungeon", UI.DIM }, { d.levels or "" }, { #d.bosses .. " bosses", UI.DIM } },
                sortValues = { name = d.name, kind = "Dungeon", level = tonumber((d.levels or ""):match("%d+")) },
                onClick = function() Loot:Show("dungeons"); Loot.views.dungeons:Pick(d.name) end,
            }
        end
        for bi, b in ipairs(d.bosses) do
            if not b.other and b.name:lower():find(q, 1, true) then
                out.bosses[#out.bosses + 1] = {
                    icon = b.portrait and b.npc and (Loot.PORTRAITS .. b.npc) or "Interface\\Icons\\INV_Misc_Head_Dragon_Bronze",
                    name = b.name, sub = Loot.BossLevelText(b),
                    cells = { { "Boss", UI.DIM }, { b.level and tostring(b.level) or "" }, { d.name .. "  ·  " .. #b.loot .. " drops", UI.DIM } },
                    sortValues = { name = b.name, kind = "Boss", level = b.level, from = d.name },
                    onClick = function() Loot:Show("dungeons"); Loot.views.dungeons:Pick(d.name, bi) end,
                }
            end
        end
    end
    for spell, r in pairs(ns.Recipes) do
        if #out.recipes >= MAX then break end
        if not r.old and r.name and r.name:lower():find(q, 1, true) then
            local prof = ns.Professions[r.prof] or ""
            local it = r.makes and Loot.Item(r.makes)
            local src = Loot.RecipeSources(spell)[1]
            out.recipes[#out.recipes + 1] = {
                icon = it and it.icon or 136243, name = r.name, nameColour = it and Loot.QualityColour(it.quality) or nil,
                sub = prof .. (r.skill and (" " .. r.skill) or ""),
                cells = { { "Recipe", UI.DIM }, { r.skill and tostring(r.skill) or "" }, { src.label .. (src.text ~= "" and (": " .. src.text) or ""), UI.DIM } },
                sortValues = { name = r.name, kind = "Recipe", level = r.skill, from = src.label },
                tooltip = r.makes and function(tip) Loot.ItemTooltip(r.makes, tip) end or nil,
                onClick = function(button)
                    if r.makes and Loot.ItemClick(r.makes, button) then return end
                    local s = Loot:Settings()
                    s.prof, s.cat = prof, ""
                    Loot:Show("crafting")
                end,
            }
        end
    end
    for id, quest in pairs(ns.Quests) do
        if quest.name:lower():find(q, 1, true) then
            local state = Loot.QuestState(id)
            out.quests[#out.quests + 1] = {
                icon = "Interface\\GossipFrame\\AvailableQuestIcon", name = quest.name,
                nameColour = state == "done" and { 0.25, 0.84, 0.25 } or state == "log" and { 1, 0.87, 0.16 } or nil,
                sub = quest.objective,
                cells = { { "Quest", UI.DIM }, { quest.level and tostring(quest.level) or "" }, { quest.dungeon or "", UI.DIM } },
                sortValues = { name = quest.name, kind = "Quest", level = quest.level, from = quest.dungeon },
                onClick = function()
                    if not quest.dungeon then return end
                    local s = Loot:Settings()
                    s.page = "quests"
                    Loot:Show("dungeons")
                    Loot.views.dungeons:Pick(quest.dungeon)
                end,
            }
        end
    end
    return out
end

function V:Refresh()
    local s, q = S(), list:Query()
    local res = search(q)
    local counts = { items = #res.items, bosses = #res.bosses, recipes = #res.recipes, quests = #res.quests }
    counts.all = counts.items + counts.bosses + counts.recipes + counts.quests
    local entries = {}
    for _, k in ipairs(KINDS) do
        entries[#entries + 1] = { text = k[2], right = #q >= 2 and tostring(counts[k[1]]) or nil, selected = s.searchKind == k[1],
            onClick = function() s.searchKind = k[1]; V:Refresh() end }
    end
    list:Set(entries)
    local rows = {}
    for _, k in ipairs({ "bosses", "items", "recipes", "quests" }) do
        if s.searchKind == "all" or s.searchKind == k then
            for _, r in ipairs(res[k]) do rows[#rows + 1] = r end
        end
    end
    title:SetText(#q >= 2 and ("Results for \"" .. q .. "\"") or "Search all")
    info:SetText(#q >= 2 and (#rows .. " results" .. ((counts.items >= MAX or counts.recipes >= MAX) and ", the first " .. MAX .. " of each kind" or "")) or
        "Items, dungeons and bosses, recipes and quests. Items the game hasn't sent yet are found once they load.")
    grid:Set(rows, SPEC)
    Loot:SetStatus("Click a result to open it. Shift-click an item to link it.")
end

function V:RefreshItems()
    local scroll = grid.scroll:GetVerticalScroll()
    V:Refresh()
    grid.scroll:SetVerticalScroll(scroll)
end

function V:Build(panel)
    list = W.List(panel, "Search everything", function() V:Refresh() end)
    list.well:SetPoint("TOPLEFT")
    list.well:SetPoint("BOTTOMLEFT")
    list.well:SetWidth(Loot.LIST_W)
    main = UI.Well(panel)
    main:SetPoint("TOPLEFT", Loot.LIST_W + 6, 0)
    main:SetPoint("BOTTOMRIGHT")
    title = UI.Text(main, "GameFontNormalLarge", "", UI.GOLD)
    UI.TitleFont(title, 17)
    title:SetPoint("TOPLEFT", 16, -12)
    info = UI.Text(main, "GameFontHighlightSmall", "", UI.DIM)
    info:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
    grid = W.Grid(main)
    grid.frame:SetPoint("TOPLEFT", 12, -56)
    grid.frame:SetPoint("BOTTOMRIGHT", -8, 8)
    V:Warm()
end

-- Warm up the item names the database lacks, a few at a time, so search finds them.
function V:Warm()
    if V.warmed then return end
    V.warmed = true
    local ids = {}
    for id, d in pairs(ns.Items) do if not d.name then ids[#ids + 1] = id end end
    local i = 0
    C_Timer.NewTicker(0.1, function(t)
        for _ = 1, 40 do
            i = i + 1
            if i > #ids then t:Cancel() return end
            Loot.Item(ids[i])
        end
    end)
end
