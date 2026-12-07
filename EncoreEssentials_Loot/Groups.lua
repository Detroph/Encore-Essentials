-- Encore-Loot, the Factions, PvP and Collections tabs: one page shape. Across the top, the kinds of rewards (PvP and
-- Collections); on the left, the groups of the picked kind (each faction and its reward groups, or the item sets);
-- on the right, the items, or a set's pieces with a tick on the ones you own and where each one drops.
-- Raid sets show "not open yet": no raid is open in WoW Forever. World events are greyed until they run.
local _, ns = ...
local Encore = _G.EncoreEssentials
local UI = Encore.UI
local Loot, W = ns.Loot, ns.W

local RAID_GROUPS = { ["Zul'Gurub"] = true, ["Ruins of Ahn'Qiraj"] = true, ["Temple of Ahn'Qiraj"] = true }
local CLASS_ICON = "Interface\\Icons\\ClassIcon_"

local function setsOf(kinds)
    local out = {}
    for id, st in pairs(ns.Sets) do
        if kinds[st.kind] then st.id = id; out[#out + 1] = st end
    end
    table.sort(out, function(a, b)
        if (a.group or "") ~= (b.group or "") then return (a.group or "") < (b.group or "") end
        if (a.class or "") ~= (b.class or "") then return (a.class or "") < (b.class or "") end
        return a.name < b.name
    end)
    return out
end

local function groupItems(kind, name, sub)
    local out = {}
    for _, g in ipairs(ns.Groups) do
        if g.kind == kind and (not name or g.name == name) and (sub == nil or g.sub == sub) then
            for _, id in ipairs(g.items) do out[#out + 1] = id end
        end
    end
    return out
end

local function owned(id)
    return C_Item and C_Item.GetItemCount and (C_Item.GetItemCount(id, true) or 0) > 0
end

local function firstSource(id, skip)
    for _, s in ipairs(Loot.Sources(id)) do
        if s.kind ~= skip and s.kind ~= "set" then return s end
    end
    return nil
end

local ITEM_SPEC = {
    nameTitle = "Item", nameKey = "name", min = 420,
    cols = { { title = "Req", width = 28, key = "req", right = true }, { title = "iLvl", width = 30, key = "ilvl", right = true },
        { title = "From", width = 150, key = "from" } },
    empty = "Nothing here.",
}
local SET_SPEC = {
    nameTitle = "Piece", nameKey = "name", min = 5000,
    cols = { { title = "Req", width = 30, key = "req", right = true }, { title = "iLvl", width = 34, key = "ilvl", right = true },
        { title = "Drops from", width = 300, key = "from" }, { title = "Chance", width = 60, key = "chance", right = true } },
    empty = "No pieces listed.",
}

local function itemRow(id, skipKind, selected)
    local it = Loot.Item(id)
    local src = firstSource(id, skipKind)
    return {
        icon = it.icon, name = it.name or ("Loading item " .. id), nameColour = Loot.QualityColour(it.quality),
        sub = it.slot, tick = owned(id), selected = selected,
        cells = { { it.req and tostring(it.req) or "" }, { it.ilvl and tostring(it.ilvl) or "" },
            { src and src.text or "", UI.DIM, chance = src and src.chance } },
        sortValues = { name = it.name, req = it.req, ilvl = it.ilvl, from = src and src.text, chance = src and src.chance },
        tooltip = function(tip) Loot.ItemTooltip(id, tip) end,
        onClick = function(button) Loot.ItemClick(id, button) end,
    }
end

---------------------------------------------------------------------------
-- One view per tab, from a description:
--   kinds = { { key, label, icon, sets = { kind = true }, items = { kind, name }, dim, tip } }  (strip on top)
--   or faction = true (the factions on the left, no strip)
---------------------------------------------------------------------------
local function makeView(key, name, cfg)
    local V = { key = key, name = name }
    Loot.views[key] = V
    local list, main, strip, title, info, grid, sideRow

    local function S()
        local s = Loot:Settings()
        if type(s.groups) ~= "table" then s.groups = {} end
        if type(s.groups[key]) ~= "table" then s.groups[key] = { closed = {} } end
        return s.groups[key]
    end

    local function kind()
        local s = S()
        for _, k in ipairs(cfg.kinds or {}) do if k.key == s.kind and not k.dim then return k end end
        s.kind = cfg.kinds and cfg.kinds[1].key
        return cfg.kinds and cfg.kinds[1]
    end

    local function showSet(st)
        title:SetText(st.name)
        local have, rows = 0, {}
        for _, id in ipairs(st.pieces) do
            if owned(id) then have = have + 1 end
            local r = itemRow(id, nil)
            local src = firstSource(id)
            r.cells = { r.cells[1], r.cells[2], { src and src.text or "Not known yet", UI.DIM },
                { src and src.chance and Loot.ChanceText(src.chance) or "" } }
            r.sortValues.chance = src and src.chance
            rows[#rows + 1] = r
        end
        local parts = {}
        if st.class then parts[#parts + 1] = st.class end
        if st.level then parts[#parts + 1] = "level " .. st.level end
        parts[#parts + 1] = #st.pieces .. " pieces, you have " .. have
        if RAID_GROUPS[st.group or ""] or st.raid then parts[#parts + 1] = "|cffff6050its raid is not open yet|r" end
        if st.side then parts[#parts + 1] = st.side == "A" and "Alliance" or "Horde" end
        info:SetText(table.concat(parts, "  ·  "))
        grid:Set(rows, SET_SPEC)
        Loot:SetStatus(st.name .. ": " .. #st.pieces .. " pieces. A tick marks the pieces in your bags or bank. Ctrl-click a piece to try it on.")
    end

    local function showItems(label, ids, skipKind)
        title:SetText(label)
        local q, rows, seen = list:Query(), {}, {}
        for _, id in ipairs(ids) do
            if not seen[id] then
                seen[id] = true
                local it = Loot.Item(id)
                if q == "" or (it.name or ""):lower():find(q, 1, true) then rows[#rows + 1] = itemRow(id, skipKind) end
            end
        end
        info:SetText(#rows .. " items")
        grid:Set(rows, ITEM_SPEC)
        Loot:SetStatus(label .. ": " .. #rows .. " items. Shift-click an item to link it, Ctrl-click to try it on.")
    end

    function V:Refresh()
        local s = S()
        local q = list:Query()
        local entries = {}
        if cfg.faction then
            -- factions, each with its reward groups
            local names, subs = {}, {}
            for _, g in ipairs(ns.Groups) do
                if g.kind == "faction" then
                    if not subs[g.name] then subs[g.name] = {}; names[#names + 1] = g.name end
                    if g.sub then table.insert(subs[g.name], g.sub) end
                end
            end
            table.sort(names)
            if not s.pick then s.pick = names[1] .. "\001" end
            for _, n in ipairs(names) do
                local id = n .. "\001"
                local kids = subs[n]
                table.sort(kids)
                local open = q ~= "" or s.closed[n] == false
                entries[#entries + 1] = { text = n, head = #kids > 0, open = open, selected = s.pick == id,
                    right = tostring(#groupItems("faction", n)), onClick = function()
                        if #kids > 0 then
                            if s.pick == id and open then s.closed[n] = true else s.closed[n] = false end
                        end
                        s.pick = id; V:Refresh()
                    end }
                if open then
                    for _, sub in ipairs(kids) do
                        local sid = n .. "\001" .. sub
                        entries[#entries + 1] = { text = sub, indent = 12, selected = s.pick == sid,
                            right = tostring(#groupItems("faction", n, sub)), onClick = function() s.pick = sid; V:Refresh() end }
                    end
                end
            end
            list:Set(entries)
            local fname, sub = strsplit("\001", s.pick)
            showItems(sub ~= "" and (fname .. " · " .. sub) or fname, groupItems("faction", fname, sub ~= "" and sub or nil), "faction")
            return
        end

        local k = kind()
        local stripEntries = {}
        for _, x in ipairs(cfg.kinds) do
            local n = x.sets and #setsOf(x.sets) or x.items and #groupItems(x.items[1], x.items[2]) or 0
            stripEntries[#stripEntries + 1] = { icon = x.icon, label = x.label, sub = x.dim and "not yet" or (n .. (x.sets and " sets" or " items")),
                selected = x == k, dim = x.dim, tip = x.tip, onClick = function()
                    if x.dim then return end
                    s.kind, s.pick = x.key, nil
                    list.search:SetText("")
                    V:Refresh()
                end }
        end
        strip:Set(stripEntries)
        sideRow.frame:SetShown(k.sets ~= nil and k.sides == true)
        if k.sets then
            local side = s.side or Loot.PlayerSide() or "A"
            sideRow:Select(side)
            local sets, groups, order = setsOf(k.sets), {}, {}
            for _, st in ipairs(sets) do
                if not (k.sides and st.side and st.side ~= side)
                    and (q == "" or st.name:lower():find(q, 1, true) or (st.class or ""):lower():find(q, 1, true)) then
                    local g = st.group or "Sets"
                    if not groups[g] then groups[g] = {}; order[#order + 1] = g end
                    table.insert(groups[g], st)
                end
            end
            local picked
            for _, g in ipairs(order) do
                local raid = RAID_GROUPS[g]
                local open = q ~= "" or s.closed[g] ~= true
                entries[#entries + 1] = { text = g, head = true, open = open, right = raid and "not open yet" or tostring(#groups[g]),
                    onClick = function() s.closed[g] = open or nil; V:Refresh() end }
                if open then
                    for _, st in ipairs(groups[g]) do
                        if not s.pick then s.pick = st.id end
                        if s.pick == st.id then picked = st end
                        entries[#entries + 1] = { text = st.name, right = st.class, indent = 12, selected = s.pick == st.id,
                            dim = raid, onClick = function() s.pick = st.id; V:Refresh() end }
                    end
                end
            end
            list:Set(entries)
            picked = picked or ns.Sets[s.pick or 0]
            if picked then showSet(picked) else title:SetText(k.label); info:SetText(""); grid:Set({}, SET_SPEC) end
        else
            entries[1] = { text = k.label, right = tostring(#groupItems(k.items[1], k.items[2])), selected = true }
            list:Set(entries)
            showItems(k.label, groupItems(k.items[1], k.items[2]), k.items[1])
        end
    end

    function V:RefreshItems()
        local scroll = grid.scroll:GetVerticalScroll()
        V:Refresh()
        grid.scroll:SetVerticalScroll(scroll)
    end

    function V:Build(panel)
        list = W.List(panel, "Search " .. name:lower(), function() V:Refresh() end)
        list.well:SetPoint("TOPLEFT")
        list.well:SetPoint("BOTTOMLEFT")
        list.well:SetWidth(Loot.LIST_W)
        main = UI.Well(panel)
        main:SetPoint("TOPLEFT", Loot.LIST_W + 6, 0)
        main:SetPoint("BOTTOMRIGHT")
        local top = -12
        if cfg.kinds then
            strip = W.Strip(main, 46)
            strip.frame:SetPoint("TOPLEFT", 12, -8); strip.frame:SetPoint("TOPRIGHT", -12, -8)
            local rule = main:CreateTexture(nil, "ARTWORK")
            rule:SetHeight(1)
            rule:SetPoint("TOPLEFT", 16, -96); rule:SetPoint("TOPRIGHT", -16, -96)
            rule:SetColorTexture(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 0.3)
            top = -106
        end
        title = UI.Text(main, "GameFontNormalLarge", "", UI.GOLD)
        UI.TitleFont(title, 17)
        title:SetPoint("TOPLEFT", 16, top)
        info = UI.Text(main, "GameFontHighlightSmall", "", UI.DIM)
        info:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
        sideRow = W.ButtonRow(main, { { "A", "Alliance", 90 }, { "H", "Horde", 90 } }, function(side)
            S().side, S().pick = side, nil; V:Refresh()
        end)
        sideRow.frame:SetPoint("TOPRIGHT", -16, top - 2)
        sideRow.frame:Hide()
        grid = W.Grid(main)
        grid.frame:SetPoint("TOPLEFT", 12, top - 44)
        grid.frame:SetPoint("BOTTOMRIGHT", -8, 8)
        grid:SetSort("name", false)
    end
    return V
end

makeView("factions", "Factions", { faction = true })

makeView("pvp", "PvP", { kinds = {
    { key = "sets", label = "PvP sets", icon = "Interface\\Icons\\INV_Chest_Plate03", sets = { pvp = true }, sides = true },
    { key = "bg", label = "Battlegrounds", icon = "Interface\\Icons\\INV_BannerPVP_01", items = { "pvp", "Battleground reputation" },
      tip = "Exalted rewards of Warsong Gulch, Arathi Basin and Alterac Valley." },
    { key = "armor", label = "Armour", icon = "Interface\\Icons\\INV_Helmet_08", items = { "pvp", "Armor" } },
    { key = "weapons", label = "Weapons", icon = "Interface\\Icons\\INV_Sword_39", items = { "pvp", "Weapons" } },
    { key = "insignia", label = "Insignia", icon = "Interface\\Icons\\INV_Jewelry_TrinketPVP_01", items = { "pvp", "Insignia" } },
    { key = "mounts", label = "Mounts", icon = "Interface\\Icons\\Ability_Mount_RidingHorse", items = { "pvp", "Mounts" } },
} })

makeView("collections", "Collections", { kinds = {
    { key = "sets", label = "Item sets", icon = "Interface\\Icons\\INV_Chest_Chain_05", sets = { tier = true, dungeon = true, other = true } },
    { key = "mounts", label = "Mounts", icon = "Interface\\Icons\\Ability_Mount_RidingHorse", items = { "collection", "Mounts" } },
    { key = "pets", label = "Companions", icon = "Interface\\Icons\\INV_Box_PetCarrier_01", items = { "collection", "Companions" } },
    { key = "epics", label = "World epics", icon = "Interface\\Icons\\INV_Sword_19", items = { "collection", "World Epics" } },
    { key = "tabards", label = "Tabards", icon = "Interface\\Icons\\INV_Shirt_GuildTabard_01", items = { "collection", "Tabards" } },
    { key = "legendary", label = "Legendaries", icon = "Interface\\Icons\\INV_Hammer_Unique_Sulfuras", items = { "collection", "Legendaries" } },
    { key = "events", label = "World events", icon = "Interface\\Icons\\INV_Misc_Gift_01", dim = true,
      tip = "World events haven't run in WoW Forever yet." },
} })
