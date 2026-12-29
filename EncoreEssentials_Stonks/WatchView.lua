-- Encore-Stonks: the Watchlist page of the Stonks window (Det, 2026-12-07). Picked from the tree on the left of the
-- Stonks window (Browser.lua), it takes the place of the item list: every watched item with your price, the lowest
-- price Stonks last saw, how far that is from yours, the 7-day average and when it was seen, in two groups (under
-- your price first). Click an item for its graph (Panel.lua draws your price on it as a dashed line); right-click to
-- change or stop watching. The crafts you track (Craft.lua) are a group below them, with their own columns.
local _, ns = ...
local Stonks = ns.Stonks
local U = ns.UI
local View = {}
ns.WatchView = View

local TEAL_SOFT, DIM, GOLD = U.TEAL_SOFT, U.DIM, U.GOLD
local setColor, gradient, coin, coinShort = U.setColor, U.gradient, U.coin, U.coinShort
local itemName, itemIcon, itemQualityColor, linkFor = U.itemName, U.itemIcon, U.itemQualityColor, U.linkFor
local floor = math.floor

local ROW_H, HEAD_ROW_H = 26, 22

local function sortState()
    local s = Stonks:Settings()
    if type(s.watchSort) ~= "table" or not s.watchSort.id then s.watchSort = { id = "vs", desc = false } end
    return s.watchSort
end

local function craftSort()
    local s = Stonks:Settings()
    if type(s.craftSort) ~= "table" or not s.craftSort.id then s.craftSort = { id = "profit", desc = true } end
    return s.craftSort
end

-- "now", "25m ago", "3h ago", "2d ago"
local function ago(at)
    if not at or at <= 0 then return nil end
    local d = time() - at
    if d < 120 then return "now" end
    if d < 3600 then return floor(d / 60) .. "m ago" end
    if d < 86400 then return floor(d / 3600) .. "h ago" end
    return floor(d / 86400) .. "d ago"
end
View.Ago = ago

local function shortName(who)
    if not who then return nil end
    return (Ambiguate and Ambiguate(who, "short")) or who
end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------
local function rowMenu(owner, d)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
    local W = Stonks.Watch
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle(d.name or itemName(d.key))
        if d.craft then
            root:CreateButton("Stop tracking", function() Stonks.Craft.Track(d.key, false) end)
            root:CreateButton("Show its materials", function() Stonks:ShowItem(d.key, { tab = "craft" }) end)
        else
            root:CreateButton("Change your price...", function() W.Edit(d.id) end)
            root:CreateButton("Stop watching", function() W.Remove(d.id) end)
            root:CreateButton("Show its graph", function() Stonks:ShowItem(d.key) end)
        end
        root:CreateButton("Link in chat", function()
            local link = linkFor(d.key)
            if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
        end)
    end)
end

