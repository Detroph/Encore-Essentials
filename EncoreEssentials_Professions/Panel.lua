-- Encore-Professions: the guide panel beside the profession window, and the round Encore button at its top right
-- that turns it on or off (remembered for the account). While it is on, the panel opens with the profession window:
-- "Select a profession" until one is shown, then that profession's route or where to farm.
local _, ns = ...
local P = ns.P
local Encore = _G.EncoreEssentials

local WIDTH, PAD = 760, 8
local SCALE = 1.12 -- the guide is drawn a little larger than the profession window: bigger text, wider
local GAP = 66 -- space between the profession window and the guide, for its side tabs
local EDGE = 8 -- the dark pane's distance from the frame, as Encore-DB has it
local INNER = WIDTH - 2 * EDGE - 2 * PAD
local RIGHT = 262 -- the pane on the right: what to make now and the next trip, or the Selling guide's breakdown
local LEFTW = INNER - RIGHT - 8 -- the list on the left
local TALLER = 44 -- how far the guide reaches below the profession window
local ICON = "Interface\\AddOns\\EncoreEssentials\\Media\\encore-professions-icon"
local COLOUR = { o = { 1, 0.5, 0.25 }, y = { 1, 1, 0 }, g = { 0.25, 0.75, 0.25 }, x = { 0.5, 0.5, 0.5 } }
local COLOUR_NAME = { o = "Orange", y = "Yellow", g = "Green", x = "Grey" }
local MODE_NAME = { cheap = "AH resale", vendor = "Cheapest possible", fast = "Fewest crafts" }
local MODE_WIDTH = { cheap = 76, vendor = 120, fast = 92 }
local MODE_TIP = {
    cheap = "The cheapest route when you sell on the auction house: crafted items players buy for Waylaid Crates count at their auction price, the rest at what a vendor pays. Items a later step needs are kept.",
    vendor = "The cheapest route with no auction house sales: items a later step needs are kept, and the rest go to a vendor. Reagents may still come from the auction house.",
    fast = "The route with the fewest crafts: orange recipes first, then the cheapest of those.",
}
local MAXED_SKILL = 300 -- from this skill on, the Selling guide is the first tab and the one a profession opens on
local TAB_ORDER = { normal = { "level", "sell" }, maxed = { "sell", "level" } }
local TAB_NAME = { level = "Levelling guide", sell = "Selling guide" }

local panel, button
local view = {}

local function hex(c) return ("|cff%02x%02x%02x"):format(c[1] * 255, c[2] * 255, c[3] * 255) end
local function UI() return Encore.UI end

local function itemName(id)
    local n = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
    if not n and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
    return n or ("item " .. id)
end

local function itemIcon(id)
    local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)
    return icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function tip(frame, fn)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        if fn(self, GameTooltip) ~= false then GameTooltip:Show() end
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function smallButton(parent, text, width, onClick, style)
    local b = UI().Button(parent, text, onClick, width, style)
    b:SetHeight(20)
    return b
end

---------------------------------------------------------------------------
-- What to learn next, and where
---------------------------------------------------------------------------
local function rankCapFor(prof, skill)
    for _, r in ipairs(ns.Ranks[prof] or {}) do
        if skill < r.skill then return r.cap - 75 end
    end
    return 300
end

-- { text, place = { map, x, y, name } } for a rank step or a recipe still to learn.
local function trip(prof, st)
    if st.kind == "rank" then
        local r = st.rank
        if r.how == "trainer" then
            local t = P:Trainer(prof, r.cap)
            return {
                text = ("At |cffffffff%d|r: train |cffffffff%s|r%s"):format(st.at, r.name, r.level > 0 and (" (level " .. r.level .. ")") or ""),
                sub = t and (t.name .. ", " .. P.PlaceText(t) .. " · " .. P.Coins(r.cost or 0)) or ("Any " .. prof .. " trainer · " .. P.Coins(r.cost or 0)),
                place = t,
            }
        elseif r.how == "book" then
            -- Vendor names and places come from the QuestieDB addon (QuestieLive.lua); without it, only the item.
            local v = P.Nearest(r.vendors)
            if v and not (v.name and v.map) then v = nil end
            return {
                text = ("At |cffffffff%d|r: buy and read |cffffffff%s|r"):format(st.at, itemName(r.item)),
                sub = v and (v.name .. ", " .. P.PlaceText(v)) or "From a vendor",
                place = v,
            }
        elseif r.how == "quest" then
            local q = P.Nearest(r.quests)
            return {
                text = ("At |cffffffff%d|r: quest |cffffffff%s|r (level %d) for %s"):format(st.at, q and q.name or "?", q and q.level or r.level, r.name),
                sub = q and q.by and (q.by .. ", " .. P.PlaceText(q)) or "",
                place = q and q.map and q or nil,
            }
        end
    elseif st.kind == "craft" then
        -- The step's own recipe first, then those of the reagents it crafts (the powder for dynamite).
        local at = st.learnAt or st.from
        for _, l in ipairs(P.StepLearns(st)) do
            if not P.Knows(l.spell) then
                if type(l.how) == "number" then
                    local v = P.Nearest(ns.RecipeVendors[l.how])
                    return {
                        text = ("At |cffffffff%d|r: buy |cffffffff%s|r"):format(at, itemName(l.how)),
                        sub = v and (v.name .. ", " .. P.PlaceText(v) .. " · " .. P.Coins(v.price or l.learn)) or P.Coins(l.learn),
                        place = v,
                    }
                end
                local t = P:Trainer(prof, rankCapFor(prof, at))
                return {
                    text = ("At |cffffffff%d|r: learn |cffffffff%s|r"):format(at, l.name),
                    sub = t and (t.name .. ", " .. P.PlaceText(t) .. " · " .. P.Coins(l.learn)) or ("Any " .. prof .. " trainer · " .. P.Coins(l.learn)),
                    place = t,
                }
            end
        end
    end
end

-- Recipes still to learn for a step (its own and its crafted reagents'), in copper.
local function stepLearn(st)
    local n = 0
    for _, l in ipairs(P.StepLearns(st)) do if not P.Knows(l.spell) then n = n + l.learn end end
    return n
end

---------------------------------------------------------------------------
-- Building the panel
---------------------------------------------------------------------------
local function card(parent)
    return UI().Well(parent)
end

local function skillBar(parent)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetSize(INNER, 14)
    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    bar:SetStatusBarColor(0.07, 0.6, 0.6)
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.5)
    UI().Border(bar, UI().COPPER, 0.5)
    bar.text = UI().Text(bar, "GameFontHighlightSmall", "")
    bar.text:SetPoint("CENTER")
    return bar
end

