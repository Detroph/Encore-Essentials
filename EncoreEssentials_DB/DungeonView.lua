-- Encore-DB, Dungeons tab: the dungeon list (by level, then raids), an instance's quests and bosses under it in the
-- browse list, and a boss page's loot (its own drops, attached bosses, random drops and the instance's recipes).
-- Moved out of Window.lua (Dec 2026 code audit); the shared pieces come from ns.UI (Window.lua).
local _, ns = ...
local U = ns.UI
local state, Loot = U.state, U.loot
local heading, textLine, emptyLine, grid = U.heading, U.textLine, U.emptyLine, U.grid
local itemInfo, passesInfo, cellFromInfo = U.itemInfo, U.passesInfo, U.cellFromInfo
local FILTERED = U.filtered
local function clearSearch() U.clearSearch() end
local function renderAll() U.renderAll() end
local function renderLoot(keepScroll) U.renderLoot(keepScroll) end
local DB = ns.DB
local stats, entryOf, fmtChance, settings = U.stats, U.entryOf, U.fmtChance, U.settings
local highlightOn, TEAL_HEX = U.highlightOn, U.colors.TEAL_HEX
local DungeonView = {}
ns.DungeonView = DungeonView

-- One list of dungeons by level (Data\Loot.lua keeps them in level order), then raids once WoW Forever has one.
local GROUPS = {
    { key = "dungeons", text = "Dungeons", test = function(i) return i.kind ~= "raid" end },
    { key = "raids", text = "Raids", test = function(i) return i.kind == "raid" end },
}

local function levelText(inst)
    if inst.kind == "raid" then return (inst.size or "?") .. "-player" end
    local lv = inst.levels
    if not (lv and lv[1]) then return "" end
    return lv[2] and (lv[1] .. "-" .. lv[2]) or tostring(lv[1])
end
DungeonView.GROUPS = GROUPS