local function initRow(row)
    if row.built then return end
    row.built = true
    row:SetHeight(ROW_H)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.stripe = row:CreateTexture(nil, "BACKGROUND")
    row.stripe:SetAllPoints()
    row.stripe:SetColorTexture(1, 1, 1, 0.03)
    row.sel = row:CreateTexture(nil, "BACKGROUND", nil, 1)
    row.sel:SetAllPoints()
    gradient(row.sel, "HORIZONTAL", 0.76, 0.08, 0.05, 0.55, 0.23, 0.01, 0, 0.15)
    row.edge = row:CreateTexture(nil, "ARTWORK")
    row.edge:SetPoint("TOPLEFT", 0, -2)
    row.edge:SetPoint("BOTTOMLEFT", 0, 2)
    row.edge:SetWidth(2)
    row.edge:SetColorTexture(TEAL_SOFT[1], TEAL_SOFT[2], TEAL_SOFT[3], 0.9)
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.9, 0.6, 0.08)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(20, 20)
    row.icon:SetPoint("LEFT", 6, 0)
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    row.name:SetPoint("RIGHT", -410, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row.head = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.head:SetPoint("LEFT", 8, -2)
    local function col(x)
        local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetPoint("RIGHT", x, 0)
        return fs
    end
    row.target, row.low, row.vs, row.avg, row.seen = col(-326), col(-246), col(-186), col(-106), col(-6)
    setColor(row.seen, DIM)
    row:SetScript("OnClick", function(self, button)
        local d = self.data
        if not d or d.heading then return end
        if button == "RightButton" then return rowMenu(self, d) end
        if IsModifiedClick("CHATLINK") then
            local link = linkFor(d.key)
            if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
            return
        end
        Stonks:ShowItem(d.key, d.craft and { tab = "craft" } or nil)
    end)
    U.tooltip(row, function(tt, self)
        local d = self.data
        if not d or d.heading then return tt:SetText(d and d.tip or "") end
        local link = linkFor(d.key)
        if link then tt:SetHyperlink(link) else tt:SetText(d.name or itemName(d.key)) end
        if d.craft then
            tt:AddLine("Click: materials and their cost. Right-click: stop tracking.", DIM[1], DIM[2], DIM[3])
            return
        end
        local W = Stonks.Watch
        local w = W.Get(d.id) or {}
        tt:AddLine(" ")
        if w.pct and not w.price then
            tt:AddDoubleLine("Your price", w.pct .. "% under the 7-day average" .. (d.target and (": " .. coin(d.target)) or ""), TEAL_SOFT[1], TEAL_SOFT[2], TEAL_SOFT[3], 1, 1, 1)
        else
            tt:AddDoubleLine("Your price", d.target and coin(d.target) or "?", TEAL_SOFT[1], TEAL_SOFT[2], TEAL_SOFT[3], 1, 1, 1)
        end
        if w.qty then tt:AddDoubleLine("Buy up to", tostring(w.qty), 1, 0.82, 0, 1, 1, 1) end
        if w.guild == false then tt:AddLine("Guild scans don't alert for this item.", DIM[1], DIM[2], DIM[3]) end
        local hits = W.Hits(d.id)
        tt:AddLine(" ")
        if #hits == 0 then
            tt:AddLine("Not seen under your price yet.", DIM[1], DIM[2], DIM[3])
        else
            tt:AddLine("Seen under your price", GOLD[1], GOLD[2], GOLD[3])
            for i = 1, math.min(6, #hits) do
                local h = hits[i]
                local left = date("%a %d %b, %H:00", h.at) .. "   " .. (h.who and ("guild scan by " .. shortName(h.who)) or "your scan")
                local right = ((h.qty and h.qty > 0) and (h.qty .. " at ") or "") .. coin(h.price)
                tt:AddDoubleLine(left, right, 1, 1, 1, 1, 1, 1)
            end
        end
        tt:AddLine(" ")
        tt:AddLine("Click: price history. Right-click: change or stop watching.", DIM[1], DIM[2], DIM[3])
    end)
end

local function fillRow(row, d, selectedKey)
    initRow(row)
    row.data = d
    local isHead = d.heading and true or false
    row.head:SetShown(isHead)
    if d.craftHead and not row.crafts then
        row.crafts = CreateFrame("Frame", nil, row)
        row.crafts:SetAllPoints()
        row.crafts.refresh = U.SortHeader(row.crafts, {
            { id = "cost", label = "Materials", point = "RIGHT", x = -326, width = 78, desc = true, tip = "What the materials for one craft cost, at each one's lowest buyout on the last day seen." },
            { id = "sale", label = "Sells for", point = "RIGHT", x = -246, width = 78, desc = true, tip = "What one craft sells for, after the 5% auction house cut." },
            { id = "profit", label = "Profit", point = "RIGHT", x = -106, width = 78, desc = true, tip = "Sells for, less the materials." },
            { id = "profit7", label = "7-day profit", point = "RIGHT", x = -6, width = 96, desc = true, tip = "The same with the averages of the last 7 days." },
        }, craftSort(), function() d.render() end)
    end
    if row.crafts then
        row.crafts:SetShown(d.craftHead == true)
        row.crafts.refresh()
    end
    for _, k in ipairs({ "icon", "name", "target", "low", "vs", "avg", "seen" }) do row[k]:SetShown(not isHead) end
    row.edge:SetShown(not isHead and d.hit)
    if isHead then
        row:SetHeight(HEAD_ROW_H)
        row.stripe:Hide()
        row.sel:Hide()
        row.head:SetText(d.text)
        setColor(row.head, d.hitGroup and TEAL_SOFT or GOLD)
        return
    end
    row:SetHeight(ROW_H)
    row.stripe:SetShown(d.index % 2 == 0)
    row.sel:SetShown(d.key == selectedKey)
    row.icon:SetTexture(itemIcon(d.key))
    row.name:SetText(d.name)
    row.name:SetTextColor(itemQualityColor(d.key))
    if d.craft then
        row.target:SetText(coinShort(d.cost))
        row.low:SetText(coinShort(d.sale))
        row.vs:SetText("")
        row.avg:SetText(U.coinSigned(d.profit))
        row.seen:SetText(U.coinSigned(d.profit7))
        return
    end
    row.target:SetText(d.target and coinShort(d.target) or "|cff888888?|r")
    row.low:SetText(d.low and coinShort(d.low) or "")
    if d.vs then
        row.vs:SetText(("%+d%%"):format(floor(d.vs + (d.vs < 0 and -0.5 or 0.5))))
        if d.vs < 0 then setColor(row.vs, TEAL_SOFT) else setColor(row.vs, DIM) end
    else
        row.vs:SetText("")
    end
    row.avg:SetText(d.avg7 and coinShort(d.avg7) or "")
    local when = ago(d.seenAt)
    row.seen:SetText(when and (when .. (d.seenWho and "  ·  guild" or "  ·  you")) or "not seen yet")
end

---------------------------------------------------------------------------
-- Building the list
---------------------------------------------------------------------------
local function value(d, id)
    if id == "name" then return d.name end
    return d[id]
end

-- Rows for the list and the counts: total watched, under your price, shown after the search.
local function buildRows(search, render)
    local W = Stonks.Watch
    local under, other, total = {}, {}, 0
    search = (search or ""):lower()
    for id, w in pairs(W.List()) do
        total = total + 1
        local key = tostring(id)
        local seen = W.Seen(id)
        local d = { id = id, key = key, name = itemName(key) }
        d.target = W.Target(id)
        d.low = seen and seen.price or nil
        d.seenAt = seen and seen.at or 0
        d.seenWho = seen and seen.src == "guild" and seen.who or nil
        d.avg7 = W.Average(id)
        d.vs = (d.low and d.target and d.target > 0) and (d.low - d.target) / d.target * 100 or nil
        d.hit = d.low ~= nil and d.target ~= nil and d.low < d.target
        d.added = w.added or 0
        if search == "" or (d.name or ""):lower():find(search, 1, true) then
            if d.hit then under[#under + 1] = d else other[#other + 1] = d end
        end
    end
    local sort = sortState()
    U.SortRows(under, sort, value)
    U.SortRows(other, sort, value)
    local rows, n = {}, 0
    local function group(list, text, tip, hitGroup)
        if #list == 0 then return end
        rows[#rows + 1] = { heading = true, text = text .. " (" .. #list .. ")", tip = tip, hitGroup = hitGroup }
        for _, d in ipairs(list) do
            n = n + 1
            d.index = n
            rows[#rows + 1] = d
        end
    end
    group(under, "Under your price", "The last price Stonks saw for these is under yours.", true)
    group(other, "Watching", "Not seen under your price since you added them, or seen above it last.", false)

    local crafts = {}
    for id in pairs(W.Settings().crafts) do
        total = total + 1
        local key = tostring(id)
        local c = Stonks.Craft.Numbers(key) or { cost = {}, sale = {}, profit = {} }
        local d = { id = id, key = key, name = itemName(key), craft = true, cost = c.cost.last, sale = c.sale.last,
            profit = c.profit.last, profit7 = c.profit.avg7 }
        if search == "" or d.name:lower():find(search, 1, true) then crafts[#crafts + 1] = d end
    end
    U.SortRows(crafts, craftSort(), value)
    group(crafts, "Tracked crafts", "Crafted items you track, with what their materials cost. Add one with Track craft on its Materials graph.", false)
    if #crafts > 0 then
        local heading = rows[#rows - #crafts]
        heading.craftHead, heading.render = true, render
    end
    return rows, total, #under
end

---------------------------------------------------------------------------
-- The page: a sortable list in a well, an empty-list note, and a footer with Add item and the counts.
---------------------------------------------------------------------------
function View.Create(frame)
    local pane = U.well(frame)
    local head = CreateFrame("Frame", nil, pane)
    head:SetPoint("TOPLEFT", 3, -3)
    head:SetPoint("TOPRIGHT", -17, -3)
    head:SetHeight(18)
    local headBg = head:CreateTexture(nil, "BACKGROUND")
    headBg:SetAllPoints()
    gradient(headBg, "VERTICAL", 0.09, 0.06, 0.04, 1, 0.17, 0.13, 0.09, 1)
    U.SortHeader(head, {
        { id = "name", label = "Item", point = "LEFT", x = 32, width = 160, tip = "Item name." },
        { id = "target", label = "Your price", point = "RIGHT", x = -326, width = 78, desc = true, tip = "Alerts and buying go for listings under this price. A price set as a percentage follows the 7-day average." },
        { id = "low", label = "Lowest seen", point = "RIGHT", x = -246, width = 78, tip = "The lowest price Stonks saw the last time it saw the item: your scans, Auctionator searches and guild members' hourly scans." },
        { id = "vs", label = "vs yours", point = "RIGHT", x = -186, width = 56, tip = "Lowest seen against your price. Below zero: under your price." },
        { id = "avg7", label = "7-day avg", point = "RIGHT", x = -106, width = 76, desc = true, tip = "Average of the daily lows over the last 7 days." },
        { id = "seenAt", label = "Seen", point = "RIGHT", x = -6, width = 96, desc = true, tip = "When the lowest price was seen, and whether by your own scan or a guild member's." },
    }, sortState(), function() pane:Render() end)
    local holder = CreateFrame("Frame", nil, pane)
    holder:SetPoint("TOPLEFT", 0, -21)
    holder:SetPoint("BOTTOMRIGHT")
    local list = U.CreateList(holder, "EncoreStonksWatchRowTemplate", ROW_H, function(row, d)
        fillRow(row, d, Stonks:PanelKey())
    end)
    if list.GetView and list:GetView() and list:GetView().SetElementExtentCalculator then
        list:GetView():SetElementExtentCalculator(function(_, d) return d.heading and HEAD_ROW_H or ROW_H end)
    end

    local empty = pane:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    empty:SetPoint("TOPLEFT", 30, -70)
    empty:SetPoint("TOPRIGHT", -30, -70)
    empty:SetJustifyH("CENTER")
    empty:SetSpacing(4)
    setColor(empty, DIM)

    -- Footer, where the item list has its credit line and page arrows
    local footer = CreateFrame("Frame", nil, frame)
    footer:SetPoint("BOTTOMLEFT", 12, 3)
    footer:SetPoint("BOTTOMRIGHT", -14, 3)
    footer:SetHeight(24)
    local add = _G.EncoreEssentials.UI.Button(footer, "Add item", function() Stonks.Watch.Edit(nil) end, 84)
    add:SetPoint("LEFT", 4, 0)
    _G.EncoreEssentials.UI.Tooltip(add, "Add item", "Pick an item by name, or Alt-click any item in your bags or a chat link.")
    local sum = footer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sum:SetPoint("LEFT", add, "RIGHT", 10, 0)
    sum:SetPoint("RIGHT", -4, 0)
    sum:SetJustifyH("LEFT")
    sum:SetWordWrap(false)
    setColor(sum, DIM)
    pane.footer = footer

    -- Returns the text for the window's count line.
    function pane:Render(search)
        if search ~= nil then self.search = search end
        local rows, total, under = buildRows(self.search, function() pane:Render() end)
        list:SetDataProvider(CreateDataProvider(rows), ScrollBoxConstants.RetainScrollPosition)
        if total == 0 then
            empty:SetText("Your watchlist is empty.\n\nAlt-click an item in your bags or a chat link, or use Add item below. Stonks tells you when one is seen under your price, in your scans or a guild member's.\n\nTo follow what a craft costs, open a crafted item's graph, pick Materials and press Track craft.")
            empty:Show()
        elseif #rows == 0 then
            empty:SetText("No watched item matches the search.")
            empty:Show()
        else
            empty:Hide()
        end
        local alt = Stonks.Watch.Settings().altClick and "  ·  Alt-click any item to add it" or ""
        sum:SetText(total == 0 and "" or (("%d watched, %d under your price%s"):format(total, under, alt)))
        return total == 0 and "" or (("%d items on your watchlist"):format(total))
    end

    function pane:Highlight()
        list:ForEachFrame(function(row)
            if row.data and not row.data.heading then row.sel:SetShown(row.data.key == Stonks:PanelKey()) end
        end)
    end

    pane:Hide()
    footer:Hide()
    return pane
end
