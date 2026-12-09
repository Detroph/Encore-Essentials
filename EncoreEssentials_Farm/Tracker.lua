-- Encore-Farm: the Gold per hour window (Det picked the small tracker, 2026-12-07). The session clock with
-- Start/Pause and Reset, the two rates big (Raw profit, Potential profit), and the loot list below, on the right or on the left
-- (option), in two modes: History (every loot, newest first) and Total (each item once with its count). The cog opens
-- "How items are valued": a switch per item category, rarities for weapons and armour, the auction price source.
-- Counting lives in Counter.lua. /efarm opens it.
local _, ns = ...
local U = ns.UI
local G = ns.G
local Encore = _G.EncoreEssentials
local UI = Encore.UI

local GetItemInfo = C_Item and C_Item.GetItemInfo or _G.GetItemInfo
local GetItemIconByID = C_Item and C_Item.GetItemIconByID or _G.GetItemIcon
local floor = math.floor

local SUM_W, SUM_H = 270, 108 -- the rates block: its width beside the list, its height above it
-- Det 2026-12-07 ("too large"): smaller defaults, and a window scale (G.SCALES) in the cog and Options.
local DEFAULT_SIZE = { compact = { 300, 184 }, bottom = { 300, 360 }, side = { 620, 230 } }
G.SCALES = { { 0.7, "70%" }, { 0.8, "80%" }, { 0.9, "90%" }, { 1, "100%" } }

local frame, valueFrame, sum, list, ticker
local function applyScale()
    local sc = G.Settings().scale or 0.8
    if frame then frame:SetScale(sc) end
    if valueFrame then valueFrame:SetScale(sc) end
end
local rawTip, profitTip
local tables = {} -- [mode] = UI.Table, rebuilt when the list's width changes
local tableWidth

local function coins(c) return UI.Coins(c, true) end
local USED = { 1, 0.45, 0.40 } -- materials used in a craft (taken off the session)
local function clock(secs)
    secs = floor(secs or 0)
    return ("%d:%02d:%02d"):format(floor(secs / 3600), floor(secs / 60) % 60, secs % 60)
end
local function qualityColour(q)
    if q and C_Item and C_Item.GetItemQualityColor then
        local r, g, b = C_Item.GetItemQualityColor(q)
        if r then return { r, g, b } end
    end
    return UI.INK
end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------
local function itemOf(key, link)
    local id, bound = G.SplitKey(key)
    local name, _, q = GetItemInfo(link or id)
    if not name and link then name = link:match("%[(.-)%]") end
    return id, bound, name or ("Item " .. tostring(id)), q
end

local function rowValues(r)
    local way, why, vendor, price = G.Value(r.id, r.bound)
    r.way, r.why, r.vendorEach, r.priceEach = way, why, vendor, price
    r.vendor = vendor * r.qty
    r.auction = price and price * r.qty or nil
    r.counted = (way == "ah" and price or vendor) * r.qty
    return r
end