local function buildCraft(p)
    local v = CreateFrame("Frame", nil, p)
    v:SetPoint("TOPLEFT", PAD, -PAD)
    v:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    view.craft = v
    P.routeView = v

    -- Design B: the skill bar across the top, the route on the left, what to do now on the right.
    local x0 = LEFTW + 8
    v.status = UI().Text(v, "GameFontHighlightSmall", "")
    v.status:SetPoint("TOPLEFT", x0, -24)
    v.status:SetWidth(RIGHT - 94)
    if v.status.SetMaxLines then v.status:SetMaxLines(2) end
    v.recalc = smallButton(v, "Recalculate", 88, function() P:Recalculate() end, "dark")
    v.recalc:SetPoint("TOPRIGHT", 0, -22)
    tip(v.recalc, function(_, tt)
        tt:SetText("Recalculate route", 1, 0.82, 0)
        tt:AddLine("Plans the route again from your skill, the recipes you know and today's prices. The route never changes by itself.", 1, 1, 1, true)
    end)

    v.wo = CreateFrame("CheckButton", nil, v, "UICheckButtonTemplate")
    v.wo:SetSize(22, 22)
    v.wo:SetPoint("TOPLEFT", x0 - 3, -50)
    v.woText = UI().Text(v, "GameFontHighlightSmall", "Working Overtime")
    v.woText:SetPoint("LEFT", v.wo, "RIGHT", 0, 0)
    v.woMinus = smallButton(v, "-", 22, function() local _, n = P:WorkingOvertime(); P:SetWorkingOvertime(nil, n - 1); P:Recalculate() end, "dark")
    v.woPlus = smallButton(v, "+", 22, function() local _, n = P:WorkingOvertime(); P:SetWorkingOvertime(nil, n + 1); P:Recalculate() end, "dark")
    v.woPoints = UI().Text(v, "GameFontHighlightSmall", "0/5")
    v.woMinus:SetPoint("LEFT", v.woText, "RIGHT", 8, 0)
    v.woPoints:SetPoint("LEFT", v.woMinus, "RIGHT", 4, 0)
    v.woPlus:SetPoint("LEFT", v.woPoints, "RIGHT", 4, 0)
    v.wo:SetScript("OnClick", function(self) P:SetWorkingOvertime(self:GetChecked()); P:Recalculate() end)
    local woTip = function(_, tt)
        local _, _, talent = P:WorkingOvertime()
        tt:SetText("Working Overtime", 1, 0.82, 0)
        tt:AddLine("Legacy talent: +4% skill-up chance per point on yellow and green recipes, +20% at 5/5.", 1, 1, 1, true)
        tt:AddLine(("Your Legacy tree has %d/5. Change the number to plan for points you haven't spent yet. Changing it recalculates the route."):format(talent), 1, 1, 1, true)
        tt:AddLine("How the server adds the bonus is not confirmed; Encore adds it to the chance, as SkillUp Forever's estimate does.", 0.64, 0.57, 0.47, true)
    end
    tip(v.wo, woTip)
    tip(v.woMinus, woTip)
    tip(v.woPlus, woTip)

    v.bar = skillBar(v)
    v.bar:SetPoint("TOPLEFT", 0, 0)

    -- The step to do now
    local now = card(v)
    now:SetPoint("TOPLEFT", x0, -76)
    now:SetSize(RIGHT, 156)
    v.now = now
    now.head = UI().Text(now, "GameFontNormalSmall", "", UI().DIM)
    now.head:SetPoint("TOPLEFT", 8, -6)
    now.icon = now:CreateTexture(nil, "ARTWORK")
    now.icon:SetSize(30, 30)
    now.icon:SetPoint("TOPLEFT", 8, -20)
    now.title = UI().Text(now, "GameFontNormal", "")
    now.title:SetPoint("TOPLEFT", now.icon, "TOPRIGHT", 8, 0)
    now.title:SetWidth(RIGHT - 56)
    now.title:SetWordWrap(false)
    now.sub = UI().Text(now, "GameFontHighlightSmall", "", UI().DIM)
    now.sub:SetPoint("TOPLEFT", now.title, "BOTTOMLEFT", 0, -2)
    now.sub:SetWidth(RIGHT - 56)
    now.sub:SetWordWrap(false)
    now.hit = CreateFrame("Frame", nil, now)
    now.hit:SetPoint("TOPLEFT", now.icon)
    now.hit:SetPoint("BOTTOMRIGHT", now.sub, "BOTTOMRIGHT")
    tip(now.hit, function(_, tt) return v.nowStep and P.StepTooltip(tt, v.nowStep) end)
    now.reag = {}
    for i = 1, 9 do
        local r = CreateFrame("Frame", nil, now)
        r:SetSize(RIGHT - 16, 14)
        r:SetPoint("TOPLEFT", 8, -56 - (i - 1) * 14)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(12, 12)
        r.icon:SetPoint("LEFT")
        r.left = UI().Text(r, "GameFontHighlightSmall", "")
        r.left:SetPoint("LEFT", 16, 0)
        r.left:SetWidth(RIGHT - 16 - 16 - 96)
        r.left:SetWordWrap(false)
        r.right = UI().Text(r, "GameFontHighlightSmall", "")
        r.right:SetPoint("RIGHT")
        r.right:SetJustifyH("RIGHT")
        tip(r, function(self, tt)
            if self.sub then return P.SubCraftTooltip(tt, self.sub, self.subCrafts) end
            return self.item and P.ReagentTooltip(tt, self.item)
        end)
        now.reag[i] = r
    end
    -- What to do with the crafted items: vendor them, or sell them on the auction house
    now.back = UI().Text(now, "GameFontHighlightSmall", "")
    now.back:SetWidth(RIGHT - 16)
    now.back:SetWordWrap(false)
    now.backHit = CreateFrame("Frame", nil, now)
    now.backHit:SetPoint("TOPLEFT", now.back)
    now.backHit:SetPoint("BOTTOMRIGHT", now.back)
    tip(now.backHit, function(_, tt) return v.nowStep and P.ThenTooltip(tt, v.nowStep) end)
    now.select = smallButton(now, "Select recipe", 110, function()
        local st = v.nowStep
        local box = ProfessionsFrame and ProfessionsFrame.CraftingPage and ProfessionsFrame.CraftingPage.RecipeList
            and ProfessionsFrame.CraftingPage.RecipeList.SearchBox
        if st and box then box:SetText(st.name) end
    end)
    now.select:SetPoint("BOTTOMLEFT", 8, 6)
    -- A step clicked in the list shows here instead of the one to do now; this goes back.
    now.back2 = smallButton(now, "Back to now", 92, function() v.sel = nil; P:Refresh() end, "dark")
    now.back2:SetPoint("BOTTOMRIGHT", -8, 6)
    tip(now.back2, function(_, tt)
        tt:SetText("Back to now", 1, 0.82, 0)
        tt:AddLine("Shows the step to do now again. Click a step in the list to look at it here.", 1, 1, 1, true)
    end)
    tip(now.select, function(_, tt)
        tt:SetText("Select recipe", 1, 0.82, 0)
        tt:AddLine("Finds the recipe in the list on the left. Click it there to craft.", 1, 1, 1, true)
    end)

    -- The next trainer, vendor or quest
    local t = card(v)
    t:SetSize(RIGHT, 66)
    v.trip = t
    t.text = UI().Text(t, "GameFontHighlightSmall", "")
    t.text:SetPoint("TOPLEFT", 8, -6)
    t.text:SetWidth(RIGHT - 16)
    t.sub = UI().Text(t, "GameFontHighlightSmall", "", UI().DIM)
    t.sub:SetPoint("TOPLEFT", t.text, "BOTTOMLEFT", 0, -2)
    t.sub:SetWidth(RIGHT - 16)
    t.sub:SetWordWrap(false)
    t.go = smallButton(t, "Waypoint", 80, function()
        local pl = t.place
        if pl then P.Waypoint(pl.map, pl.x, pl.y, pl.name or pl.by) end
    end)
    t.go:SetPoint("BOTTOMLEFT", 8, 6)
    t.back2 = smallButton(t, "Back to now", 92, function() v.sel = nil; P:Refresh() end, "dark")
    t.back2:SetPoint("BOTTOMRIGHT", -8, 6)

    -- Every step, sortable
    v.table = UI().Table(v, {
        { key = "skill", head = "Skill", w = 46 },
        { key = "name", head = "Recipe", w = LEFTW - 24 - 46 - 34 - 64 - 66 - 40 - 66 - 6 * 6, icon = true },
        { key = "crafts", head = "Crafts", w = 34, right = true },
        { key = "reag", head = "Reagents each", w = 64 },
        { key = "cost", head = "Cost", w = 66, right = true },
        { key = "then", head = "Then", w = 40 },
        { key = "net", head = "Net", w = 66, right = true },
    }, {
        sort = { key = "skill", desc = false },
        tooltip = function(st, tt)
            P.StepTooltip(tt, st)
            if v.sel == st then
                tt:AddLine("Click again to go back to the step to do now.", 0.64, 0.57, 0.47, true)
            else
                tt:AddLine("Click to show this step on the right, with where to learn it.", 0.64, 0.57, 0.47, true)
            end
        end,
        -- Clicking a step shows it on the right (reagents, and the trainer or vendor to learn it from).
        onRowClick = function(st)
            if v.sel == st then v.sel = nil else v.sel = st end
            P:Refresh()
        end,
        selected = function(st) return v.sel == st end,
    })

    v.shop = CreateFrame("CheckButton", nil, v, "UICheckButtonTemplate")
    v.shop:SetSize(22, 22)
    v.shopText = UI().Text(v, "GameFontHighlightSmall", "")
    v.shopText:SetPoint("LEFT", v.shop, "RIGHT", 0, 0)
    v.shopText:SetWidth(LEFTW - 26)
    v.shop:SetScript("OnClick", function(self) P:DB().shopping = self:GetChecked() and true or false; P:Refresh() end)
    local shopTip = function(_, tt)
        local o = P:Open()
        tt:SetText("Auctionator shopping list", 1, 0.82, 0)
        tt:AddLine(("Encore keeps the list \"%s\" in Auctionator's Shopping tab: the auction house reagents still missing for the next 3 steps."):format(P.ListName(o and o.name or "<profession>")), 1, 1, 1, true)
        tt:AddLine("It updates when a step is done, when your bags change and when you recalculate. Vendor reagents stay off it.", 1, 1, 1, true)
        if not P.HasShoppingAPI() then tt:AddLine("Requires Auctionator.", 1, 0.3, 0.3) end
    end
    tip(v.shop, shopTip)

    v.foot = UI().Text(v, "GameFontNormalSmall", "")
    v.foot:SetPoint("BOTTOMLEFT", 0, 0)
    v.footRight = UI().Text(v, "GameFontNormalSmall", "")
    v.footRight:SetPoint("BOTTOMRIGHT", v, "BOTTOMLEFT", LEFTW, 0)
    v.shop:SetPoint("BOTTOMLEFT", -3, 14)
