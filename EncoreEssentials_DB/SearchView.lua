-- Encore-DB: the detail pane of the Search all tab (redesign B, Det 2026-12-01). Clicking a result shows the item
-- here: its icon and name, how it binds, its slot, type and required level, where it comes from, what a vendor pays
-- for it and its auction price (Encore-Stonks' 7-day average), with buttons to open its place in the other tabs,
-- wish for it or link it in chat. Window.lua builds the pane (a kit well) and calls View.create, show and pick.
local _, ns = ...
local Encore = _G.EncoreEssentials

local View = {}
ns.SearchView = View

local GetItemInfo = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
local pane, picked

local BIND = { [1] = "Binds when picked up", [2] = "Binds when equipped", [3] = "Binds when used", [4] = "Quest item" }
local TAB_NAME = { dungeons = "Dungeons", world = "Collections", collections = "Collections", reputations = "Factions", pvp = "PvP" }

local function U() return ns.UI end

local function line(parent, template, colour)
    local fs = Encore.UI.Text(parent, template or "GameFontHighlightSmall", "", colour)
    fs:SetWordWrap(false)
    return fs
end

local function section(parent, text)
    local UI = Encore.UI
    local h = line(parent, "GameFontNormal", UI.GOLD)
    h:SetText(text)
    h.rule = parent:CreateTexture(nil, "ARTWORK")
    h.rule:SetHeight(1)
    h.rule:SetColorTexture(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 0.3)
    return h
end

local function place(fs, y, x)
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", x or 12, -y)
    if fs.rule then
        fs.rule:ClearAllPoints()
        fs.rule:SetPoint("TOPLEFT", 12, -(y + 18))
        fs.rule:SetPoint("TOPRIGHT", -12, -(y + 18))
    end
end

function View.create(f)
    local UI = Encore.UI
    pane = f
    f.empty = Encore.UI.Text(f, "GameFontDisable", "Click a result for its details.")
    f.empty:SetPoint("CENTER")

    local c = CreateFrame("Frame", nil, f)
    c:SetAllPoints()
    f.content = c
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetSize(52, 52)
    c.icon:SetPoint("TOPLEFT", 14, -14)
    c.iconEdge = CreateFrame("Frame", nil, c)
    c.iconEdge:SetAllPoints(c.icon)
    UI.Border(c.iconEdge, { 1, 1, 1 }, 0.8)
    c.name = Encore.UI.Text(c, "GameFontNormalLarge", "")
    c.name:SetPoint("TOPLEFT", 78, -16)
    c.name:SetWidth(310 - 78 - 10)
    if c.name.SetMaxLines then c.name:SetMaxLines(2) end
    c.ilvl = line(c, "GameFontHighlightSmall", UI.GOLD)
    c.ilvl:SetPoint("TOPLEFT", 78, -56)
    c.forever = line(c, "GameFontHighlightSmall")
    c.forever:SetPoint("LEFT", c.ilvl, "RIGHT", 12, 0)

    -- the item's own lines, on a dark card like its tooltip
    c.card = CreateFrame("Frame", nil, c)
    c.card:SetPoint("TOPLEFT", 12, -78)
    c.card:SetSize(310 - 24, 70)
    local bg = c.card:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.45)
    UI.Border(c.card, { 1, 1, 1 }, 0.08)
    c.cardL, c.cardR = {}, {}
    for i = 1, 3 do
        c.cardL[i] = line(c.card, "GameFontHighlightSmall", { 1, 1, 1 })
        c.cardL[i]:SetPoint("TOPLEFT", 10, -(9 + (i - 1) * 20))
        c.cardR[i] = line(c.card, "GameFontHighlightSmall", { 1, 1, 1 })
        c.cardR[i]:SetPoint("TOPRIGHT", -10, -(9 + (i - 1) * 20))
        c.cardR[i]:SetJustifyH("RIGHT")
    end

    c.fromHead = section(c, "Found in")
    c.from = line(c, "GameFontHighlight", UI.INK)
    c.from:SetWidth(310 - 24 - 50)
    c.chance = line(c, "GameFontHighlight", { 1, 1, 1 })

    c.priceHead = section(c, "Price")
    c.vendorLabel = line(c, "GameFontHighlightSmall", UI.DIM)
    c.vendorLabel:SetText("Vendor pays")
    c.vendor = line(c, "GameFontHighlight", { 1, 1, 1 })
    c.ahLabel = line(c, "GameFontHighlightSmall", UI.DIM)
    c.ahLabel:SetText("Auction house, 7-day average")
    c.ah = line(c, "GameFontHighlight", { 1, 1, 1 })

    c.show = UI.Button(c, "", function()
        if picked and picked.where then U().goTo(picked.where) end
    end, 310 - 24, "on")
    c.show:SetHeight(26)
    c.wish = UI.Button(c, "", function()
        if picked and Encore.ToggleWish then
            Encore:ToggleWish(picked.id)
            View.refresh()
        end
    end, 136)
    c.wish:SetHeight(24)
    c.link = UI.Button(c, "Link in chat", function()
        if picked then U().linkItem(picked.id) end
    end, 120)
    c.link:SetHeight(24)
    c.hint = Encore.UI.Text(c, "GameFontHighlightSmall", "Show in... opens the tab and the place, so you can see what else drops there.", UI.DIM)
    c.hint:SetPoint("BOTTOMLEFT", 12, 10)
    c.hint:SetWidth(310 - 24)
    c.hint:SetSpacing(2)
    View.refresh()
