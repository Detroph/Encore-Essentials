-- Encore-Loot, Dungeons tab: the journal page of a dungeon. Left, the dungeons by level; right, a banner with the
-- dungeon's levels and place, the Bosses and Quests buttons, the bosses as portraits in the order you meet them, and
-- the picked boss's loot (Everything, Gear or Recipes; recipes show no chance). The Quests page lists the dungeon's
-- quests for your side: white when not taken, yellow when in your quest log (progress first), green when done.
local _, ns = ...
local Encore = _G.EncoreEssentials
local UI = Encore.UI
local Loot, W = ns.Loot, ns.W

local V = { key = "dungeons", name = "Dungeons" }
Loot.views.dungeons = V

local BANDS = { { 1, 29, "Levels 13 to 29" }, { 30, 44, "Levels 30 to 44" }, { 45, 99, "Levels 45 to 60" } }
local QYELLOW, QGREEN = { 1, 0.87, 0.16 }, { 0.25, 0.84, 0.25 }
local NEW = { 0.45, 0.85, 0.82 }

local list, main, banner, sub, bossBtn, questBtn, questBadge, strip, bossName, bossInfo, filters, grid, cards, hideDone
local highlight -- item id to mark in the loot

local function S()
    local s = Loot:Settings()
    if type(s.closed) ~= "table" then s.closed = {} end
    return s
end

local function minLevel(d) return tonumber((d.levels or ""):match("^(%d+)")) or 0 end

local function pickedDungeon()
    local s = S()
    local d = s.dungeon and Loot.Dungeon(s.dungeon)
    if not d then d = ns.Dungeons[1]; s.dungeon = d.name end
    return d
end

---------------------------------------------------------------------------
-- Left list
---------------------------------------------------------------------------
local function matches(d, q)
    if q == "" then return true end
    if d.name:lower():find(q, 1, true) then return true end
    for _, b in ipairs(d.bosses) do if b.name:lower():find(q, 1, true) then return true end end
    return false
end