end

local function buildGather(p)
    local v = CreateFrame("Frame", nil, p)
    v:SetPoint("TOPLEFT", PAD, -PAD)
    v:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    view.gather = v
    v.bar = skillBar(v)
    v.bar:SetPoint("TOPLEFT", 0, 0)
    v.what = UI().Text(v, "GameFontHighlightSmall", "")
    v.what:SetPoint("TOPLEFT", 0, -22)
    v.what:SetWidth(INNER)
    v.picks = {}
    for i = 1, 3 do
        local c = card(v)
        c:SetSize(INNER, 50) -- the zone and buttons on top, the details on a line of their own under them
        c.rank = UI().Text(c, "GameFontNormalSmall", i == 1 and "Best" or i == 2 and "2nd" or "3rd", UI().COPPER)
        c.rank:SetPoint("TOPLEFT", 8, -6)
        c.zone = UI().Text(c, "GameFontHighlight", "")
        c.zone:SetPoint("TOPLEFT", 44, -6)
        c.zone:SetWidth(INNER - 44 - 150)
        c.zone:SetWordWrap(false)
        c.sub = UI().Text(c, "GameFontHighlightSmall", "", UI().DIM)
        c.sub:SetPoint("TOPLEFT", 44, -30)
        c.sub:SetWidth(INNER - 44 - 8)
        c.sub:SetWordWrap(false)
        c.map = smallButton(c, "Map", 46, function() P.ShowMap(c.mapID) end, "dark")
        c.map:SetPoint("TOPRIGHT", -6, -4)
        c.nodes = smallButton(c, "Show nodes", 92, function() if c.kind then P.ShowNodes(c.kind) end end)
        c.nodes:SetPoint("RIGHT", c.map, "LEFT", -4, 0)
        c.nodes:SetMotionScriptsWhileDisabled(true)
        tip(c.nodes, function(self, tt)
            tt:SetText("Show nodes", 1, 0.82, 0)
            if P.HasGatherLite() then
                tt:AddLine("Turns on GatherLite's minimap and world map markers for these nodes.", 1, 1, 1, true)
            else
                tt:AddLine("Requires GatherLite", 1, 0.3, 0.3)
            end
        end)
        tip(c, function(self, tt) return self.tipFn and self.tipFn(tt) end)
        v.picks[i] = c
    end
    v.next = UI().Text(v, "GameFontHighlightSmall", "", UI().DIM)
    v.next:SetWidth(INNER)
    local t = card(v)
    t:SetSize(INNER, 40)
    v.trip = t
    t.text = UI().Text(t, "GameFontHighlightSmall", "")
    t.text:SetPoint("TOPLEFT", 8, -6)
    t.text:SetWidth(INNER - 100)
    t.sub = UI().Text(t, "GameFontHighlightSmall", "", UI().DIM)
    t.sub:SetPoint("TOPLEFT", t.text, "BOTTOMLEFT", 0, -2)
    t.sub:SetWidth(INNER - 100)
    t.go = smallButton(t, "Waypoint", 80, function()
        local pl = t.place
        if pl then P.Waypoint(pl.map, pl.x, pl.y, pl.name or pl.by) end
    end)
    t.go:SetPoint("RIGHT", -6, 0)
    v.note = UI().Text(v, "GameFontHighlightSmall", "", UI().DIM)
    v.note:SetWidth(INNER)
    v.qol = smallButton(v, "Fishing settings", 200, function() P.OpenFishing() end)
    v.qol:SetMotionScriptsWhileDisabled(true)
    v.qol:SetPoint("BOTTOM", 0, 18)
    v.qolNote = UI().Text(v, "GameFontHighlightSmall", "One-button fishing, keybind and lure settings", UI().DIM)
    v.qolNote:SetPoint("TOP", v.qol, "BOTTOM", 0, -3)
    tip(v.qol, function(_, tt)
        tt:SetText("Fishing settings", 1, 0.82, 0)
        tt:AddLine("One-button fishing, its key, lures, the fishing bar and the catch log. /eprof fishing opens them too.", 1, 1, 1, true)
    end)
end

local function buildEmpty(p)
    local v = CreateFrame("Frame", nil, p)
    v:SetAllPoints()
    view.empty = v
    local icon = v:CreateTexture(nil, "ARTWORK")
    icon:SetSize(48, 48)
    icon:SetPoint("CENTER", 0, 40)
    icon:SetTexture(ICON)
    icon:SetAlpha(0.6)
    v.title = UI().Text(v, "GameFontNormalLarge", "Select a profession")
    v.title:SetPoint("TOP", icon, "BOTTOM", 0, -10)
    v.text = UI().Text(v, "GameFontHighlightSmall", "Click a profession tab to see its route.", UI().DIM)
    v.text:SetPoint("TOP", v.title, "BOTTOM", 0, -6)
end

