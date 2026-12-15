-- Encore-Stonks: the Deals tab in the auction house (Det, 2026-11-26).
--
-- A tab after Auctionator's tabs lists the listings of the last Auctionator full scan that are
--   * cheaper than a vendor pays for them ("Under vendor price"), or
--   * a chosen percentage (5-90%) under the Stonks 3, 7 or 14-day average ("Under market price").
-- Since 2026-12-07 (Det picked "one list with cards and chips") both kinds are one list, each item once with the
-- reason it is a deal; four cards on top (Every deal, Under vendor price, Under market price, Watchlist) filter it,
-- type chips narrow it, and there are a price limit, "Only what I can use" and a Hide list. The Watchlist card shows
-- the player's watched items (Watch.lua) and does not need a fresh scan.
-- Only a scan under 15 minutes old counts (that is also the full scan cooldown). After that the rows empty and
-- "Requires a fresh Auctionator scan" fills the middle of the tab, with a button that starts one.
-- Clicking a row, or Buy all, opens the buy prompt on the same tab (DealsBuy.lua).
--
-- The tab is made with LibAHTab-1-0, the library Auctionator uses for its own tabs; it comes with Auctionator, so
-- the tab exists only when Auctionator is loaded. The listings come from Auctionator's full scan: its ScanComplete
-- event passes every listing of the scan (Auctionator itself keeps only the lowest price per item). They are kept
-- in memory only, never saved. Averages are worked out from the days before today, so the scan's own low prices
-- don't pull them down; launch week is left out as everywhere in Stonks (Stats.lua).
local _, ns = ...
local Stonks = ns.Stonks
local U = ns.UI
local Deals = {}
Stonks.Deals = Deals

local FRESH_SECONDS = 15 * 60
local SCAN_COOLDOWN = 15 * 60
local PCT_MIN, PCT_MAX, PCT_STEP = 5, 90, 5
local MIN_DAYS = 3
local BUDGET_MS = 12 -- per frame while working out a scan (Det: 12 ms is fine)
local ROW_H = 22
local TAB_ID = "EncoreStonksDeals"
Deals.FRESH_SECONDS, Deals.MIN_DAYS = FRESH_SECONDS, MIN_DAYS

local GetItemInfo = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
local floor, max, min = math.floor, math.max, math.min
local coin, coinShort = U.coin, U.coinShort
local TEAL_SOFT, DIM, INK = U.TEAL_SOFT, U.DIM, U.INK

-- Errors are reported once each in chat (many players have Lua errors hidden).
local reported = {}
local function safe(fn)
    return function(...)
        local ok, err = pcall(fn, ...)
        if not ok and not reported[err] then
            reported[err] = true
            print("|cffd9a066Encore-Stonks|r Deals error: " .. tostring(err))
        end
    end
end
Deals.safe = safe

---------------------------------------------------------------------------
-- Settings (saved in EncoreStonksDB.settings.deals)
---------------------------------------------------------------------------
local function S()
    local s = Stonks:Settings()
    if type(s.deals) ~= "table" then s.deals = {} end
    local d = s.deals
    if d.cards ~= 1 then d.cards, d.mode = 1, "all" end -- 2026-12-07: the cards replace the two mode buttons
    if d.mode ~= "vendor" and d.mode ~= "market" and d.mode ~= "watch" then d.mode = "all" end
    if d.chip ~= "trade" and d.chip ~= "gear" and d.chip ~= "consumable" and d.chip ~= "recipe" and d.chip ~= "grey" then d.chip = "all" end
    if type(d.hidden) ~= "table" then d.hidden = {} end -- [itemID] = true: hidden from Deals (right-click menu)
    d.maxEach = max(0, floor(tonumber(d.maxEach) or 0)) -- copper, 0 = no limit
    d.usable = d.usable == true
    d.showHidden = d.showHidden == true
    local p = tonumber(d.pct) or 30
    d.pct = max(PCT_MIN, min(PCT_MAX, floor(p / PCT_STEP + 0.5) * PCT_STEP))
    if d.avg ~= 3 and d.avg ~= 14 then d.avg = 7 end
    if d.minDays == nil then d.minDays = true end
    d.minProfit = max(0, floor(tonumber(d.minProfit) or 0)) -- copper: minimum gain for all on a row
    if type(d.sortdeals) ~= "table" or not d.sortdeals.id then d.sortdeals = { id = "all", desc = true } end
    if type(d.sortwatch) ~= "table" or not d.sortwatch.id then d.sortwatch = { id = "vs", desc = false } end
    d.sortvendor, d.sortmarket, d.greys, d.gear = nil, nil, nil, nil -- the old per-mode lists
    return d
end
Deals.Settings = S
function Deals.Enabled() return Stonks:Settings().dealsTab ~= false end

---------------------------------------------------------------------------
-- The last full scan
---------------------------------------------------------------------------
-- rows: one per item and unit price: { key, itemID, link, name, quality, icon, classID, unit, qty, auctions,
-- vendor, avg = { [3] =, [7] =, [14] = }, days }. Only rows that are a deal in some mode at some setting are kept.
local scan = { at = nil, rows = {}, busy = false, progress = 0, scanning = false, scanProgress = 0 }
Deals.scan = scan

function Deals.Fresh() return scan.at ~= nil and not scan.busy and time() - scan.at < FRESH_SECONDS end

local function auctionator() return _G.Auctionator end

local function fullScanFrame()
    local A = auctionator()
    return A and A.State and A.State.FullScanFrameRef
end

-- Seconds until Auctionator allows the next full scan (0 when it can start now), or nil without Auctionator.
function Deals.ScanWait()
    local A = auctionator()
    if not (A and A.SavedState) then return nil end
    local last = A.SavedState.TimeOfLastReplicateScan
    if not last then return 0 end
    return max(0, SCAN_COOLDOWN - (time() - last))
end

function Deals.CanScan()
    local f = fullScanFrame()
    if not (f and f.InitiateScan) then return false end
    if f.CanInitiate then
        local ok, can = pcall(f.CanInitiate, f)
        return ok and can and true or false
    end
    return (Deals.ScanWait() or 0) == 0
end

-- As Auctionator's own scan button does: Auctionator starts the full scan, or says in chat when the next one is
-- allowed. The click always reaches Auctionator, so it never looks like nothing happened.
function Deals.StartScan()
    local f = fullScanFrame()
    if f and f.InitiateScan then
        f:InitiateScan()
        if f.inProgress then scan.scanning, scan.scanProgress = true, math.max(scan.scanProgress or 0, 0.1) end
    else
        print("|cffd9a066Encore-Stonks|r Auctionator's full scan isn't ready: turn Auctionator on, then close and open the auction house.")
    end
end

-- The player's own listings are left out. On WoW Forever UnitName returns first name and surname apart.
local function myNames()
    local name, second = UnitName("player")
    local full = name
    if second and second ~= "" then
        local c = Constants and Constants.CharacterNameSeparatorConsts
        full = name .. (c and c.CHARACTERNAME_SURNAME_SEPARATOR or " ") .. second
    end
    return name, full
end

local GEAR = { [2] = true, [4] = true }

-- Stonks keys are Auctionator's database keys: the item ID, or "gr:<id>:<n>" for random-suffix gear.
local function keyFor(itemID, link, classID)
    if GEAR[classID] and link then
        local A = auctionator()
        local fn = A and A.Utilities and A.Utilities.DBKeyFromLink
        if fn then
            local got
            pcall(fn, link, function(keys) got = type(keys) == "table" and keys[1] or nil end)
            if got then return tostring(got) end
        end
    end
    return tostring(itemID)
end

local function averagesFor(key, today)
    local ok, st = pcall(Stonks.ItemStats, Stonks, key, nil, today)
    if not ok or not st then return nil end
    return { [3] = st.avg3, [7] = st.avg7, [14] = st.avg14 }, st.days or 0
end