local function fillList()
    local s, q, cur = S(), list:Query(), pickedDungeon()
    local entries, at = {}, nil
    for _, band in ipairs(BANDS) do
        local key = band[3]
        local open = q ~= "" or not s.closed[key]
        local rows = {}
        for _, d in ipairs(ns.Dungeons) do
            local lv = minLevel(d)
            if lv >= band[1] and lv <= band[2] and matches(d, q) then rows[#rows + 1] = d end
        end
        if #rows > 0 then
            entries[#entries + 1] = { text = key, head = true, open = open, onClick = function()
                s.closed[key] = not s.closed[key] or nil
                fillList()
            end }
            if open then
                for _, d in ipairs(rows) do
                    entries[#entries + 1] = { text = d.name, right = d.levels, selected = d == cur,
                        colour = d.new and NEW or nil, tip = d.new and "New in WoW Forever." or nil,
                        onClick = function() V:Pick(d.name) end }
                    if d == cur then at = #entries end
                end
            end
        end
    end
    entries[#entries + 1] = { text = "Raids", head = true, open = false, dim = true, right = "not open yet",
        tip = "No raid is open in WoW Forever yet. Their drops show in Search all." }
    list:Set(entries)
    if at and V.scrollToPick then list:ShowRow(at); V.scrollToPick = nil end
end

---------------------------------------------------------------------------
-- Boss loot
---------------------------------------------------------------------------
local function portrait(b)
    if b.portrait and b.npc then return Loot.PORTRAITS .. b.npc end
    if b.other or b.trash then return "Interface\\Icons\\INV_Misc_Bag_10" end
    return "Interface\\Icons\\INV_Misc_Head_Dragon_Bronze"
end

local function lootRows(b)
    local s, rows = S(), {}
    local filter = s.filter or "all"
    local recipes, gear = 0, 0
    local maxChance = 0
    for _, e in ipairs(b.loot) do if e[2] and e[2] > maxChance then maxChance = e[2] end end
    for _, e in ipairs(b.loot) do
        local id, chance = e[1], e[2]
        local recipe = Loot.IsRecipe(id)
        if recipe then recipes = recipes + 1 else gear = gear + 1 end
        if filter == "all" or (filter == "recipes") == recipe then
            local it = Loot.Item(id)
            local sell = C_Item and C_Item.GetItemInfo and select(11, C_Item.GetItemInfo(id))
            local ah = Loot.Price(id)
            local subText = it.slot
            if recipe then
                for _, src in ipairs(Loot.Sources(id)) do
                    if src.kind == "recipe" then subText = "Recipe · " .. src.text:gsub(" %(", " · ("); break end
                end
            elseif it.bop then
                subText = (subText and (subText .. " · ") or "") .. "Binds when picked up"
            end
            rows[#rows + 1] = {
                icon = it.icon, name = it.name or "Loading item " .. id, nameColour = Loot.QualityColour(it.quality),
                sub = subText, selected = id == highlight,
                cells = {
                    { it.req and tostring(it.req) or "" },
                    { it.ilvl and tostring(it.ilvl) or "" },
                    { sell and sell > 0 and UI.Coins(sell, true) or "-", sub = ah and ("AH " .. UI.Coins(ah, true)) or nil },
                    { (not recipe and chance) and Loot.ChanceText(chance) or "",
                      bar = (not recipe and chance and maxChance > 0) and (chance / maxChance) or nil },
                },
                sortValues = { name = it.name, req = it.req, ilvl = it.ilvl, price = sell, chance = (not recipe) and chance or nil },
                tooltip = function(tip) Loot.ItemTooltip(id, tip) end,
                onClick = function(button) Loot.ItemClick(id, button) end,
            }
        end
    end
    return rows, gear, recipes
end

local SPEC = {
    nameTitle = "Item", nameKey = "name", min = 420,
    cols = { { title = "Req", width = 28, key = "req", right = true }, { title = "iLvl", width = 30, key = "ilvl", right = true },
        { title = "Price", width = 70, key = "price", right = true }, { title = "Chance", width = 56, key = "chance", right = true } },
    empty = "No drops listed for this boss.",
}

local function showBoss(d)
    local s = S()
    local i = math.max(1, math.min(#d.bosses, s.boss or 1))
    s.boss = i
    local b = d.bosses[i]
    local entries = {}
    for k, x in ipairs(d.bosses) do
        entries[k] = { icon = portrait(x), label = x.name, badge = x.level and tostring(x.level) or nil, selected = k == i,
            tip = Loot.BossLevelText(x) .. "\n" .. #x.loot .. " drops" .. (x.kills and (", chances from " .. x.kills .. " kills") or ""),
            onClick = function() s.boss = k; highlight = nil; V:Refresh() end }
    end
    strip:Set(entries, V.keepStrip)
    V.keepStrip = nil
    bossName:SetText(b.name)
    local rows, gear, recipes = lootRows(b)
    local info = { Loot.BossLevelText(b) }
    info[#info + 1] = #b.loot .. " items" .. (recipes > 0 and (", " .. recipes .. " of them recipes") or "")
    if b.kills then info[#info + 1] = "chances from " .. BreakUpLargeNumbers(b.kills) .. " kills" end
    if b.note then info[#info + 1] = b.note end
    bossInfo:SetText(table.concat(info, "  ·  "):gsub("^  ·  ", ""))
    filters:Select(s.filter or "all")
    filters:SetLabel("all", "Everything " .. (gear + recipes))
    filters:SetLabel("gear", "Gear " .. gear, gear > 0)
    filters:SetLabel("recipes", "Recipes " .. recipes, recipes > 0)
    grid:Set(rows, SPEC)
    Loot:SetStatus(b.name .. ": " .. #b.loot .. " items. Recipes show where they drop, no chance. Shift-click an item to link it, Ctrl-click to try it on.")
end

---------------------------------------------------------------------------
-- Quests
---------------------------------------------------------------------------
local function buildCard(c)
    c.stripe = c:CreateTexture(nil, "ARTWORK")
    c.stripe:SetPoint("TOPLEFT"); c.stripe:SetPoint("BOTTOMLEFT"); c.stripe:SetWidth(3)
    c.tint = c:CreateTexture(nil, "BACKGROUND", nil, 1)
    c.tint:SetAllPoints()
    c.title = UI.Text(c, "GameFontNormal", "")
    c.title:SetPoint("TOPLEFT", 12, -8)
    c.tick = UI.Text(c, "GameFontNormal", "")
    c.tick:SetPoint("LEFT", c.title, "RIGHT", 6, 0)
    c.meta = UI.Text(c, "GameFontHighlightSmall", "", UI.DIM)
    c.meta:SetPoint("TOPRIGHT", -12, -10)
    c.meta:SetJustifyH("RIGHT")
    c.line1 = UI.Text(c, "GameFontHighlightSmall", "")
    c.line1:SetPoint("TOPLEFT", 12, -28)
    c.line1:SetWordWrap(true)
    c.line1:SetMaxLines(2)
    c.line2 = UI.Text(c, "GameFontHighlightSmall", "", UI.DIM)
    c.line2:SetPoint("TOPLEFT", 12, -60)
    c.line2:SetWordWrap(false)
    c.line3 = UI.Text(c, "GameFontHighlightSmall", "", UI.DIM)
    c.line3:SetPoint("TOPLEFT", 12, -76)
    c.line3:SetWordWrap(false)
    c.rewards = {}
    for k = 1, 6 do
        local r = CreateFrame("Button", nil, c)
        r:SetSize(30, 30)
        r:SetPoint("BOTTOMRIGHT", -12 - (k - 1) * 34, 10)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetAllPoints()
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        UI.Border(r, { 0, 0, 0 }, 1)
        r:SetScript("OnEnter", function(self)
            if not self.id then return end
            GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
            Loot.ItemTooltip(self.id)
            UI.StyleTooltip()
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        r:SetScript("OnClick", function(self, button) if self.id then Loot.ItemClick(self.id, button) end end)
        c.rewards[k] = r
    end
end

local function fillCard(c, id, width)
    local q = ns.Quests[id]
    local state, progress = Loot.QuestState(id)
    if not Loot:Opt("questColours") then state = nil end
    local colour = state == "done" and QGREEN or state == "log" and QYELLOW or UI.INK
    c.title:SetText(q.name)
    UI.Color(c.title, colour)
    c.tick:SetText(state == "done" and "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t" or "")
    c.stripe:SetColorTexture(colour[1], colour[2], colour[3], state and 0.9 or 0.15)
    c.tint:SetColorTexture(colour[1], colour[2], colour[3], state and 0.05 or 0)
    local meta = {}
    if q.level then meta[#meta + 1] = "Level " .. q.level end
    if q.req then meta[#meta + 1] = "needs " .. q.req end
    if q.side then meta[#meta + 1] = q.side == "A" and "Alliance" or "Horde" end
    meta[#meta + 1] = state == "done" and "Completed" or state == "log" and "In your quest log" or nil
    local group, names = Loot.GroupHolders(id), {}
    for i, g in ipairs(group) do
        if i > 3 then names[#names + 1] = "+" .. (#group - 3) break end
        names[#names + 1] = g.name .. " " .. ((g.done and "done") or (g.need > 0 and (g.have .. "/" .. g.need)) or "has it")
    end
    if #names > 0 then meta[#meta + 1] = "|cff7ad1ccGroup: " .. table.concat(names, ", ") .. "|r" end
    c.meta:SetText(table.concat(meta, "  ·  "))
    local text = q.objective or ""
    if state == "log" and progress and progress ~= "" then text = "|cffffde28" .. progress .. "|r   " .. text end
    c.line1:SetWidth(width - 24)
    c.line1:SetText(text)
    c.line2:SetWidth(width - 240)
    c.line2:SetText((q.pickup and ("Pick up: " .. q.pickup) or "") .. (q.turnin and ("   ·   Turn in: " .. q.turnin) or ""))
    local got = Loot.QuestRewards(id)
    local rew = {}
    if got.money then rew[#rew + 1] = UI.Coins(got.money, true) end
    if q.rewardText then rew[#rew + 1] = q.rewardText end
    if got.xp then rew[#rew + 1] = BreakUpLargeNumbers(got.xp) .. " XP" end
    if got.choice then rew[#rew + 1] = "choose one reward" end
    c.line3:SetWidth(width - 240)
    c.line3:SetText(#rew > 0 and ("Rewards: " .. table.concat(rew, "  ·  ")) or "")
    local rewards = got.rewards or {}
    for k, r in ipairs(c.rewards) do
        local rid = rewards[#rewards - k + 1]
        r.id = rid
        if rid then r.icon:SetTexture(Loot.Item(rid).icon or 134400); r:Show() else r:Hide() end
    end
end

local function showQuests(d)
    local ids, shown, inLog, done, group = Loot.DungeonQuests(d), {}, 0, 0, 0
    for _, id in ipairs(ids) do
        local st = Loot.QuestState(id)
        if #Loot.GroupHolders(id) > 0 then group = group + 1 end
        if st == "log" then inLog = inLog + 1 elseif st == "done" then done = done + 1 end
        if not (st == "done" and Loot:Opt("hideDone")) then shown[#shown + 1] = id end
    end
    hideDone:SetOn(Loot:Opt("hideDone"))
    cards:Set(shown, #ids == 0 and "No quests for this dungeon on your side." or "You have done every quest here.", V.keepScroll)
    V.keepScroll = nil
    Loot:SetStatus(d.name .. ": " .. #ids .. " quests for your side, " .. inLog .. " in your quest log, " .. done .. " done"
        .. (group > 0 and (", " .. group .. " in your group's quest logs") or "") .. ".")
end

---------------------------------------------------------------------------
-- The page
---------------------------------------------------------------------------
local function questsInLog(d)
    local n = 0
    for _, id in ipairs(Loot.DungeonQuests(d)) do if Loot.QuestState(id) == "log" then n = n + 1 end end
    return n
end

function V:Refresh()
    local s, d = S(), pickedDungeon()
    fillList()
    banner:SetText(d.name)
    local bosses = 0
    for _, b in ipairs(d.bosses) do if not (b.trash or b.other) then bosses = bosses + 1 end end
    local parts = { "Level " .. (d.levels or "?") }
    if d.location then parts[#parts + 1] = d.location end
    parts[#parts + 1] = (d.size or 5) .. " players"
    parts[#parts + 1] = bosses .. " bosses"
    if d.new then parts[#parts + 1] = "new in WoW Forever" end
    sub:SetText(table.concat(parts, "  ·  "))
    local nq, nlog = #Loot.DungeonQuests(d), questsInLog(d)
    questBtn:SetText("Quests " .. nq)
    questBadge:SetText(nlog > 0 and tostring(nlog) or "")
    questBadge.bg:SetShown(nlog > 0)
    local quests = s.page == "quests"
    bossBtn:SetOn(not quests); questBtn:SetOn(quests)
    for _, f in ipairs({ strip.frame, bossName, bossInfo, filters.frame, grid.frame }) do f:SetShown(not quests) end
    cards.frame:SetShown(quests); hideDone:SetShown(quests)
    if quests then showQuests(d) else showBoss(d) end
end

function V:RefreshItems()
    local s = S()
    if s.page == "quests" then V.keepScroll = true; V:Refresh() return end
    local d = pickedDungeon()
    local b = d.bosses[s.boss or 1]
    if b then
        local scroll = grid.scroll:GetVerticalScroll()
        grid:Set((lootRows(b)), SPEC)
        grid.scroll:SetVerticalScroll(scroll)
    end
end

function V:Pick(name, boss)
    local s = S()
    if s.dungeon ~= name then s.boss = 1 end
    s.dungeon = name
    if boss then s.boss = boss end
    highlight = nil
    self:Refresh()
end

function V:ShowBoss(dungeon, bossName_, itemID)
    local d = Loot.Dungeon(dungeon)
    if not d then return end
    local s = S()
    s.dungeon, s.page, s.filter = d.name, "bosses", "all"
    s.boss = #d.bosses
    for i, b in ipairs(d.bosses) do if b.name == bossName_ then s.boss = i break end end
    if not bossName_ then for i, b in ipairs(d.bosses) do if b.other then s.boss = i end end end
    highlight = itemID
    V.scrollToPick = true
    if self.panel then self:Refresh() end
end

function V:OnShow()
    if not Loot:Opt("autoDungeon") then return end
    local d = Loot.CurrentDungeon()
    if d and d.name ~= S().dungeon then
        S().dungeon, S().boss, S().tab = d.name, 1, "dungeons"
        V.scrollToPick = true
    end
end

function V:Build(panel)
    list = W.List(panel, "Search dungeons and bosses", function() fillList() end)
    list.well:SetPoint("TOPLEFT")
    list.well:SetPoint("BOTTOMLEFT")
    list.well:SetWidth(Loot.LIST_W)
    main = UI.Well(panel)
    main:SetPoint("TOPLEFT", Loot.LIST_W + 6, 0)
    main:SetPoint("BOTTOMRIGHT")

    banner = UI.Text(main, "GameFontNormalLarge", "", UI.GOLD)
    UI.TitleFont(banner, 20)
    banner:SetPoint("TOPLEFT", 16, -12)
    sub = UI.Text(main, "GameFontHighlightSmall", "", UI.DIM)
    sub:SetPoint("TOPLEFT", banner, "BOTTOMLEFT", 0, -4)
    questBtn = UI.Button(main, "Quests", function() S().page = "quests"; V:Refresh() end, 104)
    questBtn:SetPoint("TOPRIGHT", -16, -14)
    bossBtn = UI.Button(main, "Bosses", function() S().page = "bosses"; V:Refresh() end, 104)
    bossBtn:SetPoint("RIGHT", questBtn, "LEFT", -6, 0)
    questBadge = UI.Text(questBtn, "GameFontNormalSmall", "", { 0.1, 0.08, 0.02 })
    questBadge:SetPoint("CENTER", questBtn, "TOPRIGHT", -2, 0)
    questBadge.bg = questBtn:CreateTexture(nil, "OVERLAY", nil, 6)
    questBadge.bg:SetTexture(UI.MEDIA .. "soft-corner")
    questBadge.bg:SetSize(18, 18)
    questBadge.bg:SetPoint("CENTER", questBadge)
    questBadge.bg:SetVertexColor(QYELLOW[1], QYELLOW[2], QYELLOW[3], 1)
    questBadge:SetDrawLayer("OVERLAY", 7)
    UI.Tooltip(questBtn, "Quests", "White: not taken. Yellow: in your quest log. Green: done. The yellow badge counts the ones in your log. With Questie installed, group members who use Questie show on the quests they have, with their progress.")

    local rule = main:CreateTexture(nil, "ARTWORK")
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", 16, -56); rule:SetPoint("TOPRIGHT", -16, -56)
    rule:SetColorTexture(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 0.3)

    strip = W.Strip(main, 46)
    strip.frame:SetPoint("TOPLEFT", 16, -64); strip.frame:SetPoint("TOPRIGHT", -16, -64)
    bossName = UI.Text(main, "GameFontNormalLarge", "", UI.GOLD)
    UI.TitleFont(bossName, 16)
    bossName:SetPoint("TOPLEFT", 16, -158)
    bossInfo = UI.Text(main, "GameFontHighlightSmall", "", UI.DIM)
    bossInfo:SetPoint("TOPLEFT", bossName, "BOTTOMLEFT", 0, -3)
    bossInfo:SetPoint("RIGHT", main, "RIGHT", -340, 0)
    bossInfo:SetWordWrap(false)
    filters = W.ButtonRow(main, { { "all", "Everything", 100 }, { "gear", "Gear", 80 }, { "recipes", "Recipes", 90 } },
        function(key) S().filter = key; V:Refresh() end)
    filters.frame:SetPoint("TOPRIGHT", -16, -160)
    grid = W.Grid(main)
    grid.frame:SetPoint("TOPLEFT", 12, -196)
    grid.frame:SetPoint("BOTTOMRIGHT", -8, 8)
    grid:SetSort("chance", true)

    hideDone = W.Switch(main, "Hide quests I have done", function(on) Loot:SetOpt("hideDone", on); V:Refresh() end)
    hideDone:SetPoint("TOPLEFT", 16, -66)
    cards = W.Cards(main, buildCard, fillCard, 98)
    cards.frame:SetPoint("TOPLEFT", 12, -94)
    cards.frame:SetPoint("BOTTOMRIGHT", -8, 8)
    V.scrollToPick = true
end