local function build()
    panel = CreateFrame("Frame", "EncoreProfessionsPanel", ProfessionsFrame, "PortraitFrameTemplate")
    panel:SetWidth(WIDTH)
    panel:SetScale(SCALE)
    -- Far enough right to clear the profession tabs down the window's right edge.
    panel:SetPoint("TOPLEFT", ProfessionsFrame, "TOPRIGHT", GAP / SCALE, 0)
    panel:SetPoint("BOTTOMLEFT", ProfessionsFrame, "BOTTOMRIGHT", GAP / SCALE, -TALLER / SCALE)
    panel:EnableMouse(true)
    -- The shared Encore frame, with the guide in one dark pane, as Encore-DB has it.
    UI().Skin(panel, ICON)
    panel.well = UI().Well(panel)
    panel.well:SetPoint("TOPLEFT", EDGE, -56)
    panel.well:SetPoint("BOTTOMRIGHT", -EDGE, EDGE)
    -- Closing the guide turns it off, as the round Encore button does.
    if panel.CloseButton then panel.CloseButton:SetScript("OnClick", function() P:SetOn(false) end) end
    -- Det 2026-12-08: a cogwheel in the title bar while Fishing is open, for the fishing settings and tools
    -- (one-button fishing, key, lures, fishing bar, catch log). The shared kit cog with the core Media cogwheel.
    panel.cog = UI().Cog(panel, "Fishing settings and tools", function() P.OpenFishing() end, UI().MEDIA .. "cogwheel")
    panel.cog:Hide()
    panel.modes = {}
    local prev
    for _, m in ipairs({ "fast", "cheap", "vendor" }) do
        local b = smallButton(panel, MODE_NAME[m], MODE_WIDTH[m], function()
            P:DB().mode = m
            P:Recalculate()
        end)
        if prev then b:SetPoint("RIGHT", prev, "LEFT", -4, 0) else b:SetPoint("TOPRIGHT", -12, -32) end
        tip(b, function(_, tt)
            tt:SetText(MODE_NAME[m], 1, 0.82, 0)
            tt:AddLine(MODE_TIP[m], 1, 1, 1, true)
            tt:AddLine("Changing it recalculates the route.", 0.64, 0.57, 0.47, true)
        end)
        panel.modes[m] = b
        prev = b
    end
    buildCraft(panel.well)
    buildGather(panel.well)
    buildEmpty(panel.well)
    view.sell = P.BuildSellingView(panel.well, INNER, PAD, RIGHT)

    -- Two pages in tabs along the top, as the profession window has them: the levelling guide and the Selling guide.
    -- Once a profession reaches MAXED_SKILL the Selling guide comes first (Det 2026-12-15): two tab rows, one per order,
    -- and Refresh shows the one that fits.
    panel.tabRows = {}
    for key, order in pairs(TAB_ORDER) do
        local row = UI().Tabs(panel, { TAB_NAME[order[1]], TAB_NAME[order[2]] }, function(i)
            P:DB().tab = order[i]
            P:Refresh()
        end)
        row:SetPoint("BOTTOMLEFT", panel, "TOPLEFT", UI().TitleInset(64), -1)
        row.order = order
        row:Hide()
        panel.tabRows[key] = row
    end
    panel.basis = UI().Choice(panel, "Prices", { { "last", "Last scan" }, { "avg", "7-day average" } }, function(value)
        P.SellingDB().basis = value
        P:Refresh()
    end, 110)
    panel.basis:SetSize(156, 22)
    panel.basis:SetPoint("TOPRIGHT", -12, -31)
    tip(panel.basis.button, function(_, tt)
        tt:SetText("Prices", 1, 0.82, 0)
        tt:AddLine("Last scan: the newest Auctionator scan of each item.", 1, 1, 1, true)
        tt:AddLine("7-day average: Encore-Stonks' average of the last 7 days, steadier when one scan is odd.", 1, 1, 1, true)
        tt:AddLine("Either falls back to the other when it has no price. Vendor materials always count at the vendor's price.", 0.64, 0.57, 0.47, true)
    end)

    -- Selling guide: only items for characters of these levels, remembered for each profession
    local levels = CreateFrame("Frame", nil, panel)
    levels:SetSize(150, 22)
    levels:SetPoint("RIGHT", panel.basis, "LEFT", -14, 0)
    panel.levels = levels
    local function levelBox(key)
        local e = CreateFrame("EditBox", nil, levels, "InputBoxTemplate")
        e:SetSize(26, 18)
        e:SetAutoFocus(false)
        e:SetNumeric(true)
        e:SetMaxLetters(2)
        e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
        e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        e:SetScript("OnTextChanged", function(self, typed)
            if not typed then return end
            P.SellingLevels(levels.prof)[key] = tonumber(self:GetText())
            P:Refresh()
        end)
        tip(e, function(_, tt)
            tt:SetText("Item levels", 1, 0.82, 0)
            tt:AddLine("Shows only recipes whose item needs a character level in this range. Type 45 in the first box for items used from level 45 up. Leave a box empty for no limit. Encore remembers the range for each profession.", 1, 1, 1, true)
        end)
        return e
    end
    levels.hi = levelBox("hi")
    levels.hi:SetPoint("RIGHT")
    levels.to = UI().Text(levels, "GameFontHighlightSmall", "to")
    levels.to:SetPoint("RIGHT", levels.hi, "LEFT", -9, 0)
    levels.lo = levelBox("lo")
    levels.lo:SetPoint("RIGHT", levels.to, "LEFT", -5, 0)
    levels.label = UI().Text(levels, "GameFontHighlightSmall", "For level")
    levels.label:SetPoint("RIGHT", levels.lo, "LEFT", -9, 0)

    -- Cooking, both guides: Master Chef points
    local chef = CreateFrame("Frame", nil, panel)
    chef:SetSize(150, 20)
    panel.chef = chef
    local function chefButton(text, by)
        return smallButton(chef, text, 22, function() P:SetMasterChef(P:MasterChef() + by); P:Recalculate(); P.RefreshRecipeRows() end, "dark")
    end
    chef.plus = chefButton("+", 1)
    chef.plus:SetPoint("RIGHT")
    chef.points = UI().Text(chef, "GameFontHighlightSmall", "0/5")
    chef.points:SetPoint("RIGHT", chef.plus, "LEFT", -4, 0)
    chef.minus = chefButton("-", -1)
    chef.minus:SetPoint("RIGHT", chef.points, "LEFT", -4, 0)
    chef.label = UI().Text(chef, "GameFontHighlightSmall", "Master Chef")
    chef.label:SetPoint("RIGHT", chef.minus, "LEFT", -8, 0)
    local function chefTip(_, tt)
        local _, talent = P:MasterChef()
        tt:SetText("Master Chef", 1, 0.82, 0)
        tt:AddLine("Legacy talent: cooking recipes have a 10% chance per point to make an extra result, 50% at 5/5.", 1, 1, 1, true)
        tt:AddLine(("Your Legacy tree has %d/5. Change the number to see profits with points you haven't spent yet. Changing it recalculates the route."):format(talent), 1, 1, 1, true)
        tt:AddLine("Profits count the extra food as an average over many crafts, one item each time.", 0.64, 0.57, 0.47, true)
    end
    tip(chef, chefTip)
    tip(chef.minus, chefTip)
    tip(chef.plus, chefTip)
end

---------------------------------------------------------------------------
-- Tooltips
---------------------------------------------------------------------------
function P.ReagentTooltip(tt, item)
    tt:SetItemByID(item)
    local p, source, info = P.Price(item)
    if not p then
        tt:AddLine("No price: not sold by vendors and not seen at the auction house. Farm it or scan the auction house.", 1, 0.5, 0.25, true)
    elseif source == "vendor" then
        tt:AddDoubleLine("Vendor", P.Coins(p), 0.64, 0.57, 0.47, 1, 1, 1)
    else
        if info and info.last then tt:AddDoubleLine("Last Auctionator scan", P.Coins(info.last), 0.64, 0.57, 0.47, 1, 1, 1) end
        if info and info.avg7 then tt:AddDoubleLine("7-day average (Encore-Stonks)", P.Coins(info.avg7), 0.64, 0.57, 0.47, 1, 1, 1) end
        if info and info.spike then tt:AddLine("The scan is far from the average, so the route uses the average.", 1, 0.5, 0.25, true) end
    end
end

-- A reagent the step crafts itself, for its row on the Now card.
function P.SubCraftTooltip(tt, m, crafts)
    if tt.SetSpellByID then tt:SetSpellByID(m.spell) else tt:SetText(m.name) end
    tt:AddLine(" ")
    tt:AddDoubleLine("Craft first", ("%d × %s"):format(crafts or 0, m.name), 0.64, 0.57, 0.47, 1, 1, 1)
    tt:AddLine("You make this reagent yourself on this step: it levels cheaper than buying it, because it costs less or its crafts give skill-ups too. What your bags already hold is used first.", 1, 1, 1, true)
    local p = P.Price(m.item)
    if p then tt:AddDoubleLine("Buying one would cost", P.Coins(p), 0.64, 0.57, 0.47, 1, 1, 1) end
    tt:AddDoubleLine("Learned", P.LearnedWhere(m), 0.64, 0.57, 0.47, 1, 1, 1)
end

