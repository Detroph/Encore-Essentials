-- Encore-DB, world drops (in the Collections tab, as in AtlasLoot): rare and epic world drops by the level needed
-- to use them. Moved out of Window.lua (Dec 2026 code audit); the shared pieces come from ns.UI (Window.lua).
local _, ns = ...
local U = ns.UI
local state = U.state
local heading, emptyLine, grid = U.heading, U.emptyLine, U.grid
local itemInfo, passesInfo, cellFromInfo = U.itemInfo, U.passesInfo, U.cellFromInfo
local FILTERED = U.filtered
local function clearSearch() U.clearSearch() end
local function renderAll() U.renderAll() end
local World = U.world
local WorldView = {}
ns.WorldView = WorldView

-- The level bands under the picked kind of world drop.
function WorldView.sections(rows)
    rows[#rows + 1] = { kind = "head", title = World.catText(state.worldQuality), meta = "Dropped by creatures in the open world, by the level needed to use them" }
    for b, band in ipairs(World.bands) do
        local n = #World.items(state.worldQuality, b)
        if n > 0 then
            rows[#rows + 1] = {
                kind = "sec", text = band.text, sub = n .. (n == 1 and " item" or " items"), selected = state.band == b,
                onClick = function() state.band = b; clearSearch(); renderAll() end,
            }
        end
    end
    return rows
end

-- One level band's items.
function WorldView.blocks(tab)
    local blocks = {}
    local band = World.bands[state.band]
    local list = band and World.items(state.worldQuality, state.band) or {}
    if #list == 0 then -- nothing in this level range: show the first one with items
        for b in ipairs(World.bands) do
            if #World.items(state.worldQuality, b) > 0 then state.band, band, list = b, World.bands[b], World.items(state.worldQuality, b); break end
        end
    end
    if #list == 0 then return { emptyLine("No world drops recorded in WoW Forever yet.") }, tab.text end
    local title = World.catText(state.worldQuality)
    blocks[#blocks + 1] = heading(title .. ", " .. band.text:lower())
    local cells, total = {}, 0
    for _, id in ipairs(list) do
        total = total + 1
        local info = itemInfo(id)
        if passesInfo(info) then cells[#cells + 1] = cellFromInfo(id, info) end
    end
    if #cells > 0 then
        blocks[#blocks + 1] = grid(cells)
    else
        blocks[#blocks + 1] = emptyLine(total > 0 and FILTERED or "No items.")
    end
    return blocks, ("%s, %s: %d items shown"):format(title, band.text:lower(), #cells)
end
