-- Encore-DB AtlasLoot tab: AtlasLoot Continued's own loot lists, read live from the installed AtlasLoot addon and
-- shown in the Encore-DB layout (Det's choice, 2026-12-03). Nothing of AtlasLoot is copied or shipped: when AtlasLoot
-- is not installed the tab says so. These lists are AtlasLoot's, not checked against Wowhead Forever like the rest of
-- Encore-DB, and the tab says that too.
--
-- What is used from AtlasLoot (its public tables): AtlasLoot.Loader:LoadModule(name, onLoaded) loads a loot module
-- (they load on demand, and wait for the end of combat); AtlasLoot.ItemDB:Get(module) is the module's table of
-- contents (an instance, a profession, a faction...) and ItemDB:GetModuleList(module) their order. A content has
-- :GetName(true), :GetContentType() and .items, a list of tables (bosses or pages) with .name and one list per
-- difficulty ([difficulty] = { { slot, itemID }, ... }).
local _, ns = ...
local View = {}
ns.AtlasLootView = View

local function ui() return ns.UI end

-- AtlasLoot's loot modules, in its own order, with the names Encore-DB shows
View.MODULES = {
    { name = "AtlasLootContinued_DungeonsAndRaids", text = "Dungeons & Raids" },
    { name = "AtlasLootContinued_Crafting", text = "Crafting" },
    { name = "AtlasLootContinued_Factions", text = "Factions" },
    { name = "AtlasLootContinued_PvP", text = "PvP" },
    { name = "AtlasLootContinued_Collections", text = "Collections" },
}

function View.Present()
    return C_AddOns and C_AddOns.DoesAddOnExist and C_AddOns.DoesAddOnExist("AtlasLootContinued") or false
end

local loading = {} -- [module] = true while AtlasLoot loads it
local skipped = {} -- [module] = true when AtlasLoot says it is missing or turned off

-- AtlasLoot, once it is loaded and has its item database; nil when it is missing or turned off
local function atlasLoot()
    local AL = _G.AtlasLoot
    if type(AL) == "table" and type(AL.ItemDB) == "table" and type(AL.ItemDB.Get) == "function" then return AL end
end

-- The module's table, loading the module first if needed (the window redraws when it is in)
local function module(name)
    local AL = atlasLoot()
    if not AL then return nil end
    local ok, data = pcall(AL.ItemDB.Get, AL.ItemDB, name)
    if ok and type(data) == "table" then return data end
    if not loading[name] and not skipped[name] and AL.Loader and AL.Loader.LoadModule then
        loading[name] = true
        local loadOk, result = pcall(AL.Loader.LoadModule, AL.Loader, name, function()
            loading[name] = nil
            local U = ui()
            if U and U.isShown() and U.state.tab == "atlasloot" then U.renderAll() end
        end)
        -- a module that is missing or turned off answers with its state and never loads: asked once only
        if not loadOk or (type(result) == "string" and result ~= "InCombat") then
            loading[name], skipped[name] = nil, true
        end
    end
    return nil
end

-- Only the contents for the game this is (WoW Forever has both the classic lists and its own)
local function forThisGame(AL, content)
    if AL.IS_FOREVER and AL.FOREVER_VERSION_NUM then return content.gameVersion == AL.FOREVER_VERSION_NUM end
    return true
end

-- { { key, text, entries = { { module, key, name } } } } for every loaded module
local function contents()
    local AL = atlasLoot()
    local groups = {}
    if not AL then return groups end
    for _, m in ipairs(View.MODULES) do
        local data = module(m.name)
        local okList, list = pcall(AL.ItemDB.GetModuleList, AL.ItemDB, m.name)
        if data and okList and type(list) == "table" then
            local byType, order = {}, {}
            for i = 1, #list do
                local key = list[i]
                local c = data[key]
                if type(c) == "table" and type(c.items) == "table" and forThisGame(AL, c) then
                    local okName, name = pcall(c.GetName, c, true)
                    local okType, typeName = pcall(c.GetContentType, c)
                    typeName = okType and type(typeName) == "string" and typeName or ""
                    if not byType[typeName] then
                        byType[typeName] = {}
                        order[#order + 1] = typeName
                    end
                    table.insert(byType[typeName], { module = m.name, key = key, name = okName and name or tostring(key), content = c })
                end
            end
            for _, t in ipairs(order) do
                local text = m.text
                if #order > 1 and t ~= "" then text = m.text .. ": " .. t end
                groups[#groups + 1] = { key = "al:" .. m.name .. ":" .. t, text = text, entries = byType[t] }
            end
        end
    end
    return groups
end

local function picked()
    local st = ui().state
    local AL = atlasLoot()
    if not (AL and st.alModule and st.alKey) then return nil end
    local ok, data = pcall(AL.ItemDB.Get, AL.ItemDB, st.alModule)
    local c = ok and type(data) == "table" and data[st.alKey]
    if type(c) == "table" and type(c.items) == "table" then return c end
end

-- The item IDs of one boss or page: its first difficulty with a list (AtlasLoot's own entries that are not items,
-- such as headings, icons and links, are left out)
local function itemsOf(page, content)
    if type(page) ~= "table" then return {} end
    local list = content.LoadDifficulty and page[content.LoadDifficulty]
    if type(list) == "number" then list = page[list] end
    if type(list) ~= "table" then
        for d = 1, 10 do
            local l = page[d]
            if type(l) == "number" then l = page[l] end
            if type(l) == "table" then list = l break end
        end
    end
    local ids = {}
    for _, e in ipairs(type(list) == "table" and list or {}) do
        local id = type(e) == "table" and e[2]
        if type(id) == "string" then id = tonumber(id:match("^i?(%d+)$")) end
        if type(id) == "number" and id > 0 then ids[#ids + 1] = id end
    end
    return ids
end

local function plural(n, one, many) return n .. " " .. (n == 1 and one or many) end

function View.tree(pick)
    local st = ui().state
    local out = {}
    for _, g in ipairs(contents()) do
        local entries = {}
        for _, e in ipairs(g.entries) do
            entries[#entries + 1] = {
                kind = "leaf", text = e.name, selected = st.alModule == e.module and st.alKey == e.key,
                onClick = function() st.alModule, st.alKey, st.alPage = e.module, e.key, 1; pick() end,
            }
        end
        out[#out + 1] = { key = g.key, text = g.text, entries = entries }
    end
    return out
end

-- The picked content's heading and its bosses or pages (shown under it in the list on the left)
function View.sections(rows)
    local U = ui()
    local st = U.state
    local c = picked()
    if not c then return rows end
    local okName, name = pcall(c.GetName, c, true)
    rows[#rows + 1] = { kind = "head", title = okName and name or "", meta = "From AtlasLoot" }
    for i, page in ipairs(c.items) do
        if type(page) == "table" then
            local okPage, pageName = pcall(c.GetNameForItemTable, c, i, true)
            local n = #itemsOf(page, c)
            rows[#rows + 1] = {
                kind = "sec", text = okPage and pageName or page.name or ("Page " .. i), sub = plural(n, "item", "items"),
                level = type(page.Level) == "number" and page.Level < 999 and page.Level or nil,
                selected = st.alPage == i,
                onClick = function() st.alPage = i; U.clearSearch(); U.renderAll() end,
            }
        end
    end
    return rows
end

function View.blocks()
    local U = ui()
    local st = U.state
    if not View.Present() then
        return { U.emptyLine("AtlasLoot is not installed. This tab shows AtlasLoot Continued's loot lists when it is.") }, "AtlasLoot"
    end
    if not atlasLoot() then
        return { U.emptyLine("AtlasLoot is installed but not loaded. Turn it on in the AddOns list, then reload.") }, "AtlasLoot"
    end
    local c = picked()
    if not c then
        if next(loading) then return { U.emptyLine("Loading AtlasLoot's lists...") }, "AtlasLoot" end
        return { U.emptyLine("Pick a list on the left. These are AtlasLoot's own lists, read from the AtlasLoot addon.") }, "AtlasLoot"
    end
    local page = c.items[st.alPage or 1]
    local okPage, pageName = pcall(c.GetNameForItemTable, c, st.alPage or 1, true)
    local blocks = {}
    blocks[#blocks + 1] = U.heading(okPage and pageName or (type(page) == "table" and page.name) or "")
    blocks[#blocks + 1] = U.textLine("|cff9d9d9dFrom AtlasLoot: not checked against Wowhead Forever like the rest of Encore-DB.|r")
    local cells, total = {}, 0
    for _, id in ipairs(itemsOf(page, c)) do
        total = total + 1
        local info = U.itemInfo(id)
        if U.passesInfo(info) then cells[#cells + 1] = U.cellFromInfo(id, info, {}) end
    end
    if total == 0 then
        blocks[#blocks + 1] = U.emptyLine("AtlasLoot has no items on this page yet.")
    elseif #cells == 0 then
        blocks[#blocks + 1] = U.emptyLine(U.filtered)
    else
        blocks[#blocks + 1] = U.grid(cells)
    end
    return blocks, ("AtlasLoot: %s"):format(plural(#cells, "item", "items"))
end