-- Browse list groups: { key, text, entries }. pick() is the window's "an entry was picked".
function DungeonView.tree(pick)
    local groups = {}
    for _, g in ipairs(GROUPS) do
        local entries = {}
        for i, inst in ipairs(Loot.instances or {}) do
            if g.test(inst) then
                entries[#entries + 1] = {
                    kind = "leaf", text = inst.name, right = levelText(inst), pip = stats[inst].forever,
                    isNew = inst.new, selected = state.inst == i,
                    onClick = function() state.inst, state.boss = i, 1; pick() end,
                }
            end
        end
        groups[#groups + 1] = { key = g.key, text = g.text, entries = entries }
    end
    return groups
end

-- The picked instance's heading, quests and bosses (wings get a heading each).
function DungeonView.sections(rows)
    local inst = state.inst and Loot.instances[state.inst]
    if not inst then return rows end
    local meta = {}
    meta[#meta + 1] = inst.kind == "raid" and "Raid" or "Dungeon"
    if inst.size then meta[#meta + 1] = inst.size .. " players" end
    if inst.levels and inst.levels[1] then meta[#meta + 1] = "levels " .. levelText(inst) end
    if inst.new and highlightOn() then meta[#meta + 1] = TEAL_HEX .. "New in WoW Forever|r" end
    rows[#rows + 1] = { kind = "head", title = inst.name, meta = table.concat(meta, "  ·  ") }
    -- The instance's quests and quest chains (QuestView.lua), above the bosses.
    local quests = DB.Quests and DB.Quests:ForInstance(inst)
    -- Quests come from the QuestieDB addon (QuestieLive.lua): while it is missing or still being read, the row
    -- says so and its page explains.
    local live = DB.QuestieLive
    local waiting = live and live.state ~= "ready" and (quests == nil or quests.count == 0)
    if (quests and quests.count > 0) or waiting then
        rows[#rows + 1] = {
            kind = "sec", text = "Quests",
            sub = waiting and (({ loading = "Reading QuestieDB...", old = "Update QuestieDB", failed = "QuestieDB could not be read" })[live.state]
                or "Needs the QuestieDB addon")
                or quests.count .. (quests.count == 1 and " quest" or " quests")
                .. (quests.chains > 0 and ("  ·  %d %s"):format(quests.chains, quests.chains == 1 and "chain" or "chains") or ""),
            npc = false, badge = "Interface\\GossipFrame\\AvailableQuestIcon", selected = state.boss == "quests",
            onClick = function() state.boss = "quests"; clearSearch(); renderAll() end,
        }
    end
    local bossRows = {}
    for b, boss in ipairs(inst.bosses or {}) do
        local bs = stats[inst].bosses[b]
        local sub = bs.items .. (bs.items == 1 and " item" or " items")
        if boss.kills then sub = sub .. ("  ·  %d kills seen"):format(boss.kills) end
        bossRows[b] = (ns.BossAttach and ns.BossAttach[boss.name]) and false or {
            kind = "sec", text = boss.name, sub = sub, pip = bs.forever, selected = state.boss == b, npc = boss.npc or false, boss = boss, rare = boss.rare, level = boss.level,
            onClick = function() state.boss = b; clearSearch(); renderAll() end,
        }
    end
    -- Instances with wings (Data\Wings.lua) get a heading per wing; bosses no wing names
    -- (trash, rare spawns we have not placed) follow under "Other".
    local wings = ns.Wings and ns.Wings[inst.key]
    if wings then
        local wingOf = {}
        for w, wing in ipairs(wings) do
            for _, name in ipairs(wing.bosses) do wingOf[name] = w end
        end
        local function addGroup(title, pick)
            local first = true
            for pass = 1, 2 do -- bosses, then rare spawns
                for b, boss in ipairs(inst.bosses or {}) do
                    if bossRows[b] and pick(boss) and (pass == 2) == (boss.rare == true) then
                        if first then rows[#rows + 1] = { kind = "heading", text = title }; first = false end
                        rows[#rows + 1] = bossRows[b]
                    end
                end
            end
        end
        for w, wing in ipairs(wings) do
            addGroup(wing.name, function(boss) return not boss.trash and wingOf[boss.name] == w end)
        end
        addGroup("Other", function(boss) return not boss.trash and not wingOf[boss.name] end)
        for b, boss in ipairs(inst.bosses or {}) do
            if boss.trash and bossRows[b] then rows[#rows + 1] = bossRows[b] end
        end
    else
        -- Bosses in kill order, then rare spawns, then trash (as in AtlasLoot)
        for pass = 1, 3 do
            for b, r in ipairs(bossRows) do
                local boss = inst.bosses[b]
                local p = boss.trash and 3 or boss.rare and 2 or 1
                if r and p == pass then rows[#rows + 1] = r end
            end
        end
    end
    return rows
end

-- A boss page (or the instance's quests): the blocks for the item list and the status line.
function DungeonView.blocks()
    local blocks = {}
    local inst = state.inst and Loot.instances[state.inst]
    if inst and state.boss == "quests" and ns.QuestView then return ns.QuestView.blocks(inst) end
    local boss = inst and inst.bosses and inst.bosses[state.boss]
    if not boss then
        blocks[1] = emptyLine(inst and "No bosses recorded for this instance yet." or "Pick an instance on the left.")
        return blocks, inst and inst.name or ""
    end
    local function addList(list)
        local cells, total = {}, 0
        for _, e in ipairs(list or {}) do
            local id, chance = entryOf(e)
            total = total + 1
            local info = itemInfo(id)
            if passesInfo(info) then cells[#cells + 1] = cellFromInfo(id, info, { chance = fmtChance(chance) }) end
        end
        if #cells > 0 then blocks[#blocks + 1] = grid(cells) end
        return #cells, total
    end
    blocks[#blocks + 1] = heading(boss.name)
    if ns.BossNotes and ns.BossNotes[boss.name] then blocks[#blocks + 1] = textLine(ns.BossNotes[boss.name]) end
    local shown, total = addList(boss.items)
    if total == 0 then
        blocks[#blocks + 1] = emptyLine("No loot recorded for this boss in WoW Forever yet.")
    elseif shown == 0 then
        blocks[#blocks + 1] = emptyLine(FILTERED)
    end
    -- Loot of attached bosses (Data\Wings.lua), each under its own heading
    for _, other in ipairs(ns.AttachedBosses and ns.AttachedBosses(inst, boss) or {}) do
        blocks[#blocks + 1] = heading(other.name)
        local n, t = addList(other.items)
        if t > 0 and n == 0 then blocks[#blocks + 1] = textLine("|cff9d9d9dNone match the filters.|r") end
        shown = shown + n
    end
    if boss.also and #boss.also > 0 then
        -- Random drops: closed until the player opens them (or sets them to open in the options).
        local key = state.inst .. "/" .. state.boss
        local open = state.randomOpen[key]
        if open == nil then open = settings().randomOpen == true end
        blocks[#blocks + 1] = {
            kind = "toggle", open = open,
            text = ("Random drops, also seen dropping (%d)"):format(#boss.also),
            onClick = function()
                state.randomOpen[key] = not open
                renderLoot(true)
            end,
        }
        if open then
            local alsoShown = addList(boss.also)
            if alsoShown == 0 then blocks[#blocks + 1] = textLine("|cff9d9d9dNone match the filters.|r") end
            shown = shown + alsoShown
        end
    end
    if inst.recipes and #inst.recipes > 0 and not boss.trash then
        -- Profession recipes every boss of this level range can drop: one list per instance, closed by default.
        local key = inst.key or tostring(state.inst)
        local open = state.recipesOpen[key]
        if open == nil then open = settings().randomOpen == true end
        blocks[#blocks + 1] = {
            kind = "toggle", open = open,
            text = ("Recipes any boss here can drop (%d)"):format(#inst.recipes),
            onClick = function()
                state.recipesOpen[key] = not open
                renderLoot(true)
            end,
        }
        if open then
            local n = addList(inst.recipes)
            if n == 0 then blocks[#blocks + 1] = textLine("|cff9d9d9dNone match the filters.|r") end
            shown = shown + n
        end
    end
    -- All grids on a boss page share one layout (same columns, same items per row)
    local all = {}
    for _, bl in ipairs(blocks) do
        if bl.kind == "grid" then
            for _, c in ipairs(bl.cells) do all[#all + 1] = c end
            bl.layoutCells = all
        end
    end
    return blocks, ("%s, %s: %d items shown"):format(boss.name, inst.name, shown)
end
