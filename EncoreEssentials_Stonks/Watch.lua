-- Encore-Stonks: the watchlist (Det, 2026-12-07). Items the player wants, each with their own price: a fixed price,
-- or a percentage under the item's 7-day average that follows the market. Stonks checks every price it sees (the
-- player's full scans and Auctionator searches, and guild members' hourly scans) and says so when one is under the
-- player's price: a notice at the top of the screen with a sound, once per item per hour, and a line in chat.
-- The Deals tab shows the list as its Watchlist card (Deals.lua). Items are added with Alt-click (bags, chat links)
-- while the auction house is closed, with a deal's right-click menu, or with Add item on the Watchlist card.
-- Saved in EncoreStonksDB.settings.watch (account-wide; the list is never shared with the guild).
local _, ns = ...
local Stonks = ns.Stonks
local U = ns.UI
local Watch = {}
Stonks.Watch = Watch

local GetItemInfo = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
local floor = math.floor
local coin = U.coin
local P = "|cffd9a066Encore-Stonks|r "
local ALERT_AGAIN = 3600 -- seconds before the same item alerts again
local NOTICE_SECONDS = 8

local reported = {}
local function safe(fn)
    return function(...)
        local ok, err = pcall(fn, ...)
        if not ok and not reported[err] then
            reported[err] = true
            print(P .. "Watchlist error: " .. tostring(err))
        end
    end
end

