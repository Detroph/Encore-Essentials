-- Encore-Farm: gold per hour (Det, 2026-12-07; its own module since 13:53 CET, was part of Encore-Stonks). Counts what you farm while a session runs:
--  * money: every rise of your money outside a vendor, mailbox, auction house, trade, bank or guild bank
--    (PLAYER_MONEY), with quest money kept apart (QUEST_TURNED_IN) so it can be left out;
--  * items: what newly appears in your bags or on your character (bag counts before and after, per item and bound
--    state), so it needs no chat text (WoW Forever can hand addons secret chat text) and leaves out items you move,
--    buy, mail or trade (those windows pause counting);
--  * crafting (Det, 2026-12-07): while a profession window is open, materials used come off the session (only as
--    many as this session looted; bought or banked materials are not charged) and what you craft is added.
-- Two rates: Raw profit (money + vendoring all loot) and Potential profit (items in the categories you pick count at an
-- auction price instead, if they are not soulbound; weapons and armour by rarity, bind on equip only).
-- Idea from MoneyLooter (Will0w7, MIT); this is our own code.
local _, ns = ...
local G = ns.G
local Encore = _G.EncoreEssentials

local GetItemInfo = C_Item and C_Item.GetItemInfo or _G.GetItemInfo
local GetItemInfoInstant = C_Item and C_Item.GetItemInfoInstant or _G.GetItemInfoInstant
local GetContainerNumSlots = C_Container and C_Container.GetContainerNumSlots or _G.GetContainerNumSlots
local GetContainerItemInfo = C_Container and C_Container.GetContainerItemInfo
local floor, max = math.floor, math.max

local HISTORY_MAX = 500
local CALLER = "Encore-Farm"

-- Top-level item classes, in auction house order. Weapons (2) and armour (4) go by rarity instead of a switch.
G.CLASSES = { 7, 0, 9, 3, 5, 1, 15 }
-- Quivers and ammo pouches (11) share the Containers switch, projectiles (6) the Miscellaneous one (Det, 2026-12-07).
G.CLASS_ALIAS = { [11] = 1, [6] = 15 }
function G.ClassName(classID)
    local GetItemClassInfo = C_Item and C_Item.GetItemClassInfo or _G.GetItemClassInfo
    local name = GetItemClassInfo and GetItemClassInfo(classID) or ("Class " .. classID)
    if classID == 1 then name = name .. " and quivers" end
    if classID == 15 then name = name .. " and projectiles" end
    return name
end
G.GEAR = { [2] = true, [4] = true }
G.GEAR_QUALITIES = { 2, 3, 4 } -- uncommon, rare, epic
G.SOURCES = {
    { "scan", "Auctionator last scan" },
    { "avg7", "Encore-Stonks 7-day average" },
    { "avg14", "Encore-Stonks 14-day average" },
    { "low", "Lower of scan and 7-day average" },
}
G.SIDES = { { "bottom", "Below" }, { "right", "On the right" }, { "left", "On the left" } }

---------------------------------------------------------------------------
-- Settings and the saved session
---------------------------------------------------------------------------
function G.Settings()
    local g = G.DB().settings
    if type(g.cats) ~= "table" then g.cats = { [7] = true, [0] = true, [9] = true, [3] = true, [5] = true } end
    if type(g.gearQ) ~= "table" then g.gearQ = { [3] = true, [4] = true } end
    if g.source == nil then g.source = "avg7" end
    if g.cut == nil then g.cut = true end
    if g.minDays == nil then g.minDays = true end
    if g.quest == nil then g.quest = true end
    if g.autoStart == nil then g.autoStart = true end
    if g.afkPause == nil then g.afkPause = true end
    if g.side == nil then g.side = "bottom" end
    if g.listMode == nil then g.listMode = "history" end
    if g.listShown == nil then g.listShown = true end
    if g.scale == nil then g.scale = 0.8 end
    if type(g.win) ~= "table" then g.win = {} end
    return g
end

local session -- the saved session of this character
local function charKey() return UnitGUID("player") or "?" end
local function newSession()
    return { elapsed = 0, running = false, money = 0, quest = 0, history = {}, totals = {}, seq = 0 }