local function historyRows()
    local out = {}
    for _, h in ipairs(G.Session().history) do
        local id, bound, name, q = itemOf(h.key, h.link)
        out[#out + 1] = rowValues({ id = id, bound = bound, name = name, q = q, qty = h.qty, link = h.link, at = h.at, n = h.n, kind = h.kind })
    end
    return out
end
local function totalRows()
    local out = {}
    for key, t in pairs(G.Session().totals) do
        local id, bound, name, q = itemOf(key, t.link)
        out[#out + 1] = rowValues({ id = id, bound = bound, name = name, q = q, qty = t.qty, link = t.link })
    end
    return out
end

local function cellText(r, key)
    if key == "name" then
        local name = r.name
        if r.kind == "craft" then name = name .. "  |cff9a8a72crafted|r" elseif r.kind == "used" then name = name .. "  |cff9a8a72used in a craft|r" end
        return name, qualityColour(r.q), (GetItemIconByID and GetItemIconByID(r.id)) or 134400
    elseif key == "at" then return date("%H:%M", r.at), UI.DIM
    elseif key == "qty" then
        if r.qty < 0 then return tostring(r.qty), USED end
        return (r.kind == "craft" and "+" or "") .. tostring(r.qty)
    elseif key == "vendor" then return coins(r.vendor)
    elseif key == "auction" then
        if not r.auction then return "-", UI.DIM end
        return coins(r.auction)
    elseif key == "counted" then
        if r.counted < 0 then return coins(r.counted), USED end
        return coins(r.counted), r.way == "ah" and U.TEAL_SOFT or nil
    elseif key == "way" then return r.way == "ah" and "AH" or "Vendor", r.way == "ah" and U.TEAL_SOFT or UI.DIM
    end
end
local function cellValue(r, key)
    if key == "name" then return r.name
    elseif key == "at" then return r.n or r.at
    elseif key == "way" then return r.way
    end
    return r[key]
end

local function rowTooltip(r, tip)
    if r.link then tip:SetHyperlink(r.link) else tip:SetItemByID(r.id) end
    tip:AddLine(" ")
    if r.kind == "craft" then tip:AddLine("Crafted this session: added to your profit.", U.TEAL_SOFT[1], U.TEAL_SOFT[2], U.TEAL_SOFT[3], true)
    elseif r.kind == "used" then tip:AddLine("Used in a craft: taken off your profit.", USED[1], USED[2], USED[3], true) end
    if r.at then tip:AddDoubleLine(r.kind == "craft" and "Crafted" or (r.kind == "used" and "Used" or "Looted"), date("%H:%M:%S", r.at), UI.GOLD[1], UI.GOLD[2], UI.GOLD[3], 1, 1, 1) end
    tip:AddDoubleLine("Vendor price", UI.Coins(r.vendorEach) .. (math.abs(r.qty) > 1 and (" x" .. math.abs(r.qty)) or ""), UI.GOLD[1], UI.GOLD[2], UI.GOLD[3], 1, 1, 1)
    local src = G.Settings().source
    for _, s in ipairs(G.SOURCES) do if s[1] == src then src = s[2] end end
    tip:AddDoubleLine("Auction price", r.priceEach and (UI.Coins(r.priceEach) .. (math.abs(r.qty) > 1 and (" x" .. math.abs(r.qty)) or "")) or "none",
        UI.GOLD[1], UI.GOLD[2], UI.GOLD[3], 1, 1, 1)
    tip:AddLine(src .. (G.Settings().cut and ", after the 5% cut" or ""), UI.DIM[1], UI.DIM[2], UI.DIM[3])
    tip:AddDoubleLine("Counts in Potential profit", (r.way == "ah" and "AH: " or "Vendor: ") .. UI.Coins(r.counted),
        UI.GOLD[1], UI.GOLD[2], UI.GOLD[3], 1, 1, 1)
    tip:AddLine(r.why, UI.DIM[1], UI.DIM[2], UI.DIM[3])
end

---------------------------------------------------------------------------
-- The list: History or Total, columns fitted to its width
---------------------------------------------------------------------------
local function columns(mode, w)
    local wide = w >= 420
    local fixed, cols = 0, {}
    local function add(c) cols[#cols + 1] = c; fixed = fixed + c.w + 6 end
    if mode == "history" then add({ key = "at", head = "When", w = 38 }) end
    local name = { key = "name", head = "Item", w = 100, icon = true }
    cols[#cols + 1] = name
    add({ key = "qty", head = "Qty", w = 30, right = true })
    if wide then
        add({ key = "vendor", head = "Vendor", w = 66, right = true })
        add({ key = "auction", head = "Auction", w = 66, right = true })
    end
    add({ key = "counted", head = "Counted", w = 66, right = true })
    add({ key = "way", head = "As", w = 40 })
    name.w = math.max(80, w - fixed - 30)
    return cols
end

local function sortState(mode)
    local g = G.Settings()
    g.sort = type(g.sort) == "table" and g.sort or {}
    if type(g.sort[mode]) ~= "table" then
        g.sort[mode] = mode == "history" and { key = "at", desc = true } or { key = "counted", desc = true }
    end
    return g.sort[mode]
end

local function buildTables()
    local w = floor((list.body:GetWidth() or 0) + 0.5)
    if w < 10 or w == tableWidth then return end
    tableWidth = w
    for mode, t in pairs(tables) do t:Hide(); tables[mode] = nil end
    for _, mode in ipairs({ "history", "total" }) do
        local t = UI.Table(list.body, columns(mode, w), {
            sort = sortState(mode), rowHeight = 18, tooltip = rowTooltip,
            onRowClick = function(r, button)
                if button == "LeftButton" and IsModifiedClick and IsModifiedClick("CHATLINK") and r.link and ChatEdit_InsertLink then
                    ChatEdit_InsertLink(r.link)
                end
            end,
        })
        t:SetAllPoints(list.body)
        t:Hide()
        tables[mode] = t
    end
end

local function renderList()
    if not (list and list:IsShown()) then return end
    buildTables()
    local mode = G.Settings().listMode == "total" and "total" or "history"
    list.history:SetOn(mode == "history")
    list.total:SetOn(mode == "total")
    for m, t in pairs(tables) do t:SetShown(m == mode) end
    local t = tables[mode]
    if not t then return end
    local rows = mode == "history" and historyRows() or totalRows()
    t:SetRows(rows, cellText, cellValue)
    list.empty:SetShown(#rows == 0)
end

---------------------------------------------------------------------------
-- The rates block
---------------------------------------------------------------------------
local function rateCard(parent, label)
    local c = CreateFrame("Frame", nil, parent)
    -- Slim (Det 2026-12-07 "too big"): name and rate on one line, what it counts and the total under them.
    c:SetHeight(38)
    UI.Card(c)
    c.label = UI.Text(c, "GameFontNormalSmall", label, UI.GOLD)
    c.label:SetPoint("TOPLEFT", 8, -6)
    c.sub = UI.Text(c, "GameFontHighlightSmall", "", UI.DIM)
    c.sub:SetPoint("TOPLEFT", 8, -21)
    c.sub:SetPoint("RIGHT", c, "CENTER", 10, 0)
    c.sub:SetWordWrap(false)
    c.per = UI.Text(c, "GameFontNormalSmall", "/h", UI.DIM)
    c.per:SetPoint("TOPRIGHT", -8, -6)
    c.rate = UI.Text(c, "GameFontHighlight", "")
    c.rate:SetPoint("RIGHT", c.per, "LEFT", -3, 0)
    c.rate:SetJustifyH("RIGHT")
    c.total = UI.Text(c, "GameFontHighlightSmall", "", UI.DIM)
    c.total:SetPoint("TOPRIGHT", -8, -21)
    c.total:SetJustifyH("RIGHT")
    return c
end

local function auctionCategories()
    local g, n = G.Settings(), 0
    for _ in pairs(g.cats) do n = n + 1 end
    local gear = 0
    for _ in pairs(g.gearQ) do gear = gear + 1 end
    if gear > 0 then n = n + 1 end
    return n
end

local function renderRates()
    if not (frame and frame:IsShown()) then return end
    local t = G.Totals()
    local running = G.Running()
    frame.clock:SetText(clock(G.Elapsed()))
    UI.Color(frame.clock, running and { 1, 1, 1 } or UI.DIM)
    local state = ""
    if running and G.Paused() then state = "waiting: vendor or mail open"
    elseif running and G.Crafting() then state = "crafting"
    elseif running and G.Settings().afkPause and G.Away() then state = "paused while away"
    elseif not running and G.Held() then state = "resumes on your next loot"
    elseif not running then state = G.Empty() and (G.Settings().autoStart and "starts on your next loot" or "press Start") or "paused" end
    frame.state = state
    frame.start:SetText(running and "Pause" or (G.Empty() and "Start" or "Resume"))
    frame.start:SetOn(running)
    sum.vendor.rate:SetText(coins(G.PerHour(t.vendor)))
    sum.vendor.total:SetText("total " .. coins(t.vendor))
    sum.vendor.sub:SetText("Money + vendoring everything")
    sum.full.rate:SetText(coins(G.PerHour(t.full)))
    UI.Color(sum.full.rate, U.TEAL_SOFT)
    sum.full.total:SetText("total " .. coins(t.full))
    local n = auctionCategories()
    sum.full.sub:SetText(n == 1 and "Auctioning 1 category" or ("Auctioning " .. n .. " categories"))
    -- The state ("crafting", "paused" ...) takes the info line when there is one; Money stays in Raw profit's tooltip.
    if state ~= "" then
        sum.info:SetText(state:sub(1, 1):upper() .. state:sub(2))
        UI.Color(sum.info, running and U.TEAL_SOFT or UI.DIM)
    else
        sum.info:SetText("Money " .. coins(t.money) .. "  ·  " .. t.items .. (t.items == 1 and " item" or " items"))
        UI.Color(sum.info, UI.DIM)
    end
end

---------------------------------------------------------------------------
-- Layout: rates block and list, the list below, right or left (option)
---------------------------------------------------------------------------
local function stateKey()
    local g = G.Settings()
    if not g.listShown then return "compact" end
    return g.side == "bottom" and "bottom" or "side"
end

local function layout()
    if not frame then return end
    local g = G.Settings()
    local c = frame.content
    sum:ClearAllPoints()
    list:ClearAllPoints()
    list:SetShown(g.listShown)
    if not g.listShown then
        sum:SetAllPoints(c)
    elseif g.side == "bottom" then
        sum:SetPoint("TOPLEFT"); sum:SetPoint("TOPRIGHT", c, "TOPRIGHT")
        sum:SetHeight(SUM_H)
        list:SetPoint("TOPLEFT", sum, "BOTTOMLEFT", 0, -6)
        list:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT")
    else
        local left = g.side == "left"
        sum:SetWidth(SUM_W)
        sum:SetPoint(left and "TOPRIGHT" or "TOPLEFT")
        sum:SetPoint(left and "BOTTOMRIGHT" or "BOTTOMLEFT")
        list:SetPoint(left and "TOPLEFT" or "TOPRIGHT")
        list:SetPoint(left and "BOTTOMRIGHT" or "BOTTOMLEFT", sum, left and "BOTTOMLEFT" or "BOTTOMRIGHT", left and -8 or 8, 0)
    end
    frame.listButton:SetText(g.listShown and "Hide list" or "Show list")
    C_Timer.After(0, function() renderList() end)
end

-- The window keeps one size per arrangement: rates only, list below, list beside.
local function applySize()
    local g = G.Settings()
    local key = stateKey()
    g.win.sizes = type(g.win.sizes) == "table" and g.win.sizes or {}
    if g.win.sizesV ~= 3 then g.win.sizes, g.win.sizesV = {}, 3 end -- sizes saved before the smaller defaults
    local size = g.win.sizes[key] or DEFAULT_SIZE[key]
    frame:SetSize(size[1], size[2])
    g.win.size = { size[1], size[2] }
end

local function setListShown(on)
    G.Settings().listShown = on
    applySize()
    layout()
end
function G.SetScale(sc)
    G.Settings().scale = sc
    applyScale()
end
function G.SetSide(side)
    G.Settings().side = side
    if frame then applySize(); layout() end
end

---------------------------------------------------------------------------
-- How items are valued (the cog)
---------------------------------------------------------------------------
local function refreshAll()
    renderRates()
    renderList()
    if valueFrame and valueFrame:IsShown() and valueFrame.Sync then valueFrame:Sync() end
end
G.Refresh = refreshAll

local QUALITY_NAMES = { [2] = "Uncommon", [3] = "Rare", [4] = "Epic" }
local function createValueFrame()
    local f = UI.Window({ name = "EncoreFarmValue", title = "How items are valued", icon = U.TEX.market, width = 300, height = 612 })
    local c = f.content
    local g = G.Settings()
    local y = -2
    local function heading(text)
        local h = UI.Text(c, "GameFontNormal", text, UI.GOLD)
        h:SetPoint("TOPLEFT", 0, y)
        y = y - 20
        return h
    end
    local syncs = {}
    local function switchRow(label, get, set, tip)
        local row = CreateFrame("Frame", nil, c)
        row:SetSize(272, 22)
        row:SetPoint("TOPLEFT", 0, y)
        local s = UI.Switch(row, function(self) set(not self.on); refreshAll() end)
        s:SetPoint("LEFT")
        local fs = UI.Text(row, "GameFontHighlight", label)
        fs:SetPoint("LEFT", s, "RIGHT", 8, 0)
        if tip then UI.Tooltip(row, label, tip); row:EnableMouse(true) end
        syncs[#syncs + 1] = function()
            local on = get()
            s:SetOn(on)
            UI.Color(fs, on and UI.INK or UI.DIM)
        end
        y = y - 24
    end

    heading("Auction in Potential profit")
    for _, classID in ipairs(G.CLASSES) do
        local name = G.ClassName(classID)
        switchRow(name, function() return g.cats[classID] == true end, function(on) g.cats[classID] = on or nil end)
    end
    y = y - 4
    local gear = UI.Text(c, "GameFontHighlight", "Weapons and armour", UI.INK)
    gear:SetPoint("TOPLEFT", 0, y)
    local gearNote = UI.Text(c, "GameFontHighlightSmall", "bind on equip", UI.DIM)
    gearNote:SetPoint("LEFT", gear, "RIGHT", 6, 0)
    y = y - 20
    local x = 0
    for _, q in ipairs(G.GEAR_QUALITIES) do
        local b = UI.Button(c, QUALITY_NAMES[q], function(self)
            g.gearQ[q] = (not g.gearQ[q]) or nil
            refreshAll()
        end, 86)
        b:SetPoint("TOPLEFT", x, y)
        local col = qualityColour(q)
        local coloured = ("|cff%02x%02x%02x%s|r"):format(floor(col[1] * 255), floor(col[2] * 255), floor(col[3] * 255), QUALITY_NAMES[q])
        UI.Tooltip(b, QUALITY_NAMES[q] .. " weapons and armour", "Click to count bind on equip " .. QUALITY_NAMES[q]:lower() .. " weapons and armour at auction price.")
        -- Picked: white text on the picked button colour (quality colours don't read on it); not picked: the quality colour.
        syncs[#syncs + 1] = function()
            local on = g.gearQ[q] == true
            b:SetOn(on)
            b:SetText(on and QUALITY_NAMES[q] or coloured)
        end
        x = x + 90
    end
    y = y - 28
    local note = UI.Text(c, "GameFontHighlightSmall", "Soulbound and grey items always count at vendor price, and so does anything that sells for more at a vendor.", UI.DIM)
    note:SetPoint("TOPLEFT", 0, y)
    note:SetWidth(272)
    y = y - 34

    heading("Auction price")
    local choices = {}
    for _, s in ipairs(G.SOURCES) do choices[#choices + 1] = { s[1], s[2] } end
    local src = UI.Choice(c, "", choices, function(v) g.source = v; refreshAll() end, 272)
    src:SetWidth(272)
    src:SetPoint("TOPLEFT", 0, y)
    syncs[#syncs + 1] = function() src:SetValue(g.source) end
    y = y - 30
    switchRow("Take off the 5% auction cut", function() return g.cut end, function(on) g.cut = on end,
        "Count what you would really get: the auction price less the auction house's 5% cut.")
    switchRow("Stonks averages need 3+ days", function() return g.minDays end, function(on) g.minDays = on end,
        "Only use a Stonks average when it has prices from at least 3 days, so one odd price doesn't count.")
    y = y - 6
    heading("Item list")
    local side = UI.Choice(c, "", G.SIDES, function(v) G.SetSide(v) end, 272)
    side:SetWidth(272)
    side:SetPoint("TOPLEFT", 0, y)
    syncs[#syncs + 1] = function() side:SetValue(g.side) end
    y = y - 34
    heading("Window size")
    local scale = UI.Choice(c, "", G.SCALES, function(v) G.SetScale(v) end, 272)
    scale:SetWidth(272)
    scale:SetPoint("TOPLEFT", 0, y)
    syncs[#syncs + 1] = function() scale:SetValue(g.scale or 0.8) end

    function f:Sync() for _, fn in ipairs(syncs) do fn() end end
    f:SetScript("OnShow", function(self) self:Sync() end)
    return f
end

local function toggleValueFrame()
    if not valueFrame then valueFrame = createValueFrame(); applyScale() end
    if valueFrame:IsShown() then valueFrame:Hide() return end
    valueFrame:ClearAllPoints()
    valueFrame:SetPoint("TOPLEFT", frame, "TOPRIGHT", 6, 0)
    valueFrame:Show()
end
G.ToggleValuation = function() if not frame then G.Toggle() end toggleValueFrame() end

---------------------------------------------------------------------------
-- Tooltips of the two rates
---------------------------------------------------------------------------
local function moneyLine()
    return G.Settings().quest and "Money you looted and quest money" or "Money you looted (quest money is off)"
end
rawTip = function()
    local t = G.Totals()
    return moneyLine() .. ", plus selling every looted item to a vendor.\n\nMoney: " .. UI.Coins(t.money)
        .. "\nVendoring everything: " .. UI.Coins(t.vendor - t.money) .. "\nTotal: " .. UI.Coins(t.vendor)
end
profitTip = function()
    local g, t = G.Settings(), G.Totals()
    local cats = {}
    for _, classID in ipairs(G.CLASSES) do
        if g.cats[classID] then cats[#cats + 1] = G.ClassName(classID) end
    end
    local gear = {}
    for _, q in ipairs(G.GEAR_QUALITIES) do if g.gearQ[q] then gear[#gear + 1] = QUALITY_NAMES[q]:lower() end end
    if #gear > 0 then cats[#cats + 1] = table.concat(gear, ", ") .. " weapons and armour (bind on equip)" end
    local src = g.source
    for _, s in ipairs(G.SOURCES) do if s[1] == src then src = s[2] end end
    local lines = {
        moneyLine() .. ", plus vendoring your loot and auctioning the items you picked.",
        " ",
        "Auctioned: " .. (#cats > 0 and table.concat(cats, ", ") or "nothing picked (cog, top right)"),
        "Auction price: " .. src .. (g.cut and ", less the 5% auction house cut" or ""),
        g.minDays and "Stonks averages need 3+ days of prices." or nil,
        "Soulbound and grey items, and anything a vendor pays more for, count at vendor price.",
        " ",
        "Money: " .. UI.Coins(t.money),
        "Items: " .. UI.Coins(t.full - t.money),
        "Total: " .. UI.Coins(t.full),
    }
    local out = {}
    for _, l in ipairs(lines) do if l then out[#out + 1] = l end end
    return table.concat(out, "\n")
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local function createWindow()
    local g = G.Settings()
    frame = UI.Window({
        name = "EncoreFarmTracker", title = "Gold per hour", icon = U.TEX.market, strata = "MEDIUM",
        width = DEFAULT_SIZE.compact[1], height = DEFAULT_SIZE.compact[2], minW = 260, minH = 170, saved = g.win,
        cog = { tip = "How items are valued", onClick = toggleValueFrame,
            texture = U.TEX.cog },
        onResized = function(w, h)
            g.win.sizes = type(g.win.sizes) == "table" and g.win.sizes or {}
            g.win.sizes[stateKey()] = { w, h }
            renderList()
        end,
    })
    -- Escape leaves the tracker open (Det 2026-12-07); the kit lists every window for Escape, so take this one off.
    for i = #UISpecialFrames, 1, -1 do
        if UISpecialFrames[i] == "EncoreFarmTracker" then table.remove(UISpecialFrames, i) end
    end
    applySize()
    applyScale()
    local h = frame.header
    frame.clock = UI.Text(h, "GameFontHighlightLarge", "0:00:00")
    frame.clock:SetPoint("LEFT", 0, 0)
    frame.reset = UI.Button(h, "Reset", function()
        if IsShiftKeyDown() or G.Empty() then G.Reset() return end
        StaticPopup_Show("ENCORE_FARM_RESET")
    end, 50)
    frame.reset:SetPoint("RIGHT", 0, 0)
    UI.Tooltip(frame.reset, "Reset", "Start over without saving: clears the clock, money and loot of this session. Shift-click skips the question.")
    frame.save = UI.Button(h, "Save and stop", function()
        if not G.SaveAndStop() then print("|cffd9a066Encore-Farm|r: the Gold per hour session is empty, nothing to save.") end
    end, 92)
    frame.save:SetPoint("RIGHT", frame.reset, "LEFT", -4, 0)
    UI.Tooltip(frame.save, "Save and stop", "Keeps this session in Farm history (/efarm history), then starts a new one with the clock stopped.")
    frame.start = UI.Button(h, "Start", function() G.StartPause() end, 62)
    frame.start:SetPoint("RIGHT", frame.save, "LEFT", -4, 0)

    -- the rates block
    sum = CreateFrame("Frame", nil, frame.content)
    sum.vendor = rateCard(sum, "Raw profit")
    sum.vendor:SetPoint("TOPLEFT"); sum.vendor:SetPoint("TOPRIGHT")
    UI.Tooltip(sum.vendor, "Raw profit per hour", rawTip)
    sum.full = rateCard(sum, "Potential profit")
    sum.full:SetPoint("TOPLEFT", sum.vendor, "BOTTOMLEFT", 0, -4); sum.full:SetPoint("TOPRIGHT", sum.vendor, "BOTTOMRIGHT", 0, -4)
    UI.Tooltip(sum.full, "Potential profit per hour", profitTip)
    sum.info = UI.Text(sum, "GameFontHighlightSmall", "", UI.DIM)
    sum.info:SetPoint("TOPLEFT", sum.full, "BOTTOMLEFT", 2, -10)
    frame.listButton = UI.Button(sum, "Hide list", function() setListShown(not G.Settings().listShown) end, 80)
    frame.listButton:SetPoint("TOPRIGHT", sum.full, "BOTTOMRIGHT", 0, -4)

    -- the list
    list = CreateFrame("Frame", nil, frame.content)
    list.history = UI.Button(list, "History", function() g.listMode = "history"; renderList() end, 80)
    list.history:SetPoint("TOPLEFT")
    UI.Tooltip(list.history, "History", "Every loot as it came, newest at the top, with what you crafted and the materials it used.")
    list.total = UI.Button(list, "Total", function() g.listMode = "total"; renderList() end, 80)
    list.total:SetPoint("LEFT", list.history, "RIGHT", 4, 0)
    UI.Tooltip(list.total, "Total", "Each item once, with how many you looted this session.")
    list.body = CreateFrame("Frame", nil, list)
    list.body:SetPoint("TOPLEFT", 0, -28)
    list.body:SetPoint("BOTTOMRIGHT")
    list.body:SetScript("OnSizeChanged", function() if list:IsShown() then renderList() end end)
    list.empty = UI.Text(list.body, "GameFontHighlightSmall", "Nothing looted yet.", UI.DIM)
    list.empty:SetPoint("TOP", 0, -40)

    frame:SetScript("OnShow", function()
        renderRates()
        layout()
        if not ticker then ticker = C_Timer.NewTicker(1, renderRates) end
    end)
    frame:SetScript("OnHide", function()
        if ticker then ticker:Cancel(); ticker = nil end
        if valueFrame then valueFrame:Hide() end
    end)

    -- Item names and prices arrive late; redraw once they do.
    local late = CreateFrame("Frame", nil, frame)
    late:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    local pending
    late:SetScript("OnEvent", function()
        if pending or not frame:IsShown() then return end
        pending = true
        C_Timer.After(0.5, function() pending = nil; refreshAll() end)
    end)
end

local changePending
G.OnChange = function()
    if not (frame and frame:IsShown()) or changePending then return end
    changePending = true
    C_Timer.After(0.25, function() changePending = nil; refreshAll() end)
end

StaticPopupDialogs.ENCORE_FARM_RESET = {
    text = "Reset the gold per hour session without saving it? The clock, money and loot list start over.",
    button1 = YES, button2 = NO,
    OnAccept = function() G.Reset() end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

function G.Toggle()
    if not frame then createWindow() end
    frame:SetShown(not frame:IsShown())
end
function G.Show()
    if not frame then createWindow() end
    frame:Show()
end