-- Where a route recipe is learned, for its tooltip in the guide: the nearest trainer or recipe vendor for your side.
function P.LearnedWhere(st)
    if st.spell and P.Knows(st.spell) then return "Already known" end
    if st.how == "a" then return "Known from the start" end
    local o = P:Open()
    if type(st.how) == "number" then
        local v = P.Nearest(ns.RecipeVendors and ns.RecipeVendors[st.how])
        if v then return ("%s (%s), %s"):format(itemName(st.how), v.name, P.PlaceText(v)) end
        return itemName(st.how) .. ", from a vendor"
    end
    local t = o and P:Trainer(o.name, (st.learnAt or st.from or 0) + 1)
    if t then return ("%s, %s"):format(t.name, P.PlaceText(t)) end
    return "Any " .. (o and o.name or "") .. " trainer"
end

-- What to do with a step's crafted items, for the Then column and the Now card.
local THEN = { vendor = "Vendor", ah = "AH" }
function P.ThenTooltip(tt, st)
    if st.keep then
        local made = st.crafts * math.max(1, st.count or 1)
        tt:SetText("Keep them", 1, 0.82, 0)
        tt:AddLine(("Keep %d of the %d for %s at %d: that step uses them instead of buying or crafting more."):format(
            math.min(st.keep, made), made, st.keepFor or "a later step", st.keepAt or 0), 1, 1, 1, true)
        if st.backTotal then
            tt:AddDoubleLine(st.sellTo == "ah" and "Sell the rest on the AH" or "Vendor the rest", "+" .. P.Coins(st.backTotal), 0.64, 0.57, 0.47, 0.5, 0.88, 0.42)
        end
        tt:AddLine("Levelling guides do the same: make these while they still give skill-ups, and save them.", 0.64, 0.57, 0.47, true)
        return
    end
    if not st.sellTo then
        tt:SetText("Nothing to sell back", 1, 0.82, 0)
        tt:AddLine("No vendor price is known for this item, so the route counts nothing back for it.", 1, 1, 1, true)
        return
    end
    if st.sellTo == "ah" then
        tt:SetText("Sell on the auction house", 1, 0.82, 0)
        tt:AddLine("Players buy this to fill Waylaid Crates and it shows up in your recent scans, so it should sell. Counted at the lower of its last scan and 7-day average, after the 5% cut, which beats a vendor. If they don't sell, vendor them.", 1, 1, 1, true)
    else
        tt:SetText("Vendor it", 1, 0.82, 0)
        tt:AddLine("The route counts what a vendor pays. Only the AH resale route counts auction house sales, and only for items players buy for Waylaid Crates.", 1, 1, 1, true)
    end
    tt:AddDoubleLine("Back for each craft", P.Coins(st.back or 0), 0.64, 0.57, 0.47, 1, 1, 1)
    tt:AddDoubleLine("Back for the step", P.Coins(st.backTotal or 0), 0.64, 0.57, 0.47, 1, 1, 1)
    tt:AddLine("The route picks recipes on what they cost after this comes back.", 0.64, 0.57, 0.47, true)
end

local NEG, POS = { 1, 0.38, 0.38 }, { 0.5, 0.88, 0.42 }
local function stepNet(st)
    return (st.total or 0) + (st.learn or 0) + (st.subLearn or 0) - (st.backTotal or 0)
end