end
function G.Session()
    if session then return session end
    local sessions = G.DB().sessions
    local key = charKey()
    local s = sessions[key]
    if type(s) ~= "table" or type(s.history) ~= "table" or type(s.totals) ~= "table" then
        s = newSession()
        sessions[key] = s
    end
    session = s
    return s
end

local startedAt -- GetTime() when the clock last started; nil while stopped
local function listeners() if G.OnChange then G.OnChange() end end

function G.Elapsed()
    local s = G.Session()
    return (s.elapsed or 0) + (startedAt and (GetTime() - startedAt) or 0)
end
function G.Running() return G.Session().running == true end
function G.Empty()
    local s = G.Session()
    return (s.money or 0) == 0 and next(s.totals) == nil and (s.elapsed or 0) < 1 and not startedAt
end

local function stopClock()
    local s = G.Session()
    if startedAt then s.elapsed = (s.elapsed or 0) + (GetTime() - startedAt) end
    startedAt = nil
end
local afk = false
-- WoW Forever can hand back UnitIsAFK as a secret value (in combat, instances); testing one errors and taints.
-- Then the last known state stands.
local issecret = _G.issecretvalue or function() return false end
local function readAfk()
    local v = UnitIsAFK("player")
    if issecret(v) then return afk end
    return v and true or false
end
function G.Away() return afk end
local function syncClock()
    local s = G.Session()
    local want = s.running and not (afk and G.Settings().afkPause)
    if want and not startedAt then startedAt = GetTime()
    elseif not want and startedAt then stopClock() end
end

function G.Start() local s = G.Session(); s.running = true; s.held = nil; syncClock(); listeners() end
function G.Pause() local s = G.Session(); s.running = false; s.held = nil; syncClock(); listeners() end
-- A session left running at logout comes back held: its clock waits for your next loot (Det 2026-12-09: the clock
-- started by itself). Pause or Start clears the hold.
function G.Held() return G.Session().held == true end
function G.StartPause() if G.Running() then G.Pause() else G.Start() end end
---------------------------------------------------------------------------
-- Farm history (Det, 2026-12-07): sessions the player saved (Save and stop), shown in the Farm history window.
-- EncoreFarmDB.history = { { at, started, char, zone, secs, money, quest, raw, full, items, top = { {key, link, qty, value, ah} } } }
-- Values are worked out when the session is saved (prices of that moment). Newest first, at most 200.
---------------------------------------------------------------------------
local FARM_MAX = 200
function G.FarmHistory()
    return G.DB().history
