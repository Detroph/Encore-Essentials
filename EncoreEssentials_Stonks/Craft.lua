-- Encore-Stonks: crafted items and their materials (Det, 2026-12-29). What one craft costs, now and over time, against
-- what it sells for, worked out from the prices Stonks already keeps for every item. The Materials view of the graph
-- panel (Panel.lua) shows one craft; the ones you track are a group on the Watchlist page (WatchView.lua).
-- shortcut: every material is priced as bought, never as crafted; add recipes inside recipes if Det asks for it.
local _, ns = ...
local Stonks = ns.Stonks
local Craft = {}
Stonks.Craft = Craft

local CUT = 0.95 -- what the auction house leaves you of a sale

-- { count = items one craft makes, reagents = { item, amount, ... } }, or nil when nothing crafts the item. The amounts
-- come from the game when it gives them, since hotfixes change them, else from the bundled list.
local cache = {}
function Craft.Of(key)
    local id = tonumber(key)
    local data = id and ns.Crafts[id]
    if not data then return nil end
    if cache[id] then return cache[id] end
    local ok, live = pcall(_G.EncoreEssentials.RecipeReagents, data[1])
    live = ok and live or nil
    local c = { count = data[2], reagents = live or { select(3, unpack(data)) } }
    if live then cache[id] = c end -- not loaded yet: ask again next time
    return c
end

-- One craft in numbers, or nil. Each of cost, sale (after the cut) and profit is { last = , avg7 = } in copper, with
-- nothing in it while a price is missing. mats = { { key, n, vendor, last, avg7, total, total7 }, ... }.
function Craft.Numbers(key)
    local c = Craft.Of(key)
    if not c then return nil end
    local out = { count = c.count, mats = {}, cost = { last = 0, avg7 = 0 }, sale = {}, profit = {} }
    for i = 1, #c.reagents, 2 do
        local item, n = c.reagents[i], c.reagents[i + 1]
        local vendor = ns.VendorPrices[item]
        local st = not vendor and Stonks:ItemStats(item) or {}
        local m = { key = tostring(item), n = n, vendor = vendor ~= nil, last = vendor or st.last, avg7 = vendor or st.avg7 }
        m.total, m.total7 = m.last and m.last * n, m.avg7 and m.avg7 * n
        out.cost.last = out.cost.last and m.total and out.cost.last + m.total
        out.cost.avg7 = out.cost.avg7 and m.total7 and out.cost.avg7 + m.total7
        out.mats[#out.mats + 1] = m
    end
    local st = Stonks:ItemStats(key) or {}
    for _, when in ipairs({ "last", "avg7" }) do
        out.sale[when] = st[when] and st[when] * c.count * CUT
        out.profit[when] = out.sale[when] and out.cost[when] and out.sale[when] - out.cost[when]
    end
    return out
end

-- The craft over time, oldest first: { { t, cost, sale }, ... }. A price holds until the item is seen again; cost is
-- missing until every material has been seen once, sale until the crafted item has.
function Craft.Series(key)
    local c = Craft.Of(key)
    if not c then return {} end
    local events, fixed, waiting = {}, 0, 0
    local function add(item, weight)
        local series = Stonks:ItemSeries(item)
        for _, pt in ipairs(series) do events[#events + 1] = { t = pt.t, item = item, v = pt.p * weight } end
    end
    for i = 1, #c.reagents, 2 do
        local item, n = c.reagents[i], c.reagents[i + 1]
        local vendor = ns.VendorPrices[item]
        if vendor then
            fixed = fixed + vendor * n
        else
            waiting = waiting + 1
            add(item, n)
        end
    end
    add(tonumber(key), c.count * CUT)
    table.sort(events, function(a, b) return a.t < b.t end)
    local now, sale, out = {}, nil, {}
    for i, e in ipairs(events) do
        if e.item == tonumber(key) then
            sale = e.v
        else
            if not now[e.item] then waiting = waiting - 1 end
            now[e.item] = e.v
        end
        if not events[i + 1] or events[i + 1].t ~= e.t then
            local cost
            if waiting == 0 then
                cost = fixed
                for _, v in pairs(now) do cost = cost + v end
            end
            out[#out + 1] = { t = e.t, cost = cost, sale = sale }
        end
    end
    return out
end

---------------------------------------------------------------------------
-- Tracked crafts: settings.watch.crafts[itemID] = time added (account-wide, never shared, like the watchlist)
---------------------------------------------------------------------------
function Craft.Tracked(key) return Stonks.Watch.Settings().crafts[tonumber(key)] ~= nil end

function Craft.Track(key, on)
    Stonks.Watch.Settings().crafts[tonumber(key)] = on and time() or nil
    Stonks:OnWatchChanged()
end