function P.StepTooltip(tt, st)
    if st.kind == "craft" then
        if tt.SetSpellByID then tt:SetSpellByID(st.spell) else tt:SetText(st.name) end
        tt:AddLine(" ")
        tt:AddDoubleLine("Skill", st.from .. " to " .. st.to, 0.64, 0.57, 0.47, 1, 1, 1)
        tt:AddDoubleLine("Colour at the start", COLOUR_NAME[st.colour] or "?", 0.64, 0.57, 0.47, unpack(COLOUR[st.colour] or COLOUR.x))
        tt:AddDoubleLine("About", st.crafts .. " crafts", 0.64, 0.57, 0.47, 1, 1, 1)
        if st.made then
            local _, _, subs, order = P.StepNeeds(st, st.crafts)
            for _, m in ipairs(order) do
                tt:AddDoubleLine("Craft first", ("%d × %s"):format(subs[m.spell], m.name), 0.64, 0.57, 0.47, 0.07, 0.78, 0.78)
            end
            tt:AddLine("Crafting these reagents levels cheaper than buying them: they cost less, or their crafts give skill-ups too.", 0.64, 0.57, 0.47, true)
        end
        for item, n in pairs(st.uses or {}) do
            tt:AddDoubleLine("Kept from " .. ((st.usesFrom or {})[item] or "?"), ("%d × %s"):format(n, itemName(item)), 0.64, 0.57, 0.47, 0.5, 0.88, 0.42)
        end
        tt:AddDoubleLine("Reagents", P.Coins(st.total), 0.64, 0.57, 0.47, 1, 1, 1)
        if st.keep then
            tt:AddDoubleLine("Keep for " .. (st.keepFor or "later"), tostring(st.keep), 0.64, 0.57, 0.47, 0.5, 0.88, 0.42)
        end
        if st.backTotal then
            tt:AddDoubleLine(st.sellTo == "ah" and "Sell on the auction house" or "Vendor the items", "+" .. P.Coins(st.backTotal), 0.64, 0.57, 0.47, 0.5, 0.88, 0.42)
        end
        for _, l in ipairs(P.StepLearns(st)) do
            local label = type(l.how) == "number" and "Recipe from a vendor" or "Learn at a trainer"
            if l ~= st then label = label .. ": " .. l.name end
            tt:AddDoubleLine(label, P.Coins(l.learn), 0.64, 0.57, 0.47, 1, 1, 1)
        end
        local where = P.LearnedWhere(st)
        if where then tt:AddDoubleLine("Learned", where, 0.64, 0.57, 0.47, 1, 1, 1) end
        if st.unknown then tt:AddLine("A reagent has no price yet: scan the auction house and recalculate.", 1, 0.5, 0.25, true) end
    elseif st.kind == "rank" then
        local o = P:Open()
        local t = trip(o and o.name or "", st)
        tt:SetText(st.name, 1, 0.82, 0)
        if t then
            tt:AddLine((t.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")), 1, 1, 1, true)
            if t.sub ~= "" then tt:AddLine(t.sub, 0.64, 0.57, 0.47, true) end
        end
    elseif st.kind == "gap" then
        tt:SetText("No trainer or vendor recipe", 1, 0.82, 0)
        tt:AddLine("No recipe from a trainer or a vendor gives skill-ups here. Recipes from drops, quests and reputation could.", 1, 1, 1, true)
    end
end

---------------------------------------------------------------------------
-- Showing a crafting route
---------------------------------------------------------------------------
local function stepText(st, key)
    local U = UI()
    if key == "skill" then
        if st.kind == "rank" then return tostring(st.at) end
        return st.from .. "-" .. st.to
    elseif key == "name" then
        if st.kind == "rank" then return "Train " .. st.name, U.COPPER end
        if st.kind == "gap" then return "No trainer or vendor recipe", U.DIM end
        return st.name, COLOUR[st.colour], st.makes and itemIcon(st.makes) or nil
    elseif key == "reag" then
        if st.kind ~= "craft" then return "" end
        local parts, made = {}, {}
        for _, m in ipairs(st.made or {}) do made[m.item] = true end
        for k = 1, #st.reag, 2 do
            parts[#parts + 1] = st.reag[k + 1] .. " " .. itemName(st.reag[k]) .. (made[st.reag[k]] and " (craft)" or "")
        end
        return table.concat(parts, ", "), U.DIM
    elseif key == "crafts" then
        return st.kind == "craft" and tostring(st.crafts) or ""
    elseif key == "cost" then
        if st.kind == "gap" then return "" end
        if st.kind == "rank" then return P.Coins(st.cost or 0) end
        return P.Coins(st.total + (st.learn or 0) + (st.subLearn or 0)), st.unknown and { 1, 0.5, 0.25 } or nil
    elseif key == "then" then
        if st.kind ~= "craft" then return "" end
        if st.keep then return "Keep", { 0.5, 0.88, 0.42 } end
        if not st.sellTo then return "" end
        return THEN[st.sellTo], st.sellTo == "ah" and { 1, 0.82, 0 } or { 0.07, 0.78, 0.78 }
    elseif key == "net" then
        if st.kind == "gap" then return "" end
        -- Net is what the step leaves you with: minus while it costs, plus when the sales pay it back and more.
        if st.kind == "rank" then return "-" .. P.Coins(st.cost or 0), NEG end
        local n = stepNet(st)
        if n < 0 then return "+" .. P.Coins(-n), POS end
        if n == 0 then return P.Coins(0) end
        return "-" .. P.Coins(n), st.unknown and { 1, 0.5, 0.25 } or NEG
    end
end

local function stepValue(st, key)
    if key == "skill" then return st.at or st.from end
    if key == "name" then return st.name or "" end
    if key == "crafts" then return st.crafts or 0 end
    if key == "reag" then return st.reag and st.reag[1] and itemName(st.reag[1]) or "" end
    if key == "cost" then return st.kind == "rank" and (st.cost or 0) or ((st.total or 0) + (st.learn or 0) + (st.subLearn or 0)) end
    if key == "then" then return st.keep and "keep" or st.sellTo or "" end
    if key == "net" then return -(st.kind == "rank" and (st.cost or 0) or stepNet(st)) end
end

local function showCraft(o)
    local v = view.craft
    local route = P:Route(o)
    local idx = P.Progress(route, o.base, o.max)
    local stale = P.Stale(route, idx)
    if stale then
        v.status:SetText("|cffff8040" .. stale .. "|r")
    else
        v.status:SetText(("%s route, made %s"):format(MODE_NAME[route.mode], P.Ago(route.made)))
    end
    local use, points = P:WorkingOvertime()
    v.wo:SetChecked(use)
    v.woPoints:SetText(points .. "/5")
    v.woMinus:SetEnabled(points > 0)
    v.woPlus:SetEnabled(points < P.WO_MAX)

    v.bar:SetMinMaxValues(0, route.top)
    v.bar:SetValue(o.base)
    v.bar.text:SetText(("%s %d / %d"):format(o.shown, o.base, o.max))

    -- Now, or the step clicked in the list
    local sel = v.sel
    if sel then
        local found
        for i = idx + 1, #route.steps do if route.steps[i] == sel then found = true break end end
        if not found then sel, v.sel = nil, nil end
    end
    local now, st = v.now, sel or route.steps[idx]
    local y = -76
    now.back2:SetShown(sel ~= nil)
    if st and st.kind == "craft" then
        v.nowStep = st
        now:Show()
        local left = P.CraftsLeft(st, o.base)
        now.head:SetText((sel and "STEP · %d TO %d" or "NOW · %d TO %d"):format(st.from, st.to))
        now.icon:SetTexture(st.makes and itemIcon(st.makes) or "Interface\\Icons\\INV_Misc_QuestionMark")
        now.title:SetText(hex(COLOUR[st.colour]) .. ("Make %d × %s|r"):format(left, st.name))
        now.sub:SetText(("%s · about %d crafts · %s"):format(COLOUR_NAME[st.colour], st.crafts, P.Coins(st.total)))
        -- Reagents the step crafts itself first (what the bags hold of them is used first), then what to buy.
        -- The step to do now counts what the bags hold; a step further on counts what earlier steps keep for it.
        local buy, buyOrder, subs, subOrder = P.StepNeeds(st, left, (not sel) and P.BagPool() or nil)
        local n = 0
        if sel and st.uses then
            local f = left / math.max(1, st.crafts)
            for item, k in pairs(st.uses) do
                local r = now.reag[n + 1]
                if not r then break end
                n = n + 1
                r.item, r.sub, r.subCrafts = item, nil, nil
                r.icon:SetTexture(itemIcon(item))
                r.left:SetText("|cff80e06bKept|r " .. itemName(item))
                r.right:SetText(("%d · from %s"):format(math.ceil(k * f - 1e-9), tostring((st.usesFrom or {})[item] or "?")))
                r:Show()
            end
        end
        for _, m in ipairs(subOrder) do
            local r = now.reag[n + 1]
            if not r then break end
            n = n + 1
            r.item, r.sub, r.subCrafts = nil, m, subs[m.spell]
            r.icon:SetTexture(itemIcon(m.item))
            r.left:SetText("|cff12c7c7Craft|r " .. m.name)
            r.right:SetText(("%d × · |cff12c7c7skill-ups|r"):format(subs[m.spell]))
            r:Show()
        end
        for _, item in ipairs(buyOrder) do
            local r = now.reag[n + 1]
            if not r then break end
            n = n + 1
            local need = math.ceil(buy[item] - 1e-9)
            local have = math.min(P.Have(item), need)
            local p, source = P.Price(item)
            r.item, r.sub, r.subCrafts = item, nil, nil
            r.icon:SetTexture(itemIcon(item))
            r.left:SetText(itemName(item))
            local col = have >= need and "|cff12c7c7" or "|cffa39178"
            r.right:SetText(("%s%d/%d|r · %s"):format(col, have, need, p and (P.Coins((need - have) * p) .. (source == "vendor" and " vendor" or "")) or "|cffff8040no price|r"))
            r:Show()
        end
        for k = n + 1, #now.reag do now.reag[k]:Hide(); now.reag[k].item = nil; now.reag[k].sub = nil end
        local h = math.max(156, 104 + n * 14)
        now:SetSize(RIGHT, h)
        y = -76 - h - 6
        now.back:ClearAllPoints()
        now.back:SetPoint("TOPLEFT", 8, -60 - n * 14)
        if st.keep then
            local made = left * math.max(1, st.count or 1)
            local keep = math.min(made, math.ceil(st.keep * left / math.max(1, st.crafts) - 1e-9))
            now.back:SetText((keep >= made and "|cff80e06bThen keep all %d for %s|r" or "|cff80e06bThen keep %d for %s|r, sell the rest"):format(
                keep, st.keepFor or "a later step"))
        elseif st.sellTo and st.back then
            local back = st.back * left
            local cost = st.mat * left
            now.back:SetText(("Then %s the %d: +%s back, so %s"):format(st.sellTo == "ah" and "sell on the AH" or "vendor",
                left * math.max(1, st.count or 1), P.Coins(back),
                back >= cost and ("a profit of " .. P.Coins(back - cost)) or ("it costs " .. P.Coins(cost - back))))
        else
            now.back:SetText("|cffa39178Nothing to sell back from this step.|r")
        end
    else
        v.nowStep = nil
        now:Hide()
    end

    -- Next trip: the first rank or recipe to learn from here on; for a clicked step, that step's own.
    local t
    if sel then
        t = trip(o.name, sel)
        if not t and sel.kind == "craft" then
            t = { text = ("|cffffffff%s|r: %s"):format(sel.name, P.LearnedWhere(sel)) }
        elseif not t and sel.kind == "gap" then
            t = { text = ("At |cffffffff%d|r: no trainer or vendor recipe gives skill-ups"):format(sel.from),
                sub = "Recipes from drops, quests and reputation could." }
        end
    else
        for i = idx, #route.steps do
            t = trip(o.name, route.steps[i])
            if t then break end
            if route.steps[i].kind == "gap" then break end
        end
    end
    v.trip.back2:SetShown(sel ~= nil and sel.kind ~= "craft")
    if t then
        v.trip.text:SetText(t.text)
        v.trip.sub:SetText(t.sub or "")
        v.trip.place = t.place
        v.trip.go:SetEnabled(t.place ~= nil)
        v.trip:ClearAllPoints()
        v.trip:SetPoint("TOPLEFT", LEFTW + 8, y)
        v.trip:Show()
    else
        v.trip:Hide()
    end
    v.table:ClearAllPoints()
    v.table:SetPoint("TOPLEFT", 0, -22)
    v.table:SetPoint("BOTTOMRIGHT", v, "BOTTOMLEFT", LEFTW, 38)
    local rows = {}
    for i = idx + 1, #route.steps do rows[#rows + 1] = route.steps[i] end
    v.table:SetRows(rows, stepText, stepValue)

    -- Shopping list
    local hasAPI = P.HasShoppingAPI()
    v.shop:SetEnabled(hasAPI)
    v.shop:SetChecked(hasAPI and P:DB().shopping)
    if not hasAPI then
        v.shopText:SetText("|cff808080Auctionator shopping list (requires Auctionator)|r")
    elseif P:DB().shopping then
        local missing = P.Missing(route, idx, o.base)
        v.shopText:SetText(("Auctionator list \"%s\": %d to buy"):format(P.ListName(o.name), #missing))
        P:UpdateShopping(o.name, route, idx, o.base)
    else
        v.shopText:SetText("Auctionator shopping list")
    end

    local cost, crafts, back = 0, 0, 0
    for i = idx, #route.steps do
        local s = route.steps[i]
        if s.kind == "craft" then
            local left = P.CraftsLeft(s, o.base)
            crafts = crafts + left
            if s.made then
                local _, _, subs, order = P.StepNeeds(s, left)
                for _, m in ipairs(order) do crafts = crafts + subs[m.spell] end
            end
            back = back + (s.back or 0) * left
            cost = cost + s.mat * left + stepLearn(s)
        elseif s.kind == "rank" then
            cost = cost + (s.cost or 0)
        end
    end
    local last = route.steps[#route.steps]
    local goal = last and (last.kind == "gap" and last.from or last.to or last.at) or route.top
    v.foot:SetText(("To %d: %d crafts · %s, %s back"):format(goal, crafts, P.Coins(cost), P.Coins(back)))
    local net = back - cost
    v.footRight:SetText("Net " .. (net < 0 and "|cffff6060-|r" or net > 0 and "|cff80e06b+|r" or "") .. P.Coins(math.abs(net)))
end

---------------------------------------------------------------------------
-- Showing where to farm
---------------------------------------------------------------------------
local function setTrip(t, prof, cap, at)
    local r = P.NextRank(prof, cap)
    if not r then t:Hide() return false end
    local info = trip(prof, { kind = "rank", at = r.skill, rank = r, name = r.name, cost = r.cost })
    if not info then t:Hide() return false end
    t.text:SetText(info.text)
    t.sub:SetText(info.sub or "")
    t.place = info.place
    t.go:SetEnabled(info.place ~= nil)
    t:Show()
    return true
end

local function showGather(o)
    local v = view.gather
    v.bar:SetMinMaxValues(0, 300)
    v.bar:SetValue(o.base)
    v.bar.text:SetText(("%s %d / %d"):format(o.shown, o.base, o.max))
    local res = P.FarmPicks(o.name, o.base) or { picks = {} }
    local kind = P.GATHERING[o.name]
    local showNodes = (kind == "mining" or kind == "herbalism")
    if o.name == "Mining" or o.name == "Herbalism" then
        local parts = {}
        for i, n in ipairs(res.nodes or {}) do
            if i > 4 then break end
            parts[#parts + 1] = hex(COLOUR[n.colour]) .. n.node.name .. "|r"
        end
        v.what:SetText(#parts > 0 and ("Skill-ups from " .. table.concat(parts, ", ")) or "No node gives skill-ups at your skill.")
    elseif o.name == "Skinning" then
        v.what:SetText(("You can skin beasts up to level %d. Zones with the most beasts that still give skill-ups:"):format(res.maxLevel or 0))
    else
        v.what:SetText("Fish where the zone level is close to your skill ÷ 5; a catch can still get away below it.")
    end
    local y = -22 - (v.what:GetStringHeight() or 12) - 8
    for i, c in ipairs(v.picks) do
        local pk = res.picks[i]
        if pk then
            c.mapID = pk.map
            c.zone:SetText(pk.name or P.ZoneName(pk.map))
            local info, z = pk.info, ns.Zones[pk.map]
            if o.name == "Skinning" then
                c.sub:SetText(("Beasts level %d-%d · about %d spawns"):format(info.lo, info.hi, info.spawns))
            elseif o.name == "Fishing" then
                local names = {}
                for k, id in ipairs(info.fish) do if k <= 2 then names[#names + 1] = itemName(id) end end
                if info.city then
                    c.sub:SetText(("City water · %s"):format(table.concat(names, ", ")))
                else
                    c.sub:SetText(("Zone level %d-%d · %s"):format(info.lo, info.hi, table.concat(names, ", ")))
                end
            else
                c.sub:SetText(("About %d nodes · %s%s"):format(info.nodes, table.concat(info.names, ", "),
                    z and z.lo and z.hi and (" · level " .. z.lo .. "-" .. z.hi) or ""))
            end
            c.kind = showNodes and kind or nil
            c.nodes:SetShown(showNodes)
            c.nodes:SetEnabled(showNodes and P.HasGatherLite())
            c.tipFn = function(tt)
                tt:SetText(pk.name or P.ZoneName(pk.map), 1, 0.82, 0)
                if pk.maps then
                    local zones = {}
                    for _, m in ipairs(pk.maps) do zones[#zones + 1] = P.ZoneName(m) end
                    tt:AddLine(table.concat(zones, ", "), 0.95, 0.9, 0.81, true)
                end
                tt:AddLine(c.sub:GetText(), 1, 1, 1, true)
                if o.name == "Fishing" then
                    for _, id in ipairs(info.fish) do tt:AddLine(itemName(id), 0.64, 0.57, 0.47) end
                end
            end
            c:ClearAllPoints()
            c:SetPoint("TOPLEFT", 0, y)
            c:Show()
            y = y - 54
        else
            c:Hide()
        end
    end
    if #res.picks == 0 then
        v.next:SetText("No zone found for your skill.")
    elseif res.nextNode then
        v.next:SetText(("At %d: %s"):format(res.nextNode.levels[1], res.nextNode.name))
    else
        v.next:SetText("")
    end
    v.next:ClearAllPoints()
    v.next:SetPoint("TOPLEFT", 0, y - 2)
    y = y - 20
    v.trip:ClearAllPoints()
    v.trip:SetPoint("TOPLEFT", 0, y)
    if setTrip(v.trip, o.name, o.max, o.base) then y = y - 46 end
    v.note:ClearAllPoints()
    v.note:SetPoint("TOPLEFT", 0, y)
    if o.name == "Mining" then
        v.note:SetText("Smelting also gives skill-ups.")
    elseif o.name == "Fishing" then
        v.note:SetText("Fishing skill goes up with every catch, faster at low skill. Where you fish doesn't change that, as long as fish don't get away.")
    else
        v.note:SetText("")
    end
    local fishing = o.name == "Fishing"
    v.qol:SetShown(fishing)
    v.qolNote:SetShown(fishing)
    v.qol:SetEnabled(fishing and P.HasFishing())
end

---------------------------------------------------------------------------
-- Route storage
---------------------------------------------------------------------------
local replanned = {}
function P:Route(o)
    local routes = self:Char().routes
    local r = routes[o.name]
    if not r or r.version ~= 4 then
        r = self:MakeRoute(o)
    end
    -- Vendor prices of items the client hasn't loaded yet are missing from a fresh route: the client loads them
    -- on request, so plan once more a moment later (once a session for each profession).
    if (r.sellMissing or 0) > 0 and not replanned[o.name] and C_Timer and time() - (r.made or 0) < 60 then
        replanned[o.name] = true
        C_Timer.After(3, function()
            local cur = P:Open()
            if cur and cur.name == o.name then P:MakeRoute(cur); P:Refresh() end
        end)
    end
    return r
end

function P:MakeRoute(o)
    local r = P.Plan(o.name, o.base, { mode = self:DB().mode, bonus = self:Bonus(), extra = self:ExtraItems(o.name), cap = o.max })
    r.version = 4 -- 2: steps carry what their items sell back for; 3: the reagents they craft (st.made); 4: what
    -- they keep for later steps (st.keep, st.uses)
    self:Char().routes[o.name] = r
    return r
end

function P:Recalculate()
    local o = self:Open()
    if not o or P.GATHERING[o.name] or o.name == "Fishing" or not ns.Recipes[o.name] then return false end
    self:MakeRoute(o)
    self:Refresh()
    return true
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------
local lastKey, lastName
function P:Refresh()
    if button then
        button:SetOn(self:IsOn())
    end
    if not (panel and ProfessionsFrame) then return end
    if not (self:IsOn() and ProfessionsFrame:IsShown()) then panel:Hide() return end
    panel:Show()
    local o = self:Open()
    -- The tab order follows the profession's skill. Switching to another profession opens it on its first tab; a
    -- tab the player clicks stays picked while that profession is open.
    local maxed = o and (o.base or 0) >= MAXED_SKILL or false
    local tabs = panel.tabRows[maxed and "maxed" or "normal"]
    panel.tabRows.normal:SetShown(not maxed)
    panel.tabRows.maxed:SetShown(maxed)
    if o and o.name ~= lastName then
        self:DB().tab = tabs.order[1]
    end
    lastName = o and o.name or lastName
    view.empty:Hide(); view.craft:Hide(); view.gather:Hide(); view.sell:Hide()
    panel.cog:SetShown(o and o.name == "Fishing" and self:DB().tab ~= "sell" and P.HasFishing() or false)
    for _, b in pairs(panel.modes) do b:Hide() end
    local selling = self:DB().tab == "sell"
    tabs:Select(tabs.order[1] == (selling and "sell" or "level") and 1 or 2)
    panel.basis:SetShown(selling)
    local levels, range = panel.levels, o and P.SellingLevels(o.name)
    levels:SetShown(selling and range ~= nil)
    if range and levels.prof ~= o.name then
        levels.prof = o.name
        for _, key in ipairs({ "lo", "hi" }) do
            levels[key]:ClearFocus()
            levels[key]:SetText(tostring(range[key] or ""))
        end
    end
    local chef = panel.chef
    chef:SetShown(o ~= nil and o.name == "Cooking")
    if chef:IsShown() then
        local points = self:MasterChef()
        chef.points:SetText(points .. "/5")
        chef.minus:SetEnabled(points > 0)
        chef.plus:SetEnabled(points < P.CHEF_MAX)
        -- Left of the level boxes on the Selling guide, of the route buttons on the levelling guide
        chef:ClearAllPoints()
        chef:SetPoint("TOPRIGHT", selling and -350 or -332, -32)
    end
    if not o then
        panel.title:SetText(selling and "Selling guide" or "Levelling guide")
        view.empty:Show()
        lastKey = nil
        return
    end
    lastKey = o.name .. ":" .. o.base .. ":" .. o.max
    if selling then
        panel.title:SetText("Selling guide")
        panel.basis:SetValue(P.SellingDB().basis)
        view.sell:Show()
        P.ShowSelling(o)
        return
    end
    if P.GATHERING[o.name] or o.name == "Fishing" then
        panel.title:SetText(o.name == "Fishing" and "Where to fish" or "Where to farm")
        view.gather:Show()
        showGather(o)
    elseif ns.Recipes[o.name] then
        panel.title:SetText("Levelling guide")
        for m, b in pairs(panel.modes) do
            b:Show()
            b:SetOn(self:DB().mode == m)
        end
        view.craft:Show()
        showCraft(o)
    else
        panel.title:SetText("Levelling guide")
        view.empty:Show()
    end
end

local function protectedRefresh()
    local ok, err = pcall(P.Refresh, P)
    if not ok and P.Report then P.Report(err) end
end

---------------------------------------------------------------------------
-- The round Encore button at the top right
---------------------------------------------------------------------------
local function buildButton()
    -- The kit's module toggle: the painted Encore-Professions medallion, grey and dim while the guide is off, in
    -- colour with a gold halo while it is on.
    button = UI().ModuleToggle(ProfessionsFrame, ICON, 36)
    _G.EncoreProfessionsButton = button
    -- Top right, just under the close button, so it shows on every tab of the window (the overview too), and on
    -- a frame level above everything the window's pages draw (their bars and art sit hundreds of levels up).
    local close = ProfessionsFrame.CloseButton or _G.ProfessionsFrameCloseButton
    if close then
        -- Under the title bar, below and just left of the close button.
        button:SetPoint("CENTER", close, "CENTER", -22, -38)
    else
        button:SetPoint("TOPRIGHT", ProfessionsFrame, "TOPRIGHT", -24, -32)
    end
    local function raise()
        button:SetFrameStrata(ProfessionsFrame:GetFrameStrata())
        button:SetFrameLevel(math.min(9000, (ProfessionsFrame:GetFrameLevel() or 1) + 1000))
    end
    raise()
    ProfessionsFrame:HookScript("OnShow", raise)
    button:SetOn(P:IsOn())
    button:SetScript("OnClick", function()
        P:SetOn(not P:IsOn())
    end)
    tip(button, function(_, tt)
        tt:SetText("Encore-Professions", 1, 0.82, 0)
        tt:AddLine("Turns the levelling guide on or off. Encore remembers the setting.", 1, 1, 1, true)
        tt:AddLine("While it is on, the guide opens by itself whenever you open your professions.", 1, 1, 1, true)
        tt:AddLine(P:IsOn() and "On" or "Off", 0.07, 0.78, 0.78)
    end)
end

---------------------------------------------------------------------------
-- Hooking the profession window (Blizzard_Professions loads when it is first opened)
---------------------------------------------------------------------------
-- Errors are said once each in chat: many players have Lua errors hidden, and a guide that fails to build would
-- otherwise just be missing.
local reported = {}
local function report(err)
    err = tostring(err)
    if reported[err] then return end
    reported[err] = true
    P.Print("|cffff6040the guide hit an error:|r %s", err)
end
P.Report = report

local attached
local function attach()
    if attached or not ProfessionsFrame then return end
    attached = true
    -- The button first, on its own: it stays even if the guide can't be built.
    local okButton, errButton = pcall(buildButton)
    if not okButton then report(errButton) end
    local ok, err = pcall(build)
    if not ok then
        if panel then panel:Hide() end
        panel = nil
        report(err)
        return
    end
    panel:Hide()
    ProfessionsFrame:HookScript("OnShow", function() C_Timer.After(0, protectedRefresh) end)
    ProfessionsFrame:HookScript("OnHide", function() panel:Hide() end)
    -- The window changes profession through its own tabs; check a few times a second while it shows.
    local elapsed, rowKey = 0, nil
    panel.watch = CreateFrame("Frame", nil, ProfessionsFrame)
    panel.watch:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < 0.5 then return end
        elapsed = 0
        local o = P:Open()
        local key = o and (o.name .. ":" .. o.base .. ":" .. o.max) or nil
        -- The chance and profit beside each recipe follow the skill, guide on or off.
        if key ~= rowKey then rowKey = key; P.RefreshRecipeRows() end
        if not P:IsOn() then return end
        if key ~= lastKey or not panel:IsShown() then protectedRefresh() end
    end)
    P.AttachRecipeList()
    if ProfessionsFrame:IsShown() then protectedRefresh() end
end

P.Attach = attach

local bagsPending, rowsPending
local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("BAG_UPDATE_DELAYED")
pcall(events.RegisterEvent, events, "TRADE_SKILL_LIST_UPDATE")
events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" then
        if name == "Blizzard_Professions" then attach() end
    elseif event == "PLAYER_LOGIN" then
        P:DB()
        attach()
    elseif event == "BAG_UPDATE_DELAYED" or event == "TRADE_SKILL_LIST_UPDATE" then
        -- A recipe list update that arrives while a bag update is waiting still redraws the recipe rows.
        if event == "TRADE_SKILL_LIST_UPDATE" then rowsPending = true end
        if panel and ProfessionsFrame and ProfessionsFrame:IsShown() and not bagsPending then
            bagsPending = true
            C_Timer.After(1, function()
                bagsPending = false
                if panel:IsShown() then protectedRefresh() end
                if rowsPending then rowsPending = false; P.RefreshRecipeRows() end
            end)
        end
    end
end)