end
function G.SaveSession()
    local s = G.Session()
    if G.Empty() or next(s.totals) == nil and (s.money or 0) == 0 then return false end
    local t = G.Totals()
    local zone, best = nil, 0
    for z, n in pairs(type(s.zones) == "table" and s.zones or {}) do if n > best then zone, best = z, n end end
    local top = {}
    for key, it in pairs(s.totals) do
        local id, bound = G.SplitKey(key)
        local way, _, v, p = G.Value(id, bound)
        top[#top + 1] = { key = key, link = it.link, qty = it.qty, value = (way == "ah" and p or v) * it.qty, ah = way == "ah" or nil }
    end
    table.sort(top, function(a, b) return a.value > b.value end)
    for i = #top, 11, -1 do top[i] = nil end
    local secs = math.floor(G.Elapsed())
    local list = G.FarmHistory()
    table.insert(list, 1, {
        at = time(), started = time() - secs, char = UnitName("player"), zone = zone or (GetRealZoneText and GetRealZoneText()) or "?",
        secs = secs, money = t.money, quest = t.quest, raw = t.vendor, full = t.full, items = t.items, top = top,
    })
    for i = #list, FARM_MAX + 1, -1 do list[i] = nil end
    if G.OnHistory then G.OnHistory() end
    return true
end
function G.DeleteFarm(index)
    local list = G.FarmHistory()
    if list[index] then table.remove(list, index) end
    if G.OnHistory then G.OnHistory() end
end
function G.ClearFarm()
    G.DB().history = {}
    if G.OnHistory then G.OnHistory() end
end

-- Reset never saves: keeping a session is the player's choice, through Save and stop (Det, 2026-12-07).
function G.Reset(keepRunning)
    local running = keepRunning ~= false and G.Running()
    startedAt = nil
    session = newSession()
    G.DB().sessions[charKey()] = session
    if running then G.Start() else listeners() end
end
-- Save and stop: the session goes to Farm history, then starts over with the clock stopped.
function G.SaveAndStop()
    if not G.SaveSession() then return false end
    G.Reset(false)
    return true
end

---------------------------------------------------------------------------
-- Valuing an item
---------------------------------------------------------------------------
local function auctionatorPrice(id)
    local api = _G.Auctionator and _G.Auctionator.API and _G.Auctionator.API.v1
    if not (api and api.GetAuctionPriceByItemID) then return nil end
    local ok, p = pcall(api.GetAuctionPriceByItemID, CALLER, id)
    return ok and type(p) == "number" and p > 0 and p or nil
end
local function stonksPrice(id, field)
    local Stonks = Encore.modules.Stonks
    if not (Stonks and Stonks.Summary) then return nil end
    local ok, e = pcall(Stonks.Summary, Stonks, tostring(id))
    if not ok or type(e) ~= "table" then return nil end
    if G.Settings().minDays and (e.days or 0) < 3 then return nil end
    local p = e[field] or (field == "avg14" and e.avg7) or (field == "avg7" and e.avg14) or nil
    return p and p > 0 and p or nil
end
-- The auction price for one item from the chosen source; the other source fills in when it has none.
function G.AuctionPrice(id)
    local src = G.Settings().source
    local scan, avg
    if src == "scan" then
        scan = auctionatorPrice(id)
        return scan or stonksPrice(id, "avg7")
    elseif src == "low" then
        scan, avg = auctionatorPrice(id), stonksPrice(id, "avg7")
        if scan and avg then return math.min(scan, avg) end
        return scan or avg
    end
    avg = stonksPrice(id, src == "avg14" and "avg14" or "avg7")
    return avg or auctionatorPrice(id)
end

-- Item facts: name, quality, class, vendor price, bind type. nil until the game has the item.
local function facts(id)
    local name, _, quality, _, _, _, _, _, _, _, sell, classID, _, bindType = GetItemInfo(id)
    if not name then
        local _, _, _, _, _, c = GetItemInfoInstant(id)
        return nil, c
    end
    return { name = name, q = quality or 1, class = classID, sell = sell or 0, bind = bindType or 0 }
end

-- How one item counts in Potential profit: "ah" or "vendor", the reason, the vendor price and the auction price
-- (each one item, after the cut).
function G.Value(id, bound)
    local f, classID = facts(id)
    local vendor = f and f.sell or 0
    if not f then return "vendor", "Waiting for item info", 0, nil end
    classID = f.class or classID
    classID = G.CLASS_ALIAS[classID] or classID
    local g = G.Settings()
    local price = G.AuctionPrice(id)
    if price and g.cut then price = floor(price * 0.95 + 0.5) end
    local function vendorBecause(why) return "vendor", why, vendor, price end
    if bound or f.bind == 1 or f.bind == 4 then return vendorBecause("Soulbound: vendor price only") end
    if f.q == 0 then return vendorBecause("Grey items count at vendor price") end
    if G.GEAR[classID] then
        if f.bind ~= 2 and f.bind ~= 0 then return vendorBecause("Soulbound: vendor price only") end
        if not g.gearQ[f.q] then return vendorBecause("This rarity counts at vendor price") end
    elseif not g.cats[classID] then
        return vendorBecause("This category counts at vendor price")
    end
    if not price then return vendorBecause("No auction price yet") end
    if price <= vendor then return vendorBecause("Vendor price is higher") end
    return "ah", "Auction price", vendor, price
end

-- Totals for the session: money, vendor value, vendor + AH value.
function G.Totals()
    local s, g = G.Session(), G.Settings()
    local money = (s.money or 0) - (g.quest and 0 or (s.quest or 0))
    local vendor, full, count = 0, 0, 0
    for key, t in pairs(s.totals) do
        local id, bound = G.SplitKey(key)
        local way, _, v, p = G.Value(id, bound)
        vendor = vendor + v * t.qty
        full = full + (way == "ah" and p or v) * t.qty
        count = count + t.qty
    end
    return { money = max(0, money), quest = s.quest or 0, vendor = max(0, money) + vendor, full = max(0, money) + full, items = count }
end
function G.PerHour(copper)
    local secs = G.Elapsed()
    if secs < 1 then return 0 end
    return copper * 3600 / secs
end

function G.SplitKey(key)
    local id, b = tostring(key):match("^(%d+):(%d)$")
    return tonumber(id), b == "1"
end

---------------------------------------------------------------------------
-- Watching bags and money
---------------------------------------------------------------------------
local counts, links = {}, {} -- [id:bound] = count, link, from the last look
local pausedBy = {} -- open windows that pause counting
local pauseUntil = 0 -- a moment after a window closes, while the game settles items moved through it
local lastMoney

-- The window behind each pause or crafting flag. A close event the game didn't send (Det 2026-12-07: trunk loot
-- went uncounted) must not leave counting stuck: a flag whose window is known and no longer shown is dropped.
local WINDOWS = {
    merchant = { "MerchantFrame" }, piMerchant = { "MerchantFrame" },
    mail = { "MailFrame" }, piMailInfo = { "MailFrame" },
    ah = { "AuctionHouseFrame", "AuctionFrame" }, piAuctioneer = { "AuctionHouseFrame", "AuctionFrame" },
    trade = { "TradeFrame" }, piTradePartner = { "TradeFrame" },
    bank = { "BankFrame" }, piBanker = { "BankFrame" }, piAccountBanker = { "BankFrame", "AccountBankPanel" },
    gbank = { "GuildBankFrame" }, piGuildBanker = { "GuildBankFrame" },
    craft = { "TradeSkillFrame", "ProfessionsFrame" }, craft2 = { "CraftFrame" },
    piProfessions = { "ProfessionsFrame", "TradeSkillFrame", "CraftFrame" },
}
local function stillOpen(why)
    local names = WINDOWS[why]
    if not names then return true end
    local known = false
    for _, n in ipairs(names) do
        local f = _G[n]
        if type(f) == "table" and f.IsShown then
            known = true
            if f:IsShown() then return true end
        end
    end
    return not known -- no such window in this client: trust the events
