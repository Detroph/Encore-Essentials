-- Encore-DB, Factions and PvP tabs: reputation and PvP vendors by kind, a vendor's standings under it in the
-- browse list, and its items (faction rewards in groups the player can fold). Moved out of Window.lua (Dec 2026
-- code audit); the shared pieces come from ns.UI (Window.lua).
local _, ns = ...
local U = ns.UI
local state, Loot = U.state, U.loot
local heading, emptyLine, grid = U.heading, U.emptyLine, U.grid
local itemInfo, passesInfo, cellFromInfo = U.itemInfo, U.passesInfo, U.cellFromInfo
local FILTERED = U.filtered
local function clearSearch() U.clearSearch() end
local function renderAll() U.renderAll() end
local function renderLoot(keepScroll) U.renderLoot(keepScroll) end
local coin, standingText, vendorForever = U.coin, U.standingText, U.vendorForever
local VendorView = {}
ns.VendorView = VendorView

local function vendorStandings(vendor)
    local keys, seen = {}, {}
    for _, e in ipairs(vendor.items or {}) do
        local s = e[2]
        if s ~= nil and not seen[s] then
            seen[s] = true
            keys[#keys + 1] = s
        end
    end
    table.sort(keys, function(a, b)
        local ta, tb = type(a), type(b)
        if ta ~= tb then return ta == "number" end
        if ta == "number" then return a < b end
        return (tonumber(a:match("%d+")) or 0) < (tonumber(b:match("%d+")) or 0)
    end)
    return keys
end

-- Browse list groups: { key, text, entries }.
function VendorView.tree(pick, tab)
    local groups = {}
    -- Factions by kind (Layout.lua), PvP by battleground faction; the other side's last, marked.
    local setOn = state.tab == "pvp" and state.pvpSet ~= nil
    for _, g in ipairs(ns.Layout.vendorGroups(Loot.vendors or {}, tab.vendorKind)) do
        local entries = {}
        for _, v in ipairs(g.list) do
            local vendor = Loot.vendors[v]
            entries[#entries + 1] = {
                kind = "leaf", text = ns.Layout.vendorName(vendor), right = tostring(#(vendor.items or {})), pip = vendorForever(vendor),
                selected = not setOn and state.vendor[state.tab] == v,
                onClick = function() state.vendor[state.tab] = v; state.pvpSet = nil; pick() end,
            }
        end
        groups[#groups + 1] = { key = tab.vendorKind .. g.key, text = g.text, entries = entries }
    end
    return groups
end

-- The picked vendor's heading and standings.
function VendorView.sections(rows, tab)
    local v = state.vendor[state.tab]
    local vendor = v and Loot.vendors[v]
    if not vendor then return rows end
    local side = vendor.side == "A" and "Alliance" or vendor.side == "H" and "Horde" or "Both factions"
    rows[#rows + 1] = { kind = "head", title = vendor.name,
        meta = side .. "  ·  " .. (vendor.kind == "pvp" and "PvP rewards" or "Reputation rewards") }
    rows[#rows + 1] = {
        kind = "sec", text = "All standings", sub = #(vendor.items or {}) .. " items", pip = vendorForever(vendor),
        selected = state.standing == nil,
        onClick = function() state.standing = nil; clearSearch(); renderAll() end,
    }
    for _, s in ipairs(vendorStandings(vendor)) do
        local n = 0
        for _, e in ipairs(vendor.items) do if e[2] == s then n = n + 1 end end
        rows[#rows + 1] = {
            kind = "sec", text = standingText(s), sub = n .. (n == 1 and " item" or " items"), selected = state.standing == s,
            onClick = function() state.standing = s; clearSearch(); renderAll() end,
        }
    end
    return rows
end

-- The picked vendor's items at the picked standing.
function VendorView.blocks(tab)
    local blocks = {}
    local v = state.vendor[state.tab]
    local vendor = v and Loot.vendors[v]
    if not vendor then return { emptyLine("No vendors players have seen in WoW Forever yet.") }, "" end
    blocks[#blocks + 1] = heading(vendor.name .. (state.standing ~= nil and (": " .. standingText(state.standing)) or ""))
    local cells, total = {}, 0
    for _, e in ipairs(vendor.items or {}) do
        if state.standing == nil or e[2] == state.standing then
            total = total + 1
            local info = itemInfo(e[1])
            if passesInfo(info) then
                cells[#cells + 1] = cellFromInfo(e[1], info, {
                    cost = e[3] and coin(e[3]), noPrice = true,
                    standing = (state.standing == nil and e[2] ~= nil) and standingText(e[2]) or nil,
                    from = e[4],
                    sortv = { cost = e[3], standing = type(e[2]) == "number" and e[2] or e[2] == "q" and 9 or tonumber(tostring(e[2]):match("%d+") or "") },
                })
            end
        end
    end
    if #cells > 0 and tab.vendorKind == "faction" and ns.VendorGroups then
        -- Reputation rewards in groups (armour, weapons, recipes ...) the player can close and open again.
        for _, g in ipairs(ns.VendorGroups(cells)) do
            local open = state.repOpen[g.key] ~= false
            blocks[#blocks + 1] = {
                kind = "toggle", open = open, text = ("%s (%d)"):format(g.text, #g.cells),
                onClick = function()
                    state.repOpen[g.key] = not open
                    renderLoot(true)
                end,
            }
            if open then
                blocks[#blocks + 1] = grid(g.cells)
                blocks[#blocks].layoutCells = cells -- all groups share one layout
            end
        end
    elseif #cells > 0 then
        blocks[#blocks + 1] = grid(cells)
    else
        blocks[#blocks + 1] = emptyLine(total > 0 and FILTERED or "No items.")
    end
    return blocks, ("%s: %d items shown"):format(vendor.name, #cells)
end