end

function View.show(on)
    if pane then pane:SetShown(on) end
end

-- d: a result cell (id, name, quality, icon, ilvl, req, slot, type, where, isNew, changed)
function View.pick(d)
    picked = d
    View.refresh()
end

function View.refresh()
    if not pane then return end
    local c, UI = pane.content, Encore.UI
    pane.empty:SetShown(picked == nil)
    c:SetShown(picked ~= nil)
    if not picked then return end
    local d = picked
    local _, _, _, _, _, _, _, _, _, _, sellPrice, _, _, bindType = GetItemInfo(d.id)
    c.icon:SetTexture(d.icon)
    local r, g, b = U().qualityColor(d.quality)
    c.name:SetText(d.name or "")
    c.name:SetTextColor(r, g, b)
    c.iconEdge:SetBorderColor({ r, g, b }, 0.8)
    c.ilvl:SetText(d.ilvl and ("Item Level " .. d.ilvl) or "")
    local teal = U().colors.TEAL_SOFT
    c.forever:SetText(d.isNew and "New in WoW Forever" or d.changed and "Changed in WoW Forever" or "")
    c.forever:SetTextColor(teal[1], teal[2], teal[3])

    local rows = {
        { BIND[bindType] or "", "" },
        { d.slot or "", d.type or "" },
        { d.req and ("Requires Level " .. d.req) or "", "" },
    }
    for i, row in ipairs(rows) do
        c.cardL[i]:SetText(row[1])
        c.cardR[i]:SetText(row[2])
    end

    local y = 166
    place(c.fromHead, y); y = y + 26
    place(c.from, y, 14)
    c.from:SetText(d.where and d.where.text or (d.from or "Not found in Encore-DB's lists"))
    c.chance:ClearAllPoints()
    c.chance:SetPoint("TOPRIGHT", -14, -y)
    c.chance:SetText(d.chance or "")
    y = y + 30

    place(c.priceHead, y); y = y + 26
    place(c.vendorLabel, y, 14)
    c.vendor:ClearAllPoints()
    c.vendor:SetPoint("TOPRIGHT", -14, -(y - 1))
    c.vendor:SetText((sellPrice and sellPrice > 0) and UI.Coins(sellPrice) or "|cff9d9d9d—|r")
    y = y + 22
    local soulbound = bindType == 1 or bindType == 4
    c.ahLabel:SetShown(not soulbound)
    c.ah:SetShown(not soulbound)
    if not soulbound then
        place(c.ahLabel, y, 14)
        c.ah:ClearAllPoints()
        c.ah:SetPoint("TOPRIGHT", -14, -(y - 1))
        local ah = ns.LootData and ns.LootData.Price(d.id)
        c.ah:SetText(ah and UI.Coins(ah) or "|cff9d9d9d—|r")
        y = y + 22
    end
    y = y + 12

    local w = d.where
    c.show:SetShown(w ~= nil)
    if w then
        c.show:ClearAllPoints()
        c.show:SetPoint("TOPLEFT", 12, -y)
        c.show:SetText("Show in " .. (TAB_NAME[w.tab] or U().tabText(w.tab) or "") .. ": " .. (w.text or ""))
        y = y + 32
    end
    c.wish:ClearAllPoints()
    c.wish:SetPoint("TOPLEFT", 12, -y)
    local wished = Encore.IsWished and Encore:IsWished(d.id)
    c.wish:SetText(wished and "Remove from wishlist" or "|cffffd100*|r  Add to wishlist")
    c.link:ClearAllPoints()
    c.link:SetPoint("TOPRIGHT", -12, -y)
end