end
local function heal(flags)
    for why in pairs(flags) do
        if not stillOpen(why) then flags[why] = nil end
    end
end
local function paused()
    if next(pausedBy) then
        heal(pausedBy)
        if next(pausedBy) then return true end
    end
    return GetTime() < pauseUntil
end
function G.Paused() return paused() end

local function addKey(t, l, key, n, link)
    t[key] = (t[key] or 0) + n
    if link and not l[key] then l[key] = link end
end
local function snapshot()
    local t, l = {}, {}
    -- Bags 0-4 plus the reagent bag (5), where trade goods such as bolts of cloth stack on newer clients
    -- (Det 2026-12-07: bolts from a trunk weren't counted, potions were).
    local bags = _G.NUM_TOTAL_EQUIPPED_BAG_SLOTS or ((_G.NUM_BAG_SLOTS or 4) + (_G.NUM_REAGENTBAG_SLOTS or 1))
    if GetContainerNumSlots and GetContainerItemInfo then
        for bag = 0, bags do
            for slot = 1, GetContainerNumSlots(bag) or 0 do
                local info = GetContainerItemInfo(bag, slot)
                if info and info.itemID then
                    addKey(t, l, info.itemID .. ":" .. (info.isBound and 1 or 0), info.stackCount or 1, info.hyperlink)
                end
            end
        end
    end
    -- Worn items and bags in bag slots, so equipping or swapping never looks like loot.
    for slot = 1, 23 do
        local id = GetInventoryItemID("player", slot)
        if id then addKey(t, l, id .. ":1", 1, GetInventoryItemLink("player", slot)) end
    end
    return t, l
end
-- Equipping binds an item; a gear swap moves a count from ":0" to ":1" of the same item. Gains are counted per item
-- first, so that never counts as new loot.
local function gains(old, new)
    local byId = {}
    for key, n in pairs(new) do
        local id = G.SplitKey(key)
        local d = n - (old[key] or 0)
        if d ~= 0 then byId[id] = byId[id] or {}; byId[id][key] = d end
    end
    for key, n in pairs(old) do
        if not new[key] then
            local id = G.SplitKey(key)
            byId[id] = byId[id] or {}
            byId[id][key] = -n
        end
    end
    local out, lost = {}, {}
    for id, ds in pairs(byId) do
        local net = 0
        for _, d in pairs(ds) do net = net + d end
        if net < 0 then lost[id] = -net end
        if net > 0 then
            -- Put the gain on the keys that grew, unbound first.
            local keys = {}
            for key, d in pairs(ds) do if d > 0 then keys[#keys + 1] = key end end
            table.sort(keys)
            for _, key in ipairs(keys) do
                local n = math.min(net, ds[key])
                if n > 0 then out[#out + 1] = { key = key, qty = n }; net = net - n end
            end
        end
    end
    return out, lost
end

-- kind: nil = looted, "craft" = crafted, "used" = used in a craft (qty is negative).
local function record(key, qty, link, kind)
    local s = G.Session()
    local t = s.totals[key]
    if not t then t = { qty = 0 }; s.totals[key] = t end
    t.qty = t.qty + qty
    if link then t.link = link end
    if t.qty <= 0 then s.totals[key] = nil end
    s.seq = (s.seq or 0) + 1
    if not kind then
        local zone = GetRealZoneText and GetRealZoneText()
        if zone and zone ~= "" then
            s.zones = type(s.zones) == "table" and s.zones or {}
            s.zones[zone] = (s.zones[zone] or 0) + 1
        end
    end
    table.insert(s.history, 1, { at = time(), key = key, qty = qty, link = link or t.link, n = s.seq, kind = kind })
    for i = #s.history, HISTORY_MAX + 1, -1 do s.history[i] = nil end
end

-- Materials used in a craft: take them off this session's loot, unbound first, never more than it looted.
local function useMaterials(id, qty)
    local s = G.Session()
    local used = false
    for _, key in ipairs({ id .. ":0", id .. ":1" }) do
        local t = s.totals[key]
        if qty <= 0 then break end
        if t and t.qty > 0 then
            local n = math.min(qty, t.qty)
            record(key, -n, t.link, "used")
            qty = qty - n
            used = true
        end
    end
    return used
end

-- Real looting: a loot window is open, or closed a moment ago (auto-loot closes it before the bags update).
-- Only this starts the clock by itself; quest rewards, conjured items, login bag updates and the like never do.
local lootOpen, lootUntil = false, 0
local function looting() return lootOpen or GetTime() < lootUntil end

local function counting()
    local s = G.Session()
    if s.running then return true end
    if not looting() then return false end
    -- Resume a session held since login, or start on the first loot after a reset (option)
    if s.held or (G.Settings().autoStart and G.Empty()) then
        G.Start()
        return true
    end
    return false
end

local crafting = {} -- open profession windows
local craftUntil = 0 -- a moment after one closes, for the last bag update
local function isCrafting()
    if next(crafting) then heal(crafting) end
    return next(crafting) ~= nil or GetTime() < craftUntil
end
G.Crafting = isCrafting

local function lookAtBags()
    local new, newLinks = snapshot()
    if isCrafting() and not paused() then
        local got, lost = gains(counts, new)
        if G.Running() then
            local changed = false
            for id, n in pairs(lost) do
                if useMaterials(id, n) then changed = true end
            end
            for _, g in ipairs(got) do
                record(g.key, g.qty, newLinks[g.key] or links[g.key], "craft")
                changed = true
            end
            if changed then listeners() end
        end
    elseif not paused() then
        local got = gains(counts, new)
        if #got > 0 and counting() then
            for _, g in ipairs(got) do record(g.key, g.qty, newLinks[g.key] or links[g.key]) end
            listeners()
        end
    end
    counts, links = new, newLinks
end

local bagTimer
local function bagsChanged()
    if bagTimer then return end
    bagTimer = true
    C_Timer.After(0.3, function() bagTimer = nil; lookAtBags() end)
end

local function moneyChanged()
    local now = GetMoney()
    local d = now - (lastMoney or now)
    lastMoney = now
    if d > 0 and not paused() and counting() then
        local s = G.Session()
        s.money = (s.money or 0) + d
        listeners()
    end
end

-- Windows that pause counting: by event pairs (older clients) and by the interaction manager (newer ones).
local PAUSE_EVENTS = {
    MERCHANT_SHOW = "merchant", MERCHANT_CLOSED = "merchant",
    MAIL_SHOW = "mail", MAIL_CLOSED = "mail",
    AUCTION_HOUSE_SHOW = "ah", AUCTION_HOUSE_CLOSED = "ah",
    TRADE_SHOW = "trade", TRADE_CLOSED = "trade",
    BANKFRAME_OPENED = "bank", BANKFRAME_CLOSED = "bank",
    GUILDBANKFRAME_OPENED = "gbank", GUILDBANKFRAME_CLOSED = "gbank",
    TRADE_SKILL_SHOW = "craft", TRADE_SKILL_CLOSE = "craft",
    CRAFT_SHOW = "craft2", CRAFT_CLOSE = "craft2",
}
local OPENS = { MERCHANT_SHOW = true, MAIL_SHOW = true, AUCTION_HOUSE_SHOW = true, TRADE_SHOW = true, BANKFRAME_OPENED = true,
    GUILDBANKFRAME_OPENED = true, TRADE_SKILL_SHOW = true, CRAFT_SHOW = true }
local function interactionTypes()
    local E = _G.Enum and _G.Enum.PlayerInteractionType
    if not E then return {} end
    local t = {}
    for _, name in ipairs({ "Merchant", "MailInfo", "Auctioneer", "TradePartner", "Banker", "GuildBanker", "AccountBanker", "Professions" }) do
        if E[name] then t[E[name]] = "pi" .. name end
    end
    return t
end
local PI

-- Profession windows don't pause: what happens in them counts as crafting (see lookAtBags).
local CRAFT = { craft = true, craft2 = true, piProfessions = true }
local function openPause(why)
    if CRAFT[why] then crafting[why] = true else pausedBy[why] = true end
end
local function closePause(why)
    if CRAFT[why] then
        if crafting[why] then crafting[why] = nil; craftUntil = GetTime() + 1.5 end
        return
    end
    if not pausedBy[why] then return end
    pausedBy[why] = nil
    pauseUntil = GetTime() + 1.5
    -- Look again once things settle, so items and money moved through the window become the new starting point.
    C_Timer.After(1.6, function()
        counts, links = snapshot()
        lastMoney = GetMoney()
    end)
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, ...)
    if event == "BAG_UPDATE_DELAYED" or event == "BAG_UPDATE" or event == "UNIT_INVENTORY_CHANGED" then
        bagsChanged()
    elseif event == "LOOT_READY" or event == "LOOT_OPENED" then
        lootOpen = true
    elseif event == "LOOT_CLOSED" then
        lootOpen = false
        lootUntil = GetTime() + 2
    elseif event == "PLAYER_MONEY" then
        moneyChanged()
    elseif event == "QUEST_TURNED_IN" then
        local _, _, money = ...
        if type(money) == "number" and money > 0 and not paused() and G.Running() then
            local s = G.Session()
            s.quest = (s.quest or 0) + money
            listeners()
        end
    elseif event == "PLAYER_FLAGS_CHANGED" then
        local isAfk = readAfk()
        if isAfk ~= afk then afk = isAfk; syncClock(); listeners() end
    elseif event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" then
        local why = PI and PI[...]
        if why then openPause(why) end
    elseif event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" then
        local why = PI and PI[...]
        if why then closePause(why) end
    elseif PAUSE_EVENTS[event] then
        if OPENS[event] then openPause(PAUSE_EVENTS[event]) else closePause(PAUSE_EVENTS[event]) end
    elseif event == "PLAYER_LOGIN" then
        local s = G.Session()
        G.Settings()
        if s.running then s.running = false; s.held = true end
        PI = interactionTypes()
        counts, links = snapshot()
        lastMoney = GetMoney()
        afk = readAfk()
        syncClock()
    elseif event == "PLAYER_ENTERING_WORLD" then
        -- After a loading screen the bags are read afresh, so items the game fills in late never look like loot.
        C_Timer.After(1, function() counts, links = snapshot() end)
    elseif event == "PLAYER_LOGOUT" then
        stopClock()
    end
end)
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_LOGOUT", "PLAYER_ENTERING_WORLD", "LOOT_READY", "LOOT_OPENED", "LOOT_CLOSED",
    "BAG_UPDATE_DELAYED", "PLAYER_MONEY", "QUEST_TURNED_IN",
    "PLAYER_FLAGS_CHANGED", "UNIT_INVENTORY_CHANGED", "PLAYER_INTERACTION_MANAGER_FRAME_SHOW",
    "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" }) do
    pcall(events.RegisterEvent, events, e)
end
-- Some of these don't exist on every client; registering an unknown event throws, so each is tried on its own.
for e in pairs(PAUSE_EVENTS) do pcall(events.RegisterEvent, events, e) end