-- Works through the scan a few milliseconds per frame: listings grouped by item and price, then the averages of
-- each item, then only the possible deals are kept.
local worker
-- data is Auctionator's list of listings, or nil with count and get(i) reading the game's replicate list directly.
local function process(data, count, get)
    if worker then worker:Cancel(); worker = nil end
    scan.busy, scan.progress = true, 0
    scan.rows = {}
    if Deals.Refresh then Deals.Refresh() end

    local first, full = myNames()
    local groups, list, keys, seenKey, missing = {}, {}, {}, {}, {}
    local n, i, k = count or #data, 1, 1
    local stats = {}
    local today = Stonks.DayNumber(time())

    local function addListing(e)
        local info = e and e.replicateInfo
        if type(info) ~= "table" then return end
        local qty, buyout, itemID = info[3], info[10], info[17]
        if not (qty and qty > 0 and buyout and buyout > 0 and itemID) then return end
        local owner = info[14]
        if owner and (owner == first or owner == full) then return end
        local _, _, _, _, _, _, _, _, _, _, sell, classID = GetItemInfo(itemID)
        if sell == nil then missing[itemID] = true end
        local link = e.itemLink
        -- Only weapons and armour need the link (random-suffix keys); the rest skip that call per listing.
        if not link and e.index and GEAR[classID] and C_AuctionHouse.GetReplicateItemLink then
            link = C_AuctionHouse.GetReplicateItemLink(e.index)
        end
        local key = keyFor(itemID, link, classID)
        local unit = buyout / qty
        local gk = key .. "@" .. floor(unit * 100 + 0.5)
        local g = groups[gk]
        if g then
            g.qty, g.auctions = g.qty + qty, g.auctions + 1
            return
        end
        g = {
            key = key, itemID = itemID, link = link, name = info[1], icon = info[2], quality = info[4],
            classID = classID, unit = unit, qty = qty, auctions = 1, vendor = sell,
        }
        groups[gk] = g
        list[#list + 1] = g
        if not seenKey[key] then seenKey[key] = true; keys[#keys + 1] = key end
    end

    local function finish()
        if worker then worker:Cancel(); worker = nil end
        local rows = {}
        local lowest = 1 - PCT_MIN / 100
        for _, g in ipairs(list) do
            if g.vendor == nil and missing[g.itemID] then
                local _, _, _, _, _, _, _, _, _, _, sell, classID = GetItemInfo(g.itemID)
                g.vendor, g.classID = sell, g.classID or classID
            end
            -- The game sends -1 for an item it hadn't loaded when the scan arrived; ask again now.
            if not (type(g.quality) == "number" and g.quality >= 0) then
                g.quality = C_Item and C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(g.itemID) or nil
            end
            local st = stats[g.key]
            if st then g.avg, g.days = st.avg, st.days end
            local vendorDeal = g.vendor and g.vendor > 0 and g.unit < g.vendor
            local marketDeal = false
            if g.avg then
                for _, a in pairs(g.avg) do
                    if a and a > 0 and g.unit <= a * lowest then marketDeal = true end
                end
            end
            local watched = Stonks.Watch and Stonks.Watch.Get(g.itemID)
            if vendorDeal or marketDeal or watched then
                if not g.name or g.name == "" then g.name = nil end
                rows[#rows + 1] = g
            end
        end
        scan.rows, scan.listings = rows, n
        scan.at = scan.scanTime or time()
        scan.scanTime = nil
        -- Kept in the saved settings so a /reload within the 15 minutes shows the same deals (only the deals,
        -- never the whole scan; cleared once they are too old).
        S().last = { at = scan.at, listings = n, packed = Deals.Pack(rows) }
        scan.busy, scan.progress = false, 1
        if Deals.Refresh then Deals.Refresh() end
    end

    worker = C_Timer.NewTicker(0, safe(function()
        local t0 = debugprofilestop()
        while i <= n do
            addListing(get and get(i) or data[i])
            i = i + 1
            if debugprofilestop() - t0 > BUDGET_MS then
                scan.progress = 0.5 * i / max(1, n)
                if Deals.Progress then Deals.Progress() end
                return
            end
        end
        if next(missing) and k == 1 then
            for id in pairs(missing) do
                if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
            end
        end
        while k <= #keys do
            local key = keys[k]
            k = k + 1
            local avg, days = averagesFor(key, today)
            if avg then stats[key] = { avg = avg, days = days } end
            if debugprofilestop() - t0 > BUDGET_MS then
                scan.progress = 0.5 + 0.5 * k / max(1, #keys)
                if Deals.Progress then Deals.Progress() end
                return
            end
        end
        finish()
    end))
end

---------------------------------------------------------------------------
-- The full scan's listings, read straight from the game when the auction house sends them (the same list
-- Auctionator reads), so Deals fills even if Auctionator's own events don't reach Stonks.
---------------------------------------------------------------------------
-- One table reused for every listing: addListing copies what it keeps, so a scan of 100,000 listings no longer
-- leaves 200,000 throwaway tables for the garbage collector.
local entry = { replicateInfo = {}, index = 0 }
local function replicateEntry(i)
    local t = entry.replicateInfo
    t[1], t[2], t[3], t[4], t[5], t[6], t[7], t[8], t[9], t[10], t[11], t[12], t[13], t[14], t[15], t[16], t[17], t[18] =
        C_AuctionHouse.GetReplicateItemInfo(i - 1)
    entry.index = i - 1
    return entry
end

local function readReplicate()
    local CAH = C_AuctionHouse
    if not (CAH and CAH.GetNumReplicateItems and CAH.GetReplicateItemInfo) then return false end
    local n = CAH.GetNumReplicateItems() or 0
    if n <= 0 then return false end
    scan.scanning, scan.ownAt = false, time()
    process(nil, n, replicateEntry)
    return true
end

-- The deals kept for a /reload are saved as ONE string (a line per row, tab-separated fields). Saved as tables,
-- 20,000 rows put half a million constants into the saved file and the game refused to load it ("constant table
-- overflow"), which loses all of Stonks' saved data.
local PACK_FIELDS = { "key", "itemID", "link", "name", "icon", "quality", "classID", "unit", "qty", "auctions", "vendor", "days" }
local PACK_NUMBER = { itemID = true, icon = true, quality = true, classID = true, unit = true, qty = true, auctions = true, vendor = true, days = true }
local AVG_DAYS = { 3, 7, 14 }

function Deals.Pack(rows)
    local out, parts = {}, {}
    for r = 1, #rows do
        local row = rows[r]
        local n = 0
        for _, f in ipairs(PACK_FIELDS) do
            local v = row[f]
            n = n + 1
            parts[n] = v == nil and "" or (tostring(v):gsub("[\t\n]", " "))
        end
        for _, d in ipairs(AVG_DAYS) do
            local a = type(row.avg) == "table" and row.avg[d]
            n = n + 1
            parts[n] = a and tostring(a) or ""
        end
        out[r] = table.concat(parts, "\t", 1, n)
    end
    return table.concat(out, "\n")
end

function Deals.Unpack(packed)
    local rows = {}
    for line in packed:gmatch("[^\n]+") do
        local row, i, avg = {}, 0, nil
        for v in (line .. "\t"):gmatch("([^\t]*)\t") do
            i = i + 1
            local f = PACK_FIELDS[i]
            if f then
                if v ~= "" then row[f] = PACK_NUMBER[f] and tonumber(v) or v end
            else
                local d = AVG_DAYS[i - #PACK_FIELDS]
                if d and v ~= "" then avg = avg or {}; avg[d] = tonumber(v) end
            end
        end
        row.avg = avg
        if row.key and row.itemID then rows[#rows + 1] = row end
    end
    return rows
end

-- After a /reload (or reopening the auction house) the game still holds the last full scan's listings. If
-- Auctionator's last full scan is under 15 minutes old, Deals uses it instead of asking for a new one.
function Deals.Restore()
    if scan.at or scan.busy or scan.scanning then return end
    local saved = S().last
    if type(saved) == "table" then
        if type(saved.at) == "number" and time() - saved.at < FRESH_SECONDS and type(saved.packed) == "string" then
            scan.rows, scan.at, scan.listings = Deals.Unpack(saved.packed), saved.at, saved.listings or 0
            return
        end
        S().last = nil
    end
    local A = auctionator()
    local last = A and A.SavedState and A.SavedState.TimeOfLastReplicateScan
    if not last or time() - last >= FRESH_SECONDS then return end
    local f = fullScanFrame()
    if f and f.inProgress then return end -- a scan is on its way; its listings come with REPLICATE_ITEM_LIST_UPDATE
    scan.scanTime = last
    if not readReplicate() then scan.scanTime = nil end
end

local replicateFrame = CreateFrame("Frame")
pcall(replicateFrame.RegisterEvent, replicateFrame, "REPLICATE_ITEM_LIST_UPDATE")
pcall(replicateFrame.RegisterEvent, replicateFrame, "AUCTION_HOUSE_CLOSED")
replicateFrame:SetScript("OnEvent", safe(function(_, event)
    if event == "AUCTION_HOUSE_CLOSED" then
        if scan.scanning then scan.scanning = false end
        return
    end
    -- The event can come more than once for one scan; read it once.
    if scan.ownAt and time() - scan.ownAt < 60 then return end
    readReplicate()
end))

---------------------------------------------------------------------------
-- Auctionator's full scan events
---------------------------------------------------------------------------
local listening
local function listen()
    if listening then return end
    local A = auctionator()
    local ev = A and A.FullScan and A.FullScan.Events
    if not (ev and A.EventBus and A.EventBus.Register and ev.ScanComplete) then return end
    local names = {}
    for _, e in ipairs({ ev.ScanStart, ev.ScanProgress, ev.ScanComplete, ev.ScanFailed }) do
        if e then names[#names + 1] = e end
    end
    local listener = {}
    listener.ReceiveEvent = safe(function(_, name, arg)
        if name == ev.ScanStart then
            scan.scanning, scan.scanProgress = true, 0
        elseif name == ev.ScanProgress then
            scan.scanning, scan.scanProgress = true, tonumber(arg) or scan.scanProgress
            if Deals.Progress then Deals.Progress() end
            return
        elseif name == ev.ScanFailed then
            scan.scanning = false
        elseif name == ev.ScanComplete then
            scan.scanning = false
            -- Already read from the game when the listings arrived; otherwise use Auctionator's list.
            if not (scan.ownAt and time() - scan.ownAt < 300) and type(arg) == "table" then process(arg) end
        end
        if Deals.Refresh then Deals.Refresh() end
    end)
    listening = pcall(A.EventBus.Register, A.EventBus, listener, names)
end

---------------------------------------------------------------------------
-- Which rows are deals (Det, 2026-12-07: one list, every deal once with the reason it is a deal)
---------------------------------------------------------------------------
local function under(row, avgDays)
    local a = row.avg and row.avg[avgDays]
    if not a or a <= 0 then return nil end
    return (a - row.unit) / a * 100
end
Deals.Under = under

local function vendorDeal(row) return row.vendor ~= nil and row.vendor > 0 and row.unit < row.vendor end
local function marketDeal(row, s)
    local u = under(row, s.avg)
    if not u or u < s.pct then return false end
    if s.minDays and (row.days or 0) < MIN_DAYS then return false end
    return true
end
local function gainFor(row, kind, s)
    if kind == "vendor" then return row.vendor - row.unit end
    return row.avg[s.avg] - row.unit
end
-- How far under its reference price (vendor price or market average) a row is, in percent.
local function pctFor(row, kind, s)
    if kind == "vendor" then return (row.vendor - row.unit) / row.vendor * 100 end
    return under(row, s.avg)
end

-- The row's kind of deal ("vendor" or "market") and its gain per item; the better one when both apply. With card
-- "vendor" or "market" only that kind counts.
function Deals.Kind(row, card)
    local s = S()
    local v = (card == nil or card == "all" or card == "vendor") and vendorDeal(row)
    local m = (card == nil or card == "all" or card == "market") and marketDeal(row, s)
    local vg = v and gainFor(row, "vendor", s) or nil
    local mg = m and gainFor(row, "market", s) or nil
    if vg and (not mg or vg >= mg) then return "vendor", vg end
    if mg then return "market", mg end
    return nil
end

-- The highest price per item the buy prompt may pay, whether it must stay strictly below it, and the price the
-- gain is counted from. mode: "vendor", "market", "watch", or "mixed" (each row's own kind).
function Deals.Limit(row, mode)
    local s = S()
    if mode == "mixed" then mode = row.kind or Deals.Kind(row) end
    if mode == "vendor" then return row.vendor, true, row.vendor end
    if mode == "watch" then
        local t = Stonks.Watch and Stonks.Watch.Target(row.itemID)
        return t, true, t
    end
    local a = row.avg and row.avg[s.avg]
    if not a then return nil end
    return floor(a * (1 - s.pct / 100)), false, a
end

-- Type chips
local CHIPS = {
    { "all", "All" }, { "trade", "Trade goods" }, { "gear", "Weapons and armour" }, { "consumable", "Consumables" },
    { "recipe", "Recipes" }, { "grey", "Grey items" },
}
local function chipMatch(row, chip)
    if chip == "all" then return true end
    local q, c = row.quality, row.classID
    if chip == "grey" then return q == 0 end
    if chip == "gear" then return GEAR[c] == true and q ~= 0 end
    if chip == "trade" then return c == 7 end
    if chip == "consumable" then return c == 0 end
    if chip == "recipe" then return c == 9 end
    return true
end

-- "Only what I can use": gear and recipes above the player's level, or that the game says the player can't use.
local usableCache = {}
local function usable(row)
    if not (GEAR[row.classID] or row.classID == 9) or not row.itemID then return true end
    local v = usableCache[row.itemID]
    if v == nil then
        local name, _, _, _, minLevel = GetItemInfo(row.itemID)
        if not name then return true end -- not loaded yet: shown until it is
        v = (minLevel or 0) <= (UnitLevel("player") or 1)
        if v and C_PlayerInfo and C_PlayerInfo.CanUseItem then
            local ok, can = pcall(C_PlayerInfo.CanUseItem, row.itemID)
            if ok and can == false then v = false end
        end
        usableCache[row.itemID] = v
    end
    return v
end
Deals.usableCache = usableCache

-- Whether a row shows under a card, with its kind and gain each. Search is lower case.
function Deals.Matches(row, card, search)
    local s = S()
    if search and search ~= "" and not (row.name or ""):lower():find(search, 1, true) then return false end
    if not chipMatch(row, s.chip) then return false end
    if s.hidden[row.itemID] and not s.showHidden then return false end
    if s.maxEach > 0 and row.unit > s.maxEach then return false end
    if s.usable and not usable(row) then return false end
    local kind, gain = Deals.Kind(row, card)
    if not kind then return false end
    if s.minProfit > 0 and gain * row.qty < s.minProfit then return false end
    return true, kind, gain
end

---------------------------------------------------------------------------
-- The tab
---------------------------------------------------------------------------
local tab, results, overlay, heads, cards, chips = nil, nil, nil, {}, {}, {}
local ctrl = {}
local searchBox, hiddenCheck, marketText
local statusText, sumText, scanText, cdText, scanButton, buyAllButton
local shownRows, shownListings = {}, {}
Deals.expanded = {} -- [itemID] = true while that item's group shows its listings

local COLS = {
    deals = {
        { id = "qty", label = "Qty", width = 40, desc = true, tip = "How many are listed (at all prices, on an item's row)." },
        { id = "unit", label = "Buyout each", width = 88, tip = "Buyout price per item (the cheapest, on an item's row)." },
        { id = "why", label = "Why it is a deal", width = 196, align = "LEFT", desc = true,
          tip = "Under vendor price: a vendor pays more than the buyout. Under market: how far the buyout is below the Stonks average. Sorts by how far under it is." },
        { id = "gain", label = "Gain each", width = 80, desc = true, tip = "Vendor price or market average minus the buyout, per item." },
        { id = "all", label = "Gain for all", width = 88, desc = true, tip = "Gain each times the number listed at that price." },
    },
    watch = {
        { id = "target", label = "Your price", width = 84, desc = true, tip = "Alert when a listing is under this price." },
        { id = "low", label = "Lowest seen", width = 84, tip = "The latest lowest price Stonks saw: your full scans and searches, or a guild scan." },
        { id = "vs", label = "vs yours", width = 58, tip = "Lowest seen against your price." },
        { id = "avg", label = "7-day avg", width = 80, desc = true, tip = "Stonks 7-day average." },
        { id = "listed", label = "Under yours", width = 70, desc = true, tip = "How many are listed under your price in the last full scan (it must be under 15 minutes old)." },
        { id = "seen", label = "Seen", width = 150, align = "LEFT", desc = true, tip = "When and where Stonks last saw a price for it." },
    },
}
-- x offsets from the right edge, right-aligned columns
for _, cols in pairs(COLS) do
    local x = -6
    for i = #cols, 1, -1 do
        cols[i].point, cols[i].x = "RIGHT", x
        x = x - cols[i].width - 8
    end
    table.insert(cols, 1, { id = "name", label = "Item", point = "LEFT", x = 42, width = 200, tip = "Item name, coloured by quality." })
end

-- One list row per item (Det, 2026-11-30): every price of an item, and every random suffix of a weapon or armour
-- piece, sits in one group row. Clicking the group shows its listings under it. A group of one listing stands
-- for that listing. Group fields: qty (all listed), unit (cheapest), best (its best listing), gain/pct (the best),
-- total (all listings).
local function solo(row)
    if row.isGroup and #row.children == 1 then return row.children[1] end
    return row
end

local function value(row, id)
    row = solo(row)
    if row.isWatch then
        if id == "name" then return row.name or "" end
        if id == "target" then return row.target end
        if id == "low" then return row.low end
        if id == "vs" then return row.vs end
        if id == "avg" then return row.avg7 end
        if id == "listed" then return row.listed end
        if id == "seen" then return row.seenAt end
        return nil
    end
    if id == "name" then return row.name or "" end
    if id == "qty" then return row.qty end
    if id == "unit" then return row.unit end
    if id == "why" then return row.pct end
    if id == "gain" then return row.gain end
    if id == "all" then return row.total end
end
Deals.Value = value

local function hm(t) return date("%H:%M", t) end
local function seenText(seen)
    if not seen then return "|cff6f6457Not seen yet|r" end
    local today = date("%Y%m%d") == date("%Y%m%d", seen.at)
    local when = today and hm(seen.at) or date("%d %b %H:%M", seen.at)
    if seen.src == "guild" then
        local who = seen.who and Ambiguate and Ambiguate(seen.who, "short") or seen.who or "?"
        return when .. "  |cff9a8a72guild, " .. who .. "|r"
    end
    return when .. "  |cff9a8a72you|r"
end

local function whyText(row)
    local s = S()
    if not row.kind then return "" end
    if row.kind == "vendor" then return "|cffd6aa7cVendor pays|r " .. coinShort(row.vendor) end
    return ("|cff7ad1cc%d%% under|r %d-day avg %s"):format(floor((row.pct or 0) + 0.5), s.avg, coinShort(row.avg and row.avg[s.avg]))
end

local function cellText(row, id)
    row = solo(row)
    if row.isWatch then
        if id == "target" then return row.target and coinShort(row.target) or "|cff6f6457no average yet|r" end
        if id == "low" then return row.low and coinShort(row.low) or "|cff6f6457-|r" end
        if id == "vs" then
            if not row.vs then return "" end
            local v = floor(row.vs + 0.5)
            return (v < 0 and "|cff7ad1cc" or "|cffd6aa7c") .. (v > 0 and "+" or "") .. v .. "%|r"
        end
        if id == "avg" then return row.avg7 and coinShort(row.avg7) or "-" end
        if id == "listed" then
            if row.listed == nil then return "|cff6f6457-|r" end
            return row.listed > 0 and ("|cff7ad1cc" .. row.listed .. "|r") or "|cff6f64570|r"
        end
        if id == "seen" then return seenText(row.seen) end
        return ""
    end
    if id == "qty" then return tostring(row.qty) end
    if id == "unit" then
        if row.isGroup then return "|cff9a8a72from|r " .. coinShort(row.unit) end
        return coinShort(row.unit)
    end
    if id == "why" then return whyText(row.isGroup and row.best or row) end
    if id == "gain" then return row.gain and ("|cff7ad1cc" .. coinShort(row.gain) .. "|r") or "-" end
    if id == "all" then return row.total and ("|cff7ad1cc" .. coinShort(row.total) .. "|r") or "-" end
    return ""
end

local function dealLines(tt, row)
    local s = S()
    if row.kind == "vendor" then
        tt:AddDoubleLine("Vendor pays", coin(row.vendor), 1, 0.82, 0, 1, 1, 1)
        tt:AddDoubleLine("Profit each", coin(row.vendor - row.unit), TEAL_SOFT[1], TEAL_SOFT[2], TEAL_SOFT[3], 1, 1, 1)
    elseif row.kind == "market" then
        tt:AddDoubleLine("Stonks " .. s.avg .. "-day average", coin(row.avg and row.avg[s.avg]), 1, 0.82, 0, 1, 1, 1)
        local u = under(row, s.avg)
        if u then tt:AddLine(("%d%% under the market average"):format(floor(u + 0.5)), TEAL_SOFT[1], TEAL_SOFT[2], TEAL_SOFT[3]) end
        tt:AddLine(("3-day %s   7-day %s   14-day %s"):format(coinShort(row.avg and row.avg[3]), coinShort(row.avg and row.avg[7]), coinShort(row.avg and row.avg[14])), DIM[1], DIM[2], DIM[3])
        local d = row.days or 0
        if d < MIN_DAYS then tt:AddLine(("Prices on %d day%s only"):format(d, d == 1 and "" or "s"), 0.92, 0.58, 0.22)
        else tt:AddLine(("Prices on %d days"):format(d), DIM[1], DIM[2], DIM[3]) end
    end
end

local function groupTooltip(tt, g)
    local first = g.children[1]
    if g.kinds == 1 and first.link then tt:SetHyperlink(first.link)
    elseif g.itemID then tt:SetItemByID(g.itemID) else tt:SetText(g.name or "?") end
    local auctions = 0
    for _, c in ipairs(g.children) do auctions = auctions + (c.auctions or 1) end
    tt:AddLine(" ")
    tt:AddDoubleLine(("%d listed (%d auction%s)"):format(g.qty, auctions, auctions == 1 and "" or "s"),
        "from " .. coin(g.unit) .. " each", 1, 1, 1, 1, 1, 1)
    if g.kinds > 1 then
        tt:AddLine(("%d kinds (random suffixes), %d prices"):format(g.kinds, #g.children), DIM[1], DIM[2], DIM[3])
    else
        tt:AddLine(("%d different prices"):format(#g.children), DIM[1], DIM[2], DIM[3])
    end
    dealLines(tt, g.best)
    tt:AddDoubleLine("Gain for all " .. g.qty, coin(g.total), TEAL_SOFT[1], TEAL_SOFT[2], TEAL_SOFT[3], 1, 1, 1)
    tt:AddLine((g.open and "Click to hide the listings." or "Click to show the listings."), DIM[1], DIM[2], DIM[3])
    tt:AddLine("Right-click for buying, watching and hiding.", DIM[1], DIM[2], DIM[3])
end

local function watchTooltip(tt, row)
    if row.itemID then tt:SetItemByID(row.itemID) else tt:SetText(row.name or "?") end
    tt:AddLine(" ")
    if row.listed and row.listed > 0 then
        tt:AddLine(("%d listed under your price in the last full scan."):format(row.listed), TEAL_SOFT[1], TEAL_SOFT[2], TEAL_SOFT[3])
        tt:AddLine("Click to buy them.", DIM[1], DIM[2], DIM[3])
    else
        tt:AddLine("Click to change your price.", DIM[1], DIM[2], DIM[3])
    end
    tt:AddLine("Right-click for more.", DIM[1], DIM[2], DIM[3])
end

local function rowTooltip(tt, self)
    local row = self.row and solo(self.row)
    if not row then return end
    if row.isWatch then return watchTooltip(tt, row) end
    if row.isGroup then return groupTooltip(tt, row) end
    if row.link then tt:SetHyperlink(row.link) elseif row.itemID then tt:SetItemByID(row.itemID) else tt:SetText(row.name or "?") end
    tt:AddLine(" ")
    tt:AddDoubleLine(("%d listed (%d auction%s)"):format(row.qty, row.auctions or 1, (row.auctions or 1) == 1 and "" or "s"), coin(row.unit) .. " each", 1, 1, 1, 1, 1, 1)
    dealLines(tt, row)
    if row.gain then tt:AddDoubleLine("Gain for all " .. row.qty, coin(row.gain * row.qty), TEAL_SOFT[1], TEAL_SOFT[2], TEAL_SOFT[3], 1, 1, 1) end
    tt:AddLine("Click to buy. Right-click for watching and hiding.", DIM[1], DIM[2], DIM[3])
    tt:AddLine("Shift-click to link it in chat.", DIM[1], DIM[2], DIM[3])
end

local function linkOfRow(row)
    local first = row.isGroup and row.children[1] or row
    local link = (not row.isGroup or row.kinds == 1) and first.link or nil
    return link or (row.itemID and select(2, GetItemInfo(row.itemID)))
end

local function buyMode(card) return (card == "vendor" or card == "market") and card or "mixed" end

-- Right-click menu on a deal or a watchlist row (the game's own menus, as the Encore minimap menu)
local function rowMenu(btn, row)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return false end
    local W = Stonks.Watch
    local s = S()
    local id = row.itemID
    GameTooltip:Hide()
    MenuUtil.CreateContextMenu(btn, function(_, root)
        root:CreateTitle(row.isGroup and Deals.GroupName(row) or Deals.RowName(row))
        if row.isWatch then
            if row.listings and #row.listings > 0 then
                root:CreateButton("Buy the ones under your price", function() Deals.OpenBuy(row.listings, "watch") end)
            end
            root:CreateButton("Change your price...", function() W.Edit(id) end)
            root:CreateButton("Stop watching", function() W.Remove(id) end)
        else
            root:CreateButton("Buy", function() Deals.OpenBuy(row.isGroup and row.children or { row }, buyMode(s.mode)) end)
            if W then
                root:CreateButton(W.Get(id) and "Change your watch price..." or "Watch this item...", function() W.Edit(id) end)
            end
            if s.hidden[id] then
                root:CreateButton("Show in Deals again", function() s.hidden[id] = nil; Deals.Refresh() end)
            else
                root:CreateButton("Hide from Deals", function() s.hidden[id] = true; Deals.Refresh() end)
            end
        end
        root:CreateDivider()
        if Stonks.ShowItem then root:CreateButton("Show its graph", function() Stonks:ShowItem(row.key or tostring(id), { follow = true }) end) end
        local link = linkOfRow(row)
        if link and ChatEdit_InsertLink then root:CreateButton("Link in chat", function() ChatEdit_InsertLink(link) end) end
    end)
    return true
end

local function initRow(btn)
    if btn.built then return end
    btn.built = true
    btn:SetHeight(ROW_H)
    btn.stripe = btn:CreateTexture(nil, "BACKGROUND")
    btn.stripe:SetAllPoints()
    btn.stripe:SetColorTexture(1, 1, 1, 0.03)
    btn.mark = btn:CreateTexture(nil, "ARTWORK")
    btn.mark:SetPoint("TOPLEFT", 0, -2)
    btn.mark:SetPoint("BOTTOMLEFT", 0, 2)
    btn.mark:SetWidth(3)
    btn.mark:SetColorTexture(TEAL_SOFT[1], TEAL_SOFT[2], TEAL_SOFT[3], 0.9)
    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.9, 0.6, 0.08)
    btn.expand = btn:CreateTexture(nil, "ARTWORK")
    btn.expand:SetSize(12, 12)
    btn.expand:SetPoint("LEFT", 4, 0)
    btn.icon = btn:CreateTexture(nil, "ARTWORK")
    btn.icon:SetSize(18, 18)
    btn.icon:SetPoint("LEFT", 18, 0)
    btn.name = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    btn.name:SetPoint("LEFT", btn.icon, "RIGHT", 6, 0)
    btn.name:SetJustifyH("LEFT")
    btn.name:SetWordWrap(false)
    btn.cells = {}
    for i = 1, 6 do
        local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetJustifyH("RIGHT")
        fs:SetWordWrap(false)
        btn.cells[i] = fs
    end
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:SetScript("OnClick", safe(function(self, mouse)
        local row = self.row and solo(self.row)
        if not row then return end
        local link = linkOfRow(row)
        if IsModifiedClick("CHATLINK") and link then
            if ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
            return
        end
        if mouse == "RightButton" and rowMenu(self, row) then return end
        local first = row.isGroup and row.children[1] or row
        if Stonks.ShowItem and ((Stonks.AHGraphOn and Stonks:AHGraphOn()) or (Stonks.PanelShown and Stonks:PanelShown())) then
            Stonks:ShowItem(first.key or tostring(row.itemID), { follow = true })
        end
        if row.isWatch then
            if row.listings and #row.listings > 0 then Deals.OpenBuy(row.listings, "watch")
            elseif Stonks.Watch then Stonks.Watch.Edit(row.itemID) end
            return
        end
        local mode = buyMode(S().mode)
        if row.isGroup then
            if mouse == "RightButton" then
                Deals.OpenBuy(row.children, mode) -- no menu system: right-click buys, as before
            else
                Deals.expanded[row.id] = not Deals.expanded[row.id] or nil
                Deals.Refresh()
            end
            return
        end
        Deals.OpenBuy({ row }, mode)
    end))
    U.tooltip(btn, rowTooltip)
end

-- The scan often names only the items the game already had loaded; the rest arrive empty. Their names are asked
-- for here and the list redraws once (coalesced) when the game sends them.
local nameWait = CreateFrame("Frame")
local namePending
nameWait:SetScript("OnEvent", function()
    if namePending then return end
    namePending = true
    C_Timer.After(0.3, function()
        namePending = false
        if Deals.Refresh then Deals.Refresh() end
    end)
end)

function Deals.RowName(row)
    if row.name and row.name ~= "" then return row.name end
    local name = row.itemID and GetItemInfo(row.itemID)
    if name then
        local suffix = tostring(row.key or ""):match("^gr:%d+:(.+)$")
        row.name = suffix and (name .. " " .. suffix) or name
        if row.quality == nil or row.quality < 0 then
            row.quality = C_Item and C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(row.itemID) or row.quality
        end
        if row.icon == nil and C_Item and C_Item.GetItemIconByID then row.icon = C_Item.GetItemIconByID(row.itemID) end
        return row.name
    end
    if row.itemID then
        if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, row.itemID) end
        nameWait:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    end
    return "|cff808080Loading...|r"
end

-- The group's name: the item's own name without a random suffix when it has several kinds.
function Deals.GroupName(g)
    if g.isWatch then return Deals.RowName(g) end
    local first = g.children[1]
    if g.kinds == 1 then return Deals.RowName(first) end
    local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(g.itemID)
    if not name and g.itemID then name = GetItemInfo(g.itemID) end
    if not name then return Deals.RowName(first) end
    return name .. " |cff9a8a72of the ...|r"
end

local function fillRow(btn, row)
    initRow(btn)
    btn.row = row
    local cols = row.isWatch and COLS.watch or COLS.deals
    btn.stripe:SetShown(row.index % 2 == 0)
    local shown = solo(row)
    local child = row.parent ~= nil
    local multi = row.isGroup and #row.children > 1
    btn.expand:SetShown(multi)
    if multi then
        btn.expand:SetTexture(Deals.expanded[row.id] and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
    end
    btn.icon:ClearAllPoints()
    btn.icon:SetPoint("LEFT", child and 34 or 18, 0)
    btn.icon:SetSize(child and 14 or 18, child and 14 or 18)
    local first = shown.isGroup and shown.children[1] or shown
    btn.icon:SetTexture(first.icon or U.itemIcon(first.key or tostring(first.itemID)))
    local W = Stonks.Watch
    local watched = not row.isWatch and W and W.Get(row.itemID)
    local tag = (watched and "  |cff7ad1cc(watched)|r" or "") .. (S().hidden[row.itemID] and "  |cff9a8a72(hidden)|r" or "")
    if row.isWatch then
        btn.name:SetText(Deals.RowName(row))
    elseif shown.isGroup then
        btn.name:SetText(Deals.GroupName(shown) .. ("  |cff9a8a72(%d)|r"):format(#shown.children) .. tag)
    elseif child and row.parent.kinds == 1 then
        btn.name:SetText(("|cffc8bca8%d auction%s|r"):format(row.auctions or 1, (row.auctions or 1) == 1 and "" or "s"))
    else
        btn.name:SetText(Deals.RowName(shown) .. tag)
    end
    btn.mark:SetShown((row.isWatch and row.hit) or (watched and not child) or false)
    local r, g, b = 1, 1, 1
    local q = first.quality
    if type(q) == "number" and q >= 0 and C_Item and C_Item.GetItemQualityColor then
        local ok, qr, qg, qb = pcall(C_Item.GetItemQualityColor, q)
        if ok and qr then r, g, b = qr, qg, qb end
    end
    btn.name:SetTextColor(r, g, b)
    btn.name:SetPoint("RIGHT", btn, "RIGHT", cols[2].x - cols[2].width - 8, 0)
    for i = 1, 6 do
        local c = cols[i + 1]
        local fs = btn.cells[i]
        if c then
            fs:ClearAllPoints()
            fs:SetPoint("RIGHT", btn, "RIGHT", c.x, 0)
            fs:SetWidth(c.width)
            fs:SetJustifyH(c.align or "RIGHT")
            fs:SetText(cellText(row, c.id))
            fs:Show()
        else
            fs:Hide()
        end
    end
end

local function ago(sec)
    local m = floor(sec / 60)
    if m < 1 then return "just now" end
    if m < 60 then return m .. " min ago" end
    return ("%d h %d min ago"):format(floor(m / 60), m % 60)
end
local function clock(sec) return ("%d:%02d"):format(floor(sec / 60), sec % 60) end

-- The big message over the empty list: no Auctionator, scanning, working out, or the scan is too old.
local function updateOverlay()
    if not overlay then return end
    local fresh = Deals.Fresh()
    local watch = S().mode == "watch"
    overlay:SetShown(not fresh and not watch)
    if fresh or watch then return end
    local big, showButton = "Requires a fresh Auctionator scan", true
    local sub
    if not fullScanFrame() then
        big, sub, showButton = "Requires Auctionator", "The deals come from Auctionator's full scan of the auction house. Turn Auctionator on and open the auction house again.", false
    elseif scan.scanning then
        big, showButton = "Scanning the auction house", false
        sub = ("Auctionator is scanning: %d%%. The deals show when it finishes."):format(floor((scan.scanProgress or 0) * 100))
    elseif scan.busy then
        big, showButton = "Working out the deals", false
        sub = ("%d%% done."):format(floor((scan.progress or 0) * 100))
    elseif scan.at then
        sub = ("Last full scan %s, |cffeb9339%s|r. Deals only show from a full scan in the last %d minutes, because older listings are often bought already."):format(hm(scan.at), ago(time() - scan.at), FRESH_SECONDS / 60)
    else
        sub = ("No full scan since you logged in. Deals only show from a full scan in the last %d minutes."):format(FRESH_SECONDS / 60)
    end
    -- Auctionator's own Full Scan button runs its summary mode unless its replicate option is on; that mode only
    -- keeps the lowest price per item, so Deals needs the replicate scan this button starts.
    local A = auctionator()
    local cfg = A and A.Config
    local okR, replicate = pcall(function() return cfg.Get(cfg.Options.REPLICATE_SCAN) end)
    if showButton and okR and replicate == false then
        sub = sub .. "\nAuctionator's own Full Scan button runs its summary mode, which has no single listings: use the button below."
    end
    overlay.big:SetText(big)
    overlay.sub:SetText(sub)
    overlay.button:SetShown(showButton)
    if showButton then
        local wait = Deals.ScanWait() or 0
        overlay.button:Enable()
        overlay.button:SetText(wait > 0 and not Deals.CanScan() and ("Next full scan in " .. clock(wait)) or "Start full scan")
    end
end

local function updateScanLine()
    if not tab then return end
    if scan.at then
        local left = FRESH_SECONDS - (time() - scan.at)
        local txt = ("Full scan at %s (%s), %s listings."):format(hm(scan.at), ago(time() - scan.at), BreakUpLargeNumbers and BreakUpLargeNumbers(scan.listings or 0) or tostring(scan.listings or 0))
        if left > 0 and not scan.busy then txt = txt .. (" Shown for %d more min."):format(math.ceil(left / 60)) end
        scanText:SetText(txt)
    else
        scanText:SetText("No full scan since you logged in.")
    end
    local wait = Deals.ScanWait()
    if scan.scanning then
        cdText:SetText(("Scanning %d%%"):format(floor((scan.scanProgress or 0) * 100)))
        scanButton:Disable()
    elseif wait and wait > 0 then
        cdText:SetText("Next full scan in " .. clock(wait))
        scanButton:Enable() -- Auctionator says in chat when the next one is allowed
    else
        cdText:SetText(fullScanFrame() and "Full scan ready" or "")
        scanButton:SetEnabled(fullScanFrame() ~= nil)
    end
end

function Deals.Progress()
    if tab and tab:IsShown() then updateOverlay(); updateScanLine() end
end

-- Watchlist rows: one per watched item, kept between redraws so names and icons load once.
local watchRows = {}
local function buildWatchRows(fresh, search)
    local W = Stonks.Watch
    local out, hits, listingsAll = {}, 0, {}
    if not W then return out, hits, listingsAll end
    local byItem = {}
    if fresh then
        for _, r in ipairs(scan.rows) do
            if r.itemID and W.Get(r.itemID) then
                local l = byItem[r.itemID] or {}
                l[#l + 1] = r
                byItem[r.itemID] = l
            end
        end
    end
    for id in pairs(W.List()) do
        local row = watchRows[id]
        if not row then
            row = { isWatch = true, itemID = id, key = tostring(id) }
            watchRows[id] = row
        end
        Deals.RowName(row)
        if row.quality == nil and C_Item and C_Item.GetItemQualityByID then row.quality = C_Item.GetItemQualityByID(id) end
        row.target = W.Target(id)
        row.seen = W.Seen(id)
        row.low = row.seen and row.seen.price or nil
        row.seenAt = row.seen and row.seen.at or 0
        row.avg7 = W.Average(id)
        row.vs = (row.low and row.target) and (row.low - row.target) / row.target * 100 or nil
        row.listings, row.listed = {}, nil
        if fresh then
            row.listed = 0
            for _, r in ipairs(byItem[id] or {}) do
                if row.target and r.unit < row.target then
                    row.listings[#row.listings + 1] = r
                    row.listed = row.listed + r.qty
                end
            end
        end
        row.hit = (row.listed and row.listed > 0) or (row.low ~= nil and row.target ~= nil and row.low < row.target)
        if row.hit then hits = hits + 1 end
        if not search or search == "" or (row.name or ""):lower():find(search, 1, true) then
            out[#out + 1] = row
            for _, r in ipairs(row.listings) do listingsAll[#listingsAll + 1] = r end
        end
    end
    for id in pairs(watchRows) do if not W.Get(id) then watchRows[id] = nil end end
    return out, hits, listingsAll
end

local CARD_KEYS = { "all", "vendor", "market", "watch" }

local function render()
    if not tab or not tab:IsShown() then return end
    local s = S()
    local card = s.mode
    local watch = card == "watch"
    for k, c in pairs(cards) do c:SetPicked(k == card) end
    for k, b in pairs(chips) do b:SetOn(k == s.chip) end
    ctrl.deals:SetShown(not watch)
    ctrl.watch:SetShown(watch)
    heads.deals:SetShown(not watch)
    heads.watch:SetShown(watch)
    heads.deals.refresh()
    heads.watch.refresh()
    marketText:SetText(("Market: |cffffd100%d%%+|r under %d-day avg"):format(s.pct, s.avg))
    local nHidden = 0
    for _ in pairs(s.hidden) do nHidden = nHidden + 1 end
    hiddenCheck.label:SetText(("Show hidden (%d)"):format(nHidden))

    local fresh = Deals.Fresh()
    local search = (searchBox:GetText() or ""):lower()
    -- counts and sums for the cards: items (not prices) per kind, gain over every listing
    local counts = { all = 0, vendor = 0, market = 0 }
    local sums = { all = 0, vendor = 0, market = 0 }
    local seen = { all = {}, vendor = {}, market = {} }
    wipe(shownRows)
    wipe(shownListings)
    local groups = {}
    local watchList, watchHits, watchListings = buildWatchRows(fresh, watch and search or nil)
    if fresh then
        local byId = {}
        for _, row in ipairs(scan.rows) do
            for _, k in ipairs({ "all", "vendor", "market" }) do
                local ok, kind, gain = Deals.Matches(row, k, search)
                if ok then
                    local id = row.itemID or row.key
                    if not seen[k][id] then seen[k][id] = true; counts[k] = counts[k] + 1 end
                    sums[k] = sums[k] + gain * row.qty
                    if k == card then
                        row.kind, row.gain, row.pct, row.total = kind, gain, pctFor(row, kind, s), gain * row.qty
                        shownListings[#shownListings + 1] = row
                        local g = byId[id]
                        if not g then
                            g = { isGroup = true, id = id, itemID = row.itemID, key = row.key, children = {}, keys = {}, kinds = 0 }
                            byId[id] = g
                            groups[#groups + 1] = g
                        end
                        g.children[#g.children + 1] = row
                        if not g.keys[row.key] then g.keys[row.key] = true; g.kinds = g.kinds + 1 end
                    end
                end
            end
        end
        for _, g in ipairs(groups) do
            local qty, total, unit, best = 0, 0, nil, nil
            for _, c in ipairs(g.children) do
                c.parent = g
                qty = qty + c.qty
                total = total + c.total
                if not unit or c.unit < unit then unit = c.unit end
                if not best or c.gain > best.gain then best = c end
            end
            g.qty, g.total, g.unit, g.best = qty, total, unit, best
            g.gain, g.pct, g.kind = best.gain, best.pct, best.kind
            g.vendor, g.quality, g.classID = best.vendor, g.children[1].quality, g.children[1].classID
            g.name = g.children[1].name
            if g.kinds > 1 then
                local base = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(g.itemID)
                g.name = base or g.name
            end
            g.open = Deals.expanded[g.id] and #g.children > 1 or nil
        end
    end
    if watch then
        U.SortRows(watchList, s.sortwatch, value)
        for _, r in ipairs(watchList) do shownRows[#shownRows + 1] = r end
    else
        U.SortRows(groups, s.sortdeals, value)
        for _, g in ipairs(groups) do
            shownRows[#shownRows + 1] = g
            if g.open then
                local kids = {}
                for i, c in ipairs(g.children) do kids[i] = c end
                U.SortRows(kids, s.sortdeals, value)
                for _, c in ipairs(kids) do shownRows[#shownRows + 1] = c end
            end
        end
    end
    for i, row in ipairs(shownRows) do row.index = i end

    -- the cards
    local sub = { all = "worth ", vendor = "profit ", market = "saving " }
    for _, k in ipairs({ "all", "vendor", "market" }) do
        cards[k].big:SetText(fresh and tostring(counts[k]) or "-")
        cards[k].sub:SetText(fresh and counts[k] > 0 and (sub[k] .. coinShort(sums[k])) or (fresh and "" or "needs a fresh scan"))
    end
    local nWatch = Stonks.Watch and Stonks.Watch.Count() or 0
    cards.watch.big:SetText(("|cff7ad1cc%d|r |cff9a8a72of %d|r"):format(watchHits, nWatch))
    cards.watch.sub:SetText(nWatch > 0 and "under your price" or "Alt-click items to add")

    results:SetDataProvider(CreateDataProvider(shownRows), ScrollBoxConstants.RetainScrollPosition)

    local cost, gain = 0, 0
    if watch then
        tab.empty:SetShown(#shownRows == 0)
        tab.empty:SetText(nWatch == 0 and "Your watchlist is empty. Alt-click an item in your bags or a chat link (with the auction house closed), right-click a deal, or use Add item."
            or "No watched item matches the filter.")
        for _, r in ipairs(watchListings) do
            cost = cost + r.unit * r.qty
            local t = Stonks.Watch.Target(r.itemID)
            if t then gain = gain + (t - r.unit) * r.qty end
        end
        sumText:SetText(#watchListings > 0 and ("Under your price: %s   Below yours by %s"):format(coin(cost), "|cff7ad1cc" .. coin(gain) .. "|r") or "")
        buyAllButton:SetText("Buy all under your price")
        buyAllButton:SetEnabled(fresh and #watchListings > 0)
        buyAllButton.listings, buyAllButton.mode = watchListings, "watch"
    else
        tab.empty:SetShown(fresh and #shownRows == 0)
        tab.empty:SetText("No deals with these filters. Try another card or chip, or lower the market percentage.")
        for _, r in ipairs(shownListings) do cost = cost + r.unit * r.qty; gain = gain + r.total end
        sumText:SetText(#shownListings > 0 and ("Buy all shown: %s   Gain: |cff7ad1cc%s|r"):format(coin(cost), coin(gain)) or "")
        buyAllButton:SetText("Buy all shown")
        buyAllButton:SetEnabled(fresh and #shownListings > 0)
        buyAllButton.listings, buyAllButton.mode = shownListings, buyMode(card)
    end
    updateOverlay()
    updateScanLine()
end
Deals.Refresh = safe(render)

local function checkbox(parent, label, get, set, tip)
    local b = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    b:SetSize(22, 22)
    local text = b.text or b.Text
    if type(text) ~= "table" then
        text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        text:SetPoint("LEFT", b, "RIGHT", 1, 0)
    end
    text:SetFontObject("GameFontHighlightSmall")
    text:SetText(label)
    b.label = text
    b:SetChecked(get())
    b:SetScript("OnClick", safe(function(self) set(self:GetChecked() and true or false); render() end))
    if tip then U.tooltip(b, function(tt) tt:SetText(label); tt:AddLine(tip, 1, 1, 1, true) end) end
    b.width = 26 + (text:GetStringWidth() or 60)
    return b
end

local function moneyBox(parent, icon, maxLetters)
    local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    e:SetSize(maxLetters <= 2 and 22 or 30, 18)
    e:SetAutoFocus(false)
    e:SetNumeric(true)
    e:SetMaxLetters(maxLetters)
    e:SetJustifyH("RIGHT")
    local t = parent:CreateTexture(nil, "OVERLAY")
    t:SetSize(12, 12)
    t:SetTexture(icon)
    t:SetPoint("LEFT", e, "RIGHT", 2, 0)
    e.icon = t
    e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    return e
end

-- The market settings (percentage under, which average, 3+ days) in one menu
local function marketMenu(owner)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle("Under market price")
        local pcts = root:CreateButton("At least ... under")
        for _, p in ipairs({ 10, 15, 20, 25, 30, 35, 40, 50, 60, 75, 90 }) do
            pcts:CreateRadio(p .. "%", function() return S().pct == p end, function() S().pct = p; render() end)
        end
        local days = root:CreateButton("Average of the last ...")
        for _, d in ipairs({ 3, 7, 14 }) do
            days:CreateRadio(d .. " days", function() return S().avg == d end, function() S().avg = d; render() end)
        end
        root:CreateCheckbox(MIN_DAYS .. "+ days of prices", function() return S().minDays end,
            function() S().minDays = not S().minDays; render() end)
    end)
end

local function buildHead(parent, which)
    local head = CreateFrame("Frame", nil, parent)
    head:SetPoint("TOPLEFT", 3, -3)
    head:SetPoint("TOPRIGHT", -17, -3)
    head:SetHeight(20)
    local bg = head:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    U.gradient(bg, "VERTICAL", 0.09, 0.06, 0.04, 1, 0.17, 0.13, 0.09, 1)
    local refresh, buttons = U.SortHeader(head, COLS[which], S()["sort" .. which], function() render() end)
    head.refresh, head.buttons = refresh, buttons
    return head
end

local CARD_LABEL = { all = "Every deal", vendor = "Under vendor price", market = "Under market price", watch = "Watchlist" }
local CARD_TIP = {
    all = "Everything under vendor price or under the market average, each item once with the better reason.",
    vendor = "Listings a vendor pays more for than the buyout.",
    market = "Listings at least the chosen percentage under the Stonks average (Change, on the right, sets it).",
    watch = "Items you watch, with your own price. Uses every price Stonks sees, so it works without a fresh full scan.",
}

local function build()
    local UI = _G.EncoreEssentials.UI
    local ah = _G.AuctionHouseFrame
    tab = CreateFrame("Frame", "EncoreStonksDealsFrame", ah)
    tab:SetPoint("TOPLEFT", ah, "TOPLEFT", 8, -26)
    tab:SetPoint("BOTTOMRIGHT", ah, "BOTTOMRIGHT", -6, 28)
    tab:Hide()

    U.gem(tab, "TOPLEFT", 66, -16)
    local title = tab:CreateFontString(nil, "OVERLAY")
    if UI.TitleFont then UI.TitleFont(title, 17) else title:SetFontObject("GameFontNormalLarge") end
    title:SetPoint("TOPLEFT", 82, -4)
    title:SetText("Stonks Deals")
    scanText = tab:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    scanText:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
    U.setColor(scanText, DIM)

    scanButton = UI.Button(tab)
    scanButton:SetSize(100, 22)
    scanButton:SetPoint("TOPRIGHT", -4, -6)
    scanButton:SetText("Full scan")
    scanButton:SetScript("OnClick", safe(function() Deals.StartScan(); render() end))
    U.tooltip(scanButton, function(tt)
        tt:SetText("Full scan")
        tt:AddLine("Starts Auctionator's full scan of every listing. The auction house allows one every 15 minutes.", 1, 1, 1, true)
    end)
    cdText = tab:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cdText:SetPoint("RIGHT", scanButton, "LEFT", -8, 0)
    U.setColor(cdText, DIM)

    -- The four cards (they replace the mode buttons and filter the list)
    local gap = 6
    local cw = floor((786 - 8 - 3 * gap) / 4)
    for i, k in ipairs(CARD_KEYS) do
        local c = CreateFrame("Button", nil, tab)
        c:SetSize(cw, 48)
        c:SetPoint("TOPLEFT", 4 + (i - 1) * (cw + gap), -42)
        UI.Card(c)
        local hl = c:CreateTexture(nil, "HIGHLIGHT")
        hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1)
        hl:SetColorTexture(1, 0.9, 0.6, 0.06)
        c.label = UI.Text(c, "GameFontNormalSmall", CARD_LABEL[k])
        c.label:SetPoint("TOPLEFT", 10, -7)
        c.big = UI.Text(c, "GameFontHighlightLarge", "-")
        c.big:SetPoint("BOTTOMLEFT", 10, 6)
        c.sub = UI.Text(c, "GameFontHighlightSmall", "", DIM)
        c.sub:SetPoint("BOTTOMRIGHT", -10, 9)
        c.sub:SetJustifyH("RIGHT")
        c:SetScript("OnClick", safe(function()
            S().mode = k
            if Deals.CloseBuy then Deals.CloseBuy() end
            render()
        end))
        U.tooltip(c, function(tt) tt:SetText(CARD_LABEL[k]); tt:AddLine(CARD_TIP[k], 1, 1, 1, true) end)
        cards[k] = c
    end

    -- Deals controls: type chips and search, then the filters
    local f = CreateFrame("Frame", nil, tab)
    f:SetPoint("TOPLEFT", 6, -96)
    f:SetPoint("TOPRIGHT", -6, -96)
    f:SetHeight(52)
    ctrl.deals = f
    local x = 0
    for _, ch in ipairs(CHIPS) do
        local key, label = ch[1], ch[2]
        local w = max(44, #label * 6 + 20)
        local b = UI.Button(f, label, safe(function() S().chip = key; render() end), w)
        b:SetHeight(20)
        b:SetPoint("TOPLEFT", x, -2)
        chips[key] = b
        x = x + w + 4
    end
    searchBox = CreateFrame("EditBox", nil, tab, "SearchBoxTemplate")
    searchBox:SetSize(140, 20)
    searchBox:SetPoint("TOPRIGHT", -8, -98)
    searchBox:SetAutoFocus(false)
    if searchBox.Instructions then searchBox.Instructions:SetText("Filter by name") end
    searchBox:HookScript("OnTextChanged", safe(function() render() end))

    -- second line: min. gain, max. price each, only usable, show hidden, market settings
    local minLbl = UI.Text(f, "GameFontHighlightSmall", "Min. gain", DIM)
    minLbl:SetPoint("TOPLEFT", 0, -32)
    local silverBox = moneyBox(f, "Interface\\MoneyFrame\\UI-SilverIcon", 4)
    local copperBox = moneyBox(f, "Interface\\MoneyFrame\\UI-CopperIcon", 2)
    silverBox:SetPoint("LEFT", minLbl, "RIGHT", 8, 0)
    copperBox:SetPoint("LEFT", silverBox.icon, "RIGHT", 8, 0)
    local function showMin()
        local v = S().minProfit
        silverBox:SetText(v >= 100 and tostring(floor(v / 100)) or "")
        copperBox:SetText(v % 100 > 0 and tostring(v % 100) or "")
    end
    local function applyMin()
        local v = (tonumber(silverBox:GetText()) or 0) * 100 + min(99, tonumber(copperBox:GetText()) or 0)
        if v ~= S().minProfit then S().minProfit = v; render() end
    end
    for _, e in ipairs({ silverBox, copperBox }) do
        e:SetScript("OnTextChanged", safe(function(_, user) if user then applyMin() end end))
        e:HookScript("OnEditFocusLost", safe(function() applyMin(); showMin() end))
        U.tooltip(e, function(tt)
            tt:SetText("Minimum gain")
            tt:AddLine("Hides rows whose gain for all (every listing at that price) is below this. Empty for no minimum.", 1, 1, 1, true)
        end)
    end
    showMin()

    local maxLbl = UI.Text(f, "GameFontHighlightSmall", "Max. each", DIM)
    maxLbl:SetPoint("LEFT", copperBox.icon, "RIGHT", 16, 0)
    local goldBox = moneyBox(f, "Interface\\MoneyFrame\\UI-GoldIcon", 5)
    goldBox:SetPoint("LEFT", maxLbl, "RIGHT", 8, 0)
    local function showMax()
        local v = S().maxEach
        goldBox:SetText(v > 0 and tostring(floor(v / 10000)) or "")
    end
    local function applyMax()
        local v = (tonumber(goldBox:GetText()) or 0) * 10000
        if v ~= S().maxEach then S().maxEach = v; render() end
    end
    goldBox:SetScript("OnTextChanged", safe(function(_, user) if user then applyMax() end end))
    goldBox:HookScript("OnEditFocusLost", safe(function() applyMax(); showMax() end))
    U.tooltip(goldBox, function(tt)
        tt:SetText("Highest price each")
        tt:AddLine("Hides listings that cost more than this many gold each. Empty for no limit.", 1, 1, 1, true)
    end)
    showMax()

    local use = checkbox(f, "Only what I can use", function() return S().usable end, function(v) S().usable = v end,
        "Hides weapons, armour and recipes above your level or that your character can't use.")
    use:SetPoint("LEFT", goldBox.icon, "RIGHT", 14, 0)
    hiddenCheck = checkbox(f, "Show hidden (0)", function() return S().showHidden end, function(v) S().showHidden = v end,
        "Items you hid with a right-click on a deal (Hide from Deals). Tick to see them again; right-click one to show it for good.")
    hiddenCheck:SetPoint("LEFT", use, "LEFT", use.width + 10, 0)

    local change = UI.Button(f, "Change", safe(function(self) marketMenu(self) end), 60)
    change:SetHeight(20)
    change:SetPoint("TOPRIGHT", 0, -30)
    U.tooltip(change, function(tt)
        tt:SetText("Under market price")
        tt:AddLine("How far under the Stonks average a listing must be, which average to use, and whether items need 3+ days of prices.", 1, 1, 1, true)
    end)
    marketText = UI.Text(f, "GameFontHighlightSmall", "", DIM)
    marketText:SetPoint("RIGHT", change, "LEFT", -6, 0)

    -- Watchlist controls
    local wf = CreateFrame("Frame", nil, tab)
    wf:SetPoint("TOPLEFT", 6, -96)
    wf:SetPoint("TOPRIGHT", -6, -96)
    wf:SetHeight(52)
    ctrl.watch = wf
    local add = UI.Button(wf, "Add item", safe(function() if Stonks.Watch then Stonks.Watch.Edit(nil) end end), 90)
    add:SetPoint("TOPLEFT", 0, -2)
    local Wset = function() return Stonks.Watch and Stonks.Watch.Settings() or {} end
    local gscan = checkbox(wf, "Alerts from guild scans", function() return Wset().guild end, function(v) Wset().guild = v end,
        "Also alert you when a guild member's hourly scan finds a watched item under your price, wherever you are.")
    gscan:SetPoint("TOPLEFT", 0, -30)
    local sound = checkbox(wf, "Sound", function() return Wset().sound end, function(v) Wset().sound = v end,
        "Play a sound with each alert.")
    sound:SetPoint("LEFT", gscan, "LEFT", gscan.width + 10, 0)
    local alt = checkbox(wf, "Alt-click to watch", function() return Wset().altClick end, function(v) Wset().altClick = v end,
        "Alt-click an item in your bags or a chat link to watch it. Only while the auction house is closed: Auctionator uses Alt-click there.")
    alt:SetPoint("LEFT", sound, "LEFT", sound.width + 10, 0)
    local hint = UI.Text(wf, "GameFontHighlightSmall", "Alerts come once per item per hour, with a notice and a chat line.", DIM)
    hint:SetPoint("LEFT", alt, "LEFT", alt.width + 14, 0)

    -- The list
    local well = U.well(tab)
    well:SetPoint("TOPLEFT", 4, -150)
    well:SetPoint("BOTTOMRIGHT", -4, 26)
    heads.deals = buildHead(well, "deals")
    heads.watch = buildHead(well, "watch")
    local box = CreateFrame("Frame", nil, well, "WowScrollBoxList")
    box:SetPoint("TOPLEFT", 3, -25)
    box:SetPoint("BOTTOMRIGHT", -17, 3)
    local bar = CreateFrame("EventFrame", nil, well, "MinimalScrollBar")
    bar:SetPoint("TOPLEFT", box, "TOPRIGHT", 4, -2)
    bar:SetPoint("BOTTOMLEFT", box, "BOTTOMRIGHT", 4, 2)
    bar:SetHideIfUnscrollable(true)
    local view = CreateScrollBoxListLinearView()
    view:SetElementExtent(ROW_H)
    view:SetElementInitializer("EncoreStonksDealRowTemplate", fillRow)
    ScrollUtil.InitScrollBoxListWithScrollBar(box, bar, view)
    results = box

    tab.empty = well:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    tab.empty:SetPoint("CENTER", 0, -10)
    tab.empty:SetWidth(460)

    -- The big message over the list when the scan is not fresh
    overlay = CreateFrame("Frame", nil, well)
    overlay:SetPoint("TOPLEFT", 3, -25)
    overlay:SetPoint("BOTTOMRIGHT", -3, 3)
    overlay:SetFrameLevel(box:GetFrameLevel() + 20)
    overlay:EnableMouse(true)
    local shade = overlay:CreateTexture(nil, "BACKGROUND")
    shade:SetAllPoints()
    shade:SetColorTexture(0.03, 0.02, 0.01, 0.55)
    U.gem(overlay, "CENTER", 0, 64)
    overlay.big = overlay:CreateFontString(nil, "OVERLAY")
    if UI.TitleFont then UI.TitleFont(overlay.big, 26) else overlay.big:SetFontObject("GameFontNormalHuge") end
    overlay.big:SetPoint("CENTER", 0, 30)
    overlay.big:SetShadowOffset(2, -2)
    overlay.sub = overlay:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    overlay.sub:SetPoint("TOP", overlay.big, "BOTTOM", 0, -12)
    overlay.sub:SetWidth(440)
    overlay.sub:SetSpacing(2)
    overlay.button = UI.Button(overlay)
    overlay.button:SetSize(190, 26)
    overlay.button:SetPoint("TOP", overlay.sub, "BOTTOM", 0, -14)
    overlay.button:SetScript("OnClick", safe(function() Deals.StartScan(); render() end))

    statusText = tab:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    statusText:SetPoint("BOTTOMLEFT", 8, 7)
    statusText:SetText("Averages leave out today and launch week (4-11 Nov).")
    U.setColor(statusText, DIM)
    buyAllButton = UI.Button(tab, "Buy all shown", safe(function(self)
        if self.listings and #self.listings > 0 and Deals.OpenBuy then Deals.OpenBuy(self.listings, self.mode) end
    end), 170)
    buyAllButton:SetHeight(20)
    buyAllButton:SetPoint("BOTTOMRIGHT", -4, 3)
    U.tooltip(buyAllButton, function(tt)
        tt:SetText(buyAllButton:GetText())
        tt:AddLine("Searches each item again and lets you buy every listing that is still a deal, one per click. Prices are checked again right before each buy.", 1, 1, 1, true)
    end)
    sumText = tab:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sumText:SetPoint("RIGHT", buyAllButton, "LEFT", -10, 0)
    U.setColor(sumText, INK)

    local ticker
    tab:SetScript("OnShow", safe(function()
        Deals.Restore()
        render()
        if ticker then ticker:Cancel() end
        local wasFresh = Deals.Fresh()
        ticker = C_Timer.NewTicker(1, safe(function()
            local fresh = Deals.Fresh()
            if fresh ~= wasFresh then
                wasFresh = fresh
                if not fresh and Deals.CloseBuy then Deals.CloseBuy() end
                render()
            else
                updateScanLine()
                updateOverlay()
            end
        end))
    end))
    tab:SetScript("OnHide", function()
        if ticker then ticker:Cancel(); ticker = nil end
    end)
    Deals.tab = tab
end

-- Adds the tab once per session, after Auctionator's tabs.
local added
local function addTab()
    if added or not Deals.Enabled() then return end
    local ah = _G.AuctionHouseFrame
    local lib = LibStub and LibStub("LibAHTab-1-0", true)
    if not (ah and lib and lib.CreateTab) then return end
    if lib.DoesIDExist and lib:DoesIDExist(TAB_ID) then added = true; return end
    listen()
    build()
    lib:CreateTab(TAB_ID, tab, "Stonks", "Stonks Deals")
    added = true
    local button = lib.GetButton and lib:GetButton(TAB_ID)
    if button then
        U.tooltip(button, function(tt)
            tt:SetText("Stonks Deals")
            tt:AddLine("Listings under vendor price or under the Stonks market average, from your last Auctionator full scan.", 1, 1, 1, true)
        end)
    end
end

-- Turning the option off hides the tab button; turning it on adds it the next time the auction house opens.
function Deals.SetEnabled(on)
    Stonks:Settings().dealsTab = on and true or false
    local lib = LibStub and LibStub("LibAHTab-1-0", true)
    local button = added and lib and lib.GetButton and lib:GetButton(TAB_ID)
    if button then
        button:SetShown(on)
        if not on and tab and tab:IsShown() then tab:Hide() end
    end
end

-- The Encore window's Deals button: picks the Deals tab while the auction house is open. False when it can't.
function Deals.Open(card)
    local ah = _G.AuctionHouseFrame
    if not (ah and ah:IsShown() and Deals.Enabled()) then return false end
    if card then S().mode = card end
    addTab()
    local lib = LibStub and LibStub("LibAHTab-1-0", true)
    local button = added and lib and lib.GetButton and lib:GetButton(TAB_ID)
    if not button then return false end
    button:Click()
    if Deals.Refresh then Deals.Refresh() end
    return true
end

-- The deals kept for a /reload are only good for 15 minutes; drop older ones so they aren't loaded at every login
-- (before, they stayed in the saved data until the Deals tab was opened again).
local function dropStaleLast()
    local s = Stonks:Settings()
    if type(s.deals) ~= "table" then return end -- never opened the Deals tab: nothing kept
    local last = s.deals.last
    if last ~= nil and not (type(last) == "table" and type(last.packed) == "string" and type(last.at) == "number"
        and time() - last.at < FRESH_SECONDS) then
        s.deals.last = nil
    end
end

local events = CreateFrame("Frame")
for _, e in ipairs({ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_LOGOUT" }) do
    pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", safe(function(_, event, arg1)
    if event == "AUCTION_HOUSE_SHOW" then
        listen()
        -- Auctionator adds its tabs when the auction house opens; ours goes after them
        C_Timer.After(0.2, safe(addTab))
    elseif event == "AUCTION_HOUSE_CLOSED" then
        if Deals.CloseBuy then Deals.CloseBuy() end
    elseif event == "PLAYER_LOGOUT" then
        dropStaleLast()
    elseif (event == "ADDON_LOADED" and arg1 == "Auctionator") or event == "PLAYER_LOGIN" then
        if event == "PLAYER_LOGIN" then dropStaleLast() end
        listen()
    end
end))