---------------------------------------------------------------------------
-- Saved data
---------------------------------------------------------------------------
-- items[itemID] = { price = copper (fixed) or nil, pct = percent under the 7-day average or nil, qty = most to buy
-- or nil, guild = false to skip guild scans, added = time }; seen[itemID] = { at, price, qty, src ("you"/"guild"),
-- who }: the latest price Stonks saw for it; hits[itemID] = the last HITS_KEPT times it was seen under the player's
-- price, newest first: { at, price, qty, who } (who nil = the player's own scan). lastOnline = time the player was
-- last seen online (for the "since you logged out" line).
local function W()
    local s = Stonks:Settings()
    if type(s.watch) ~= "table" then s.watch = {} end
    local w = s.watch
    if type(w.items) ~= "table" then w.items = {} end
    if type(w.seen) ~= "table" then w.seen = {} end
    if w.sound == nil then w.sound = true end
    if w.guild == nil then w.guild = true end
    if w.altClick == nil then w.altClick = true end
    if type(w.hits) ~= "table" then w.hits = {} end
    return w
end
Watch.Settings = W

function Watch.List() return W().items end
function Watch.Get(id) id = tonumber(id); return id and W().items[id] or nil end
function Watch.Seen(id) id = tonumber(id); return id and W().seen[id] or nil end
function Watch.Count()
    local n = 0
    for _ in pairs(W().items) do n = n + 1 end
    return n
end

local function changed()
    if Stonks.Deals and Stonks.Deals.Refresh then Stonks.Deals.Refresh() end
    if Stonks.OnWatchChanged then Stonks:OnWatchChanged() end
end
-- The same, at most once a second (a full scan can bring many watched prices at once).
local changeSoon = false
local function changedSoon()
    if changeSoon then return end
    changeSoon = true
    C_Timer.After(1, function() changeSoon = false; changed() end)
end

function Watch.Set(id, entry)
    id = tonumber(id)
    if not id then return end
    local old = W().items[id]
    entry.added = old and old.added or time()
    W().items[id] = entry
    changed()
end

function Watch.Remove(id)
    id = tonumber(id)
    if not id then return end
    W().items[id] = nil
    W().seen[id] = nil
    W().hits[id] = nil
    changed()
end

-- Times the item was seen under the player's price, newest first (see W()).
function Watch.Hits(id) id = tonumber(id); return id and W().hits[id] or {} end

local HITS_KEPT = 8
-- One entry per hour and seller kind: a later, lower price in the same hour replaces the earlier one.
local function addHit(id, at, price, qty, who)
    local hits = W().hits
    local list = hits[id] or {}
    hits[id] = list
    local hour = floor(at / 3600)
    for _, h in ipairs(list) do
        if floor(h.at / 3600) == hour and (h.who == nil) == (who == nil) then
            if price < h.price then h.price, h.qty, h.who = price, qty, who end
            return
        end
    end
    table.insert(list, 1, { at = at, price = price, qty = qty, who = who })
    table.sort(list, function(a, b) return a.at > b.at end)
    while #list > HITS_KEPT do table.remove(list) end
end

-- The item's 7-day average from the Stonks summary (nil while Stonks has none).
function Watch.Average(id)
    local ok, sum = pcall(Stonks.Summary, Stonks, tostring(id))
    local a = ok and sum and tonumber(sum.avg7)
    return a and a > 0 and a or nil
end

-- The player's price for the item in copper: alerts and buying go for listings under it.
function Watch.Target(id)
    local w = Watch.Get(id)
    if not w then return nil end
    if w.price and w.price > 0 then return w.price end
    if w.pct then
        local a = Watch.Average(id)
        if a then return floor(a * (1 - w.pct / 100)) end
    end
    return nil
end

---------------------------------------------------------------------------
-- Alerts
---------------------------------------------------------------------------
local function linkOf(id)
    local name, link = GetItemInfo(id)
    return link or name or ("item " .. id)
end

local notice
local function buildNotice()
    local UI = _G.EncoreEssentials.UI
    local f = CreateFrame("Button", "EncoreStonksWatchNotice", UIParent)
    f:SetSize(400, 72)
    f:SetPoint("TOP", 0, -150)
    f:SetFrameStrata("HIGH")
    f:Hide()
    UI.Panel(f, 0.95)
    UI.Gem(f, "TOPLEFT", 8, -8)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(40, 40)
    f.icon:SetPoint("LEFT", 16, 0)
    f.title = f:CreateFontString(nil, "OVERLAY")
    UI.TitleFont(f.title, 14)
    UI.Color(f.title, UI.GOLD)
    f.title:SetPoint("TOPLEFT", 66, -10)
    f.title:SetText("Watchlist")
    f.line = UI.Text(f, "GameFontHighlight", "")
    f.line:SetPoint("TOPLEFT", 66, -29)
    f.line:SetPoint("RIGHT", -76, 0)
    f.line:SetWordWrap(false)
    f.sub = UI.Text(f, "GameFontHighlightSmall", "", UI.DIM)
    f.sub:SetPoint("TOPLEFT", 66, -48)
    f.show = UI.Button(f, "Show", function()
        f:Hide()
        local ah = _G.AuctionHouseFrame
        if ah and ah:IsShown() and Stonks.Deals and Stonks.Deals.Open and Stonks.Deals.Open("watch") then return end
        if Stonks.ShowWatchlist then Stonks:ShowWatchlist() end
    end, 58, "on")
    f.show:SetPoint("RIGHT", -10, 0)
    f:SetScript("OnClick", function(self) self:Hide() end)
    UI.Tooltip(f, "Watchlist", "Click to close. Show opens your watchlist (/stonks watch).")
    f.anim = f:CreateAnimationGroup()
    local fade = f.anim:CreateAnimation("Alpha")
    fade:SetFromAlpha(1); fade:SetToAlpha(0)
    fade:SetStartDelay(NOTICE_SECONDS); fade:SetDuration(1.2)
    f.anim:SetScript("OnFinished", function() f:Hide(); f:SetAlpha(1) end)
    return f
end

local function showNotice(id, price, qty, target, guildWho)
    notice = notice or buildNotice()
    notice.icon:SetTexture((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or U.itemIcon(tostring(id)))
    notice.line:SetText(linkOf(id) .. " under your price")
    local listed = (qty and qty > 0) and (qty .. " at ") or "Seen at "
    notice.sub:SetText(listed .. coin(price) .. "  ·  yours " .. coin(target) .. (guildWho and ("  ·  guild scan by " .. guildWho) or ""))
    notice.show:SetShown(true)
    notice.anim:Stop()
    notice:SetAlpha(1)
    notice:Show()
    notice.anim:Play()
end

local alerted = {} -- [itemID] = time of the last alert
local function alert(id, price, qty, target, src, who)
    local now = time()
    if alerted[id] and now - alerted[id] < ALERT_AGAIN then return end
    alerted[id] = now
    local guildWho = src == "guild" and (who and Ambiguate and Ambiguate(who, "short") or who or "?") or nil
    local qtyText = (qty and qty > 0) and (qty .. " at ") or ""
    print(P .. linkOf(id) .. " is under your price: " .. qtyText .. coin(price) .. " (yours " .. coin(target) .. ")"
        .. (guildWho and (", guild scan by " .. guildWho) or "") .. ".")
    pcall(showNotice, id, price, qty, target, guildWho)
    if W().sound then
        local kit = SOUNDKIT and (SOUNDKIT.RAID_WARNING or SOUNDKIT.READY_CHECK) or 8959
        pcall(PlaySound, kit, "Master")
    end
end

-- Every price Stonks sees comes here: key is Auctionator's item key, price the lowest unit buyout, src "you" or
-- "guild" (who = the guild member). Cheap for unwatched items: a full scan sends thousands.
function Watch.Check(key, price, qty, src, who)
    local items = W().items
    if next(items) == nil then return end
    local id = tonumber(key) or tonumber(tostring(key):match("^gr:(%d+)"))
    local w = id and items[id]
    if not w or not price or price <= 0 then return end
    local seen = W().seen
    seen[id] = { at = time(), price = price, qty = qty, src = src, who = who }
    if src == "guild" and (w.guild == false or not W().guild) then return end
    local target = Watch.Target(id)
    if target and price < target then
        addHit(id, time(), price, qty, src == "guild" and (who or "?") or nil)
        alert(id, price, qty, target, src, who)
        changedSoon()
    end
end

---------------------------------------------------------------------------
-- Since you logged out: the guildmate who sends the login summary also sends the lowest price they saw for each
-- item since your last summary (Sync.lua, "1M"). Watched items that went under your price after you logged out are
-- collected here and told in one chat line (and a notice) once the summary is in.
---------------------------------------------------------------------------
local awaySince -- lastOnline as it was at login
local missed = {} -- [itemID] = { price, qty, hour, who }

function Watch.Missed(key, price, qty, hour, who)
    local id = tonumber(key)
    local w = id and W().items[id]
    if not w or not awaySince or not W().guild or w.guild == false then return end
    local at = hour * 3600 + 1800
    if hour < floor(awaySince / 3600) or at < (w.added or 0) then return end
    local target = Watch.Target(id)
    if not target or price >= target then return end
    -- Already told live (the player was online that hour): keep it out of the line.
    for _, h in ipairs(W().hits[id] or {}) do
        if floor(h.at / 3600) == hour and h.price <= price then return end
    end
    local m = missed[id]
    if not m or price < m.price then missed[id] = { price = price, qty = qty, at = at, who = who } end
    local seen = W().seen
    if not seen[id] or (seen[id].at or 0) < at then seen[id] = { at = at, price = price, qty = qty, src = "guild", who = who } end
    addHit(id, at, price, qty, who or "?")
end

function Watch.ReportMissed()
    local ids = {}
    for id in pairs(missed) do ids[#ids + 1] = id end
    if #ids == 0 then return end
    table.sort(ids, function(a, b) return missed[a].price / (Watch.Target(a) or 1) < missed[b].price / (Watch.Target(b) or 1) end)
    local parts = {}
    for i = 1, math.min(3, #ids) do
        local id, m = ids[i], missed[ids[i]]
        parts[#parts + 1] = linkOf(id) .. " " .. coin(m.price) .. " (yours " .. coin(Watch.Target(id) or 0) .. ")"
    end
    local more = #ids > 3 and (" and " .. (#ids - 3) .. " more") or ""
    print(P .. "Since you logged out, guild scans saw " .. (#ids == 1 and "1 item" or (#ids .. " items"))
        .. " on your watchlist under your price: " .. table.concat(parts, ", ") .. more .. ". /stonks watch shows them.")
    local first = missed[ids[1]]
    local guildWho = first.who and Ambiguate and Ambiguate(first.who, "short") or first.who
    pcall(function()
        notice = notice or buildNotice()
        notice.icon:SetTexture((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(ids[1])) or U.itemIcon(tostring(ids[1])))
        notice.line:SetText(#ids == 1 and (linkOf(ids[1]) .. " went under your price")
            or (#ids .. " watched items went under your price"))
        notice.sub:SetText("Since you logged out  ·  lowest " .. coin(first.price) .. (guildWho and ("  ·  guild scan by " .. guildWho) or ""))
        notice.show:SetShown(true)
        notice.anim:Stop()
        notice:SetAlpha(1)
        notice:Show()
        notice.anim:Play()
    end)
    if W().sound then
        local kit = SOUNDKIT and (SOUNDKIT.RAID_WARNING or SOUNDKIT.READY_CHECK) or 8959
        pcall(PlaySound, kit, "Master")
    end
    wipe(missed)
    changed()
end

-- lastOnline: kept up to date every minute (a crash skips PLAYER_LOGOUT) and at logout.
local online = CreateFrame("Frame")
online:RegisterEvent("PLAYER_LOGIN")
online:RegisterEvent("PLAYER_LOGOUT")
online:SetScript("OnEvent", function(_, event)
    if not Stonks.db then return end
    local w = W()
    if event == "PLAYER_LOGIN" then
        awaySince = tonumber(w.lastOnline)
        w.lastOnline = time()
        C_Timer.NewTicker(60, function() W().lastOnline = time() end)
    else
        w.lastOnline = time()
    end
end)

_G.EncoreEssentials:On("STONKS_PRICE", function(key, price, qty)
    local ok, err = pcall(Watch.Check, key, price, qty, "you")
    if not ok and not reported[err] then reported[err] = true; print(P .. "Watchlist error: " .. tostring(err)) end
end)

---------------------------------------------------------------------------
-- Setting the price: a small window from the shared Encore kit
---------------------------------------------------------------------------
local pop
local function moneyBox(parent, icon, letters)
    local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    e:SetSize(letters > 2 and 40 or 24, 18)
    e:SetAutoFocus(false)
    e:SetNumeric(true)
    e:SetMaxLetters(letters)
    e:SetJustifyH("RIGHT")
    e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    local t = parent:CreateTexture(nil, "OVERLAY")
    t:SetSize(12, 12)
    t:SetTexture(icon)
    t:SetPoint("LEFT", e, "RIGHT", 2, 0)
    e.icon = t
    return e
end

local function radio(parent, label, onClick)
    local b = CreateFrame("CheckButton", nil, parent, "UIRadioButtonTemplate")
    b:SetSize(18, 18)
    local text = b.text or b.Text
    if type(text) ~= "table" then
        text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        text:SetPoint("LEFT", b, "RIGHT", 4, 0)
    end
    text:SetFontObject("GameFontHighlightSmall")
    text:SetText(label or "")
    b:SetScript("OnClick", function() onClick() end)
    return b
end

local function check(parent, label)
    local b = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    b:SetSize(22, 22)
    local text = b.text or b.Text
    if type(text) ~= "table" then
        text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        text:SetPoint("LEFT", b, "RIGHT", 1, 0)
    end
    text:SetFontObject("GameFontHighlightSmall")
    text:SetText(label)
    return b
end

local function popItem(id)
    pop.id = id
    local name, quality
    if id then name, _, quality = GetItemInfo(id) end
    pop.icon:SetTexture(id and ((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or U.itemIcon(tostring(id))) or "Interface\\Icons\\INV_Misc_QuestionMark")
    pop.name:SetText(name or (id and ("Item " .. id)) or "")
    if quality and C_Item and C_Item.GetItemQualityColor then
        local ok, r, g, b = pcall(C_Item.GetItemQualityColor, quality)
        if ok and r then pop.name:SetTextColor(r, g, b) end
    else
        pop.name:SetTextColor(1, 1, 1)
    end
    pop.picker:SetShown(id == nil)
    pop.name:SetShown(id ~= nil)
    local avg = id and Watch.Average(id)
    local seen = id and Watch.Seen(id)
    local info = {}
    if avg then info[#info + 1] = "7-day avg " .. coin(avg) end
    if seen then info[#info + 1] = "last seen " .. coin(seen.price) end
    pop.info:SetText(id and (#info > 0 and table.concat(info, "   ") or "Stonks has no prices for it yet.") or "Type the item's name, or Shift-click an item into the box.")
end

local function popRead()
    local w = {}
    if pop.usePct then
        w.pct = tonumber(pop.pctBox:GetText())
        if not w.pct or w.pct <= 0 or w.pct >= 100 then return nil, "Enter a percentage from 1 to 99." end
    else
        local v = (tonumber(pop.gold:GetText()) or 0) * 10000 + math.min(99, tonumber(pop.silver:GetText()) or 0) * 100
            + math.min(99, tonumber(pop.copper:GetText()) or 0)
        if v <= 0 then return nil, "Enter your price." end
        w.price = v
    end
    w.qty = tonumber(pop.qty:GetText())
    if w.qty and w.qty <= 0 then w.qty = nil end
    w.guild = pop.guild:GetChecked() and true or false
    return w
end

local function popUpdate()
    pop.fixed:SetChecked(not pop.usePct)
    pop.pct:SetChecked(pop.usePct)
    local avg = pop.id and Watch.Average(pop.id)
    local p = tonumber(pop.pctBox:GetText())
    pop.pctNow:SetText(avg and p and p > 0 and p < 100 and ("|cff9a8a72(now %s)|r"):format(coin(floor(avg * (1 - p / 100)))) or "")
    pop.remove:SetShown(pop.id ~= nil and Watch.Get(pop.id) ~= nil)
end

local function resolveTyped(text)
    text = (text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return nil end
    local id = tonumber(text:match("|Hitem:(%d+)") or text:match("^(%d+)$"))
    if id then return id end
    if C_Item and C_Item.GetItemInfoInstant then
        local got = C_Item.GetItemInfoInstant(text)
        if got then return got end
    end
    local _, link = GetItemInfo(text)
    return link and tonumber(link:match("|Hitem:(%d+)")) or nil
end

local function buildPop()
    local UI = _G.EncoreEssentials.UI
    pop = UI.Window({ name = "EncoreStonksWatchPopup", title = "Watch an item", icon = U.TEX.market, width = 330, height = 290 })
    local c = pop.content
    pop.icon = c:CreateTexture(nil, "ARTWORK")
    pop.icon:SetSize(34, 34)
    pop.icon:SetPoint("TOPLEFT", 2, -4)
    pop.name = UI.Text(c, "GameFontHighlightLarge", "")
    pop.name:SetPoint("TOPLEFT", 44, -4)
    pop.name:SetPoint("RIGHT", -4, 0)
    pop.name:SetWordWrap(false)
    pop.picker = CreateFrame("EditBox", nil, c, "InputBoxTemplate")
    pop.picker:SetSize(220, 20)
    pop.picker:SetPoint("TOPLEFT", 50, -4)
    pop.picker:SetAutoFocus(false)
    pop.picker:SetScript("OnEnterPressed", function(self)
        local id = resolveTyped(self:GetText())
        if id then popItem(id); popUpdate() else pop.info:SetText("|cffeb9339No item by that name in your game's cache. Shift-click the item instead.|r") end
        self:ClearFocus()
    end)
    pop.picker:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    pop.info = UI.Text(c, "GameFontHighlightSmall", "", UI.DIM)
    pop.info:SetPoint("TOPLEFT", 44, -24)
    pop.info:SetPoint("RIGHT", -4, 0)
    pop.info:SetWordWrap(false)

    local head = UI.Text(c, "GameFontNormal", "Tell me when it is listed under")
    head:SetPoint("TOPLEFT", 2, -50)
    pop.fixed = radio(c, "", function() pop.usePct = false; popUpdate() end)
    pop.fixed:SetPoint("TOPLEFT", 0, -70)
    pop.gold = moneyBox(c, "Interface\\MoneyFrame\\UI-GoldIcon", 6)
    pop.gold:SetPoint("LEFT", pop.fixed, "RIGHT", 10, 0)
    pop.silver = moneyBox(c, "Interface\\MoneyFrame\\UI-SilverIcon", 2)
    pop.silver:SetPoint("LEFT", pop.gold.icon, "RIGHT", 10, 0)
    pop.copper = moneyBox(c, "Interface\\MoneyFrame\\UI-CopperIcon", 2)
    pop.copper:SetPoint("LEFT", pop.silver.icon, "RIGHT", 10, 0)
    for _, e in ipairs({ pop.gold, pop.silver, pop.copper }) do
        e:HookScript("OnEditFocusGained", function() pop.usePct = false; popUpdate() end)
    end
    pop.pct = radio(c, "", function() pop.usePct = true; popUpdate() end)
    pop.pct:SetPoint("TOPLEFT", 0, -96)
    pop.pctBox = moneyBox(c, nil, 2)
    pop.pctBox.icon:Hide()
    pop.pctBox:SetPoint("LEFT", pop.pct, "RIGHT", 10, 0)
    pop.pctBox:HookScript("OnEditFocusGained", function() pop.usePct = true; popUpdate() end)
    pop.pctBox:HookScript("OnTextChanged", function() popUpdate() end)
    local pl = UI.Text(c, "GameFontHighlightSmall", "% under the 7-day average")
    pl:SetPoint("LEFT", pop.pctBox, "RIGHT", 4, 0)
    pop.pctNow = UI.Text(c, "GameFontHighlightSmall", "")
    pop.pctNow:SetPoint("LEFT", pl, "RIGHT", 4, 0)
    local follows = UI.Text(c, "GameFontHighlightSmall", "Follows the average as prices move.", UI.DIM)
    follows:SetPoint("TOPLEFT", 28, -116)

    pop.guild = check(c, "Also when a guild scan finds it")
    pop.guild:SetPoint("TOPLEFT", 0, -134)
    local ql = UI.Text(c, "GameFontHighlightSmall", "Buy up to")
    ql:SetPoint("TOPLEFT", 4, -166)
    pop.qty = moneyBox(c, nil, 5)
    pop.qty.icon:Hide()
    pop.qty:SetPoint("LEFT", ql, "RIGHT", 10, 0)
    local qn = UI.Text(c, "GameFontHighlightSmall", "(empty = all of them)", UI.DIM)
    qn:SetPoint("LEFT", pop.qty, "RIGHT", 6, 0)
    pop.msg = UI.Text(c, "GameFontHighlightSmall", "", { 0.92, 0.58, 0.22 })
    pop.msg:SetPoint("BOTTOMLEFT", 4, 34)

    pop.save = UI.Button(c, "Save", function()
        if not pop.id then pop.msg:SetText("Pick an item first."); return end
        local w, err = popRead()
        if not w then pop.msg:SetText(err); return end
        Watch.Set(pop.id, w)
        print(P .. linkOf(pop.id) .. " is on your watchlist, under " .. (w.price and coin(w.price) or (w.pct .. "% under the 7-day average")) .. ".")
        pop:Hide()
    end, 80, "on")
    pop.save:SetPoint("BOTTOMRIGHT", 0, 2)
    local cancel = UI.Button(c, "Cancel", function() pop:Hide() end, 80)
    cancel:SetPoint("RIGHT", pop.save, "LEFT", -6, 0)
    pop.remove = UI.Button(c, "Stop watching", function()
        if pop.id then
            print(P .. linkOf(pop.id) .. " is off your watchlist.")
            Watch.Remove(pop.id)
        end
        pop:Hide()
    end, 110)
    pop.remove:SetPoint("BOTTOMLEFT", 0, 2)
end

-- Opens the price window for an item (nil: pick one by name or Shift-click).
function Watch.Edit(id)
    if not pop then buildPop() end
    id = tonumber(id)
    local w = id and Watch.Get(id)
    pop.title:SetText(w and "Your watch price" or "Watch an item")
    pop.msg:SetText("")
    pop.picker:SetText("")
    popItem(id)
    pop.usePct = w and w.pct ~= nil and not w.price or false
    local price = w and w.price
    if not w and id then
        -- a first guess: 10% under the 7-day average
        local a = Watch.Average(id)
        price = a and floor(a * 0.9) or nil
    end
    pop.gold:SetText(price and price >= 10000 and tostring(floor(price / 10000)) or "")
    pop.silver:SetText(price and floor(price / 100) % 100 > 0 and tostring(floor(price / 100) % 100) or "")
    pop.copper:SetText(price and price % 100 > 0 and tostring(price % 100) or "")
    pop.pctBox:SetText(tostring(w and w.pct or 25))
    pop.qty:SetText(w and w.qty and tostring(w.qty) or "")
    pop.guild:SetChecked(not (w and w.guild == false))
    popUpdate()
    pop:Show()
    pop:Raise()
    if not id then pop.picker:SetFocus() end
end

-- Shift-click on an item while the name box has the focus puts the item in (like the auction house search box).
if ChatEdit_InsertLink then
    hooksecurefunc("ChatEdit_InsertLink", function(link)
        if _G.issecretvalue and _G.issecretvalue(link) then return end -- secret values can't be read on Forever
        if pop and pop:IsShown() and pop.picker:IsShown() and pop.picker:HasFocus() and type(link) == "string" then
            local id = tonumber(link:match("|Hitem:(%d+)"))
            if id then pop.picker:ClearFocus(); popItem(id); popUpdate() end
        end
    end)
end

---------------------------------------------------------------------------
-- Alt-click on an item (bags, chat links) opens the price window. Not at the auction house, where Auctionator uses
-- Alt-click in the bags to sell.
---------------------------------------------------------------------------
if HandleModifiedItemClick then
    hooksecurefunc("HandleModifiedItemClick", function(link)
        if not (W().altClick and IsAltKeyDown() and not IsShiftKeyDown() and not IsControlKeyDown()) then return end
        local ah = _G.AuctionHouseFrame
        if ah and ah:IsShown() then return end
        local id = type(link) == "string" and tonumber(link:match("|Hitem:(%d+)"))
        if id then safe(Watch.Edit)(id) end
    end)
end

---------------------------------------------------------------------------
-- Tooltip line on watched items
---------------------------------------------------------------------------
local function tipLine(tooltip, id)
    id = tonumber(id)
    if not id or tooltip.encoreWatchID == id then return end
    local w = Watch.Get(id)
    if not w then return end
    tooltip.encoreWatchID = id
    local target = Watch.Target(id)
    local text = target and ("Watching: alert under " .. coin(target)) or ("Watching: alert " .. (w.pct or "?") .. "% under the 7-day average")
    tooltip:AddLine(text, 0.48, 0.82, 0.80)
    if W().altClick then tooltip:AddLine("Alt-click to change or stop watching.", 0.6, 0.6, 0.6) end
    if tooltip:IsShown() then tooltip:Show() end
end
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
        if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
        local id = data and data.id
        if not id and tooltip.GetItem then
            local _, link = tooltip:GetItem()
            id = link and link:match("|Hitem:(%d+)")
        end
        pcall(tipLine, tooltip, id)
    end)
end
for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
    if tt and tt.HookScript then
        local clear = function(self) self.encoreWatchID = nil end
        tt:HookScript("OnTooltipCleared", clear)
        tt:HookScript("OnHide", clear)
    end
end
