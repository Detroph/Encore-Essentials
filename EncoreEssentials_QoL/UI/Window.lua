-- Encore-QoL: the window, in the Encore-DB style (redesign approved by Det 2026-12-01).
-- 1100 x 680 by default (drag the corner to resize). Square icon tabs down the outside of the left edge: Search all,
-- Overview, then one per tab. A tab shows a tree of its sections and features on the left (each feature with a small
-- switch), and the picked feature on the right: its name, a big switch and what it does, then its settings in cards,
-- two side by side (more when the window is wider), every row the same height. A feature's buttons sit in one row at
-- the bottom, Reset to defaults on the right. Search all finds features and single settings in every tab and has a
-- detail pane to change the setting in place; Overview lists what is on and which addon runs it.
-- Everything is built from the feature list, so new features show up here, in search and in the Overview.
-- Every piece comes from the shared Encore UI kit (EncoreEssentials/UI/Kit.lua) and follows the Look setting.
local _, ns = ...
local Q = ns.QoL
local W = Q.W
local UI = _G.EncoreEssentials.UI

local DEFAULT_W, DEFAULT_H = 1100, 680
local MIN_W, MIN_H = 1000, 560
local LIST_W = 250          -- the tree list in a tab and in the Overview
local SEARCH_LIST_W = 200   -- the list in Search all
local DETAIL_W = 300        -- Search all's detail pane
local ROW = 30              -- one setting row in a card
local TREE_ROW = 26         -- one feature row in the tree
local GROUP_ROW = 22        -- a heading or plain entry in a list
local GRID_ROW = 54         -- one result in Search all and the Overview
local CARD_MIN = 380        -- a card column is at least this wide (but there are always two, unless one card)
local PANE_TOP, PANE_BOTTOM = -62, 34 -- PANE_TOP is -34 in the Soft look (no portrait), set in create()
local ICONS = "Interface\\Icons\\"

-- Side tabs, top to bottom. A gap follows Search all and the Overview.
local SIDE = {
    { key = "search", name = "Search all", icon = "Interface\\Common\\UI-Searchbox-Icon", coords = { 0.1, 0.9, 0.1, 0.9 }, gap = true },
    { key = "overview", name = "Overview", icon = Q.ICON, gap = true },
    { key = "qol", icon = ICONS .. "INV_Misc_Bag_09" },
    { key = "interface", icon = ICONS .. "INV_Gizmo_01" },
    { key = "visual", icon = ICONS .. "INV_Misc_Spyglass_01" },
    { key = "combat", icon = ICONS .. "Ability_Warrior_Rampage" },
    { key = "pvp", icon = ICONS .. "INV_BannerPVP_02" },
    { key = "professions", icon = ICONS .. "Trade_Fishing" },
}
local TAB_NAME, TAB_ICON = {}, {}
for _, t in ipairs(Q.TABS) do TAB_NAME[t.id] = t.name end
for _, t in ipairs(SIDE) do
    t.name = t.name or TAB_NAME[t.key] or t.key
    TAB_ICON[t.key] = t.icon
end

local frame, statusText
local views, sideButtons = {}, {}
local panes = {}        -- feature id -> its settings pane (built once)
local needsLayout = false

local function saved() return Q.db.window end
local function hex(c) return ("|cff%02x%02x%02x"):format(c[1] * 255, c[2] * 255, c[3] * 255) end

local function lower(s) return (type(s) == "string" and s or ""):lower() end

---------------------------------------------------------------------------
-- Status of a feature, as text and colour
---------------------------------------------------------------------------
local function statusWord(f)
    if f.status == "on" then return "On", UI.GREEN end
    if f.status == "locked" then return "In " .. (f.owner or "another addon"), UI.GOLD end
    if f.status == "replaced" then return "Replaced", UI.GOLD end
    if f.status == "error" then return "Error", { 1, 0.35, 0.30 } end
    return "Off", UI.DIM
end
local function statusLabel(f)
    local w, c = statusWord(f)
    return hex(c) .. w .. "|r"
end
local function isActive(f) return f.status ~= "off" end

---------------------------------------------------------------------------
-- Option groups: a "group" option starts a card; when(f) decides if the card shows. Buttons go in the bottom row,
-- notes above the cards.
---------------------------------------------------------------------------
local function optionGroups(f)
    local groups, buttons, notes, g = {}, {}, {}, nil
    for _, o in ipairs(f.options or {}) do
        if o.kind == "group" then
            g = { title = o.text, when = o.when, items = {} }
            groups[#groups + 1] = g
        elseif o.kind == "button" then
            buttons[#buttons + 1] = o
        elseif o.kind == "note" then
            notes[#notes + 1] = o
        else
            if not g then
                g = { title = "Settings", items = {} }
                groups[#groups + 1] = g
            end
            g.items[#g.items + 1] = o
        end
    end
    local list = {}
    for _, x in ipairs(groups) do if #x.items > 0 then list[#list + 1] = x end end
    return list, buttons, notes
end

local function groupShown(f, g)
    if not g.when then return true end
    local ok, v = pcall(g.when, f)
    return ok and v and true or false
end

local function noteText(f, o)
    local t = o.text
    if type(t) == "function" then
        local ok, v = pcall(t, f)
        t = ok and v or nil
    end
    return type(t) == "string" and t or ""
end

-- A setting a player can change (not a heading, note or button)
local function isSetting(o) return o.kind == "check" or o.kind == "slider" or o.kind == "choice" or o.kind == "color" or o.kind == "edit" end

---------------------------------------------------------------------------
-- Controls. buildControl(parent, f, o) -> control with :Refresh(), placed by the caller.
---------------------------------------------------------------------------
local function buildControl(parent, f, o)
    local c
    if o.kind == "check" then
        c = W.Check(parent, o.name or "")
        c.onChange = function(v) f:Set(o.key, v) end
        c.Refresh = function(self) self:SetChecked(f:Get(o.key) == true) end
        c.label:SetWordWrap(false)
        c.label:SetJustifyH("LEFT")
    elseif o.kind == "slider" then
        c = W.Slider(parent, nil, {
            inline = true, width = 200, min = o.min, max = o.max, step = o.step, fmt = o.fmt, marker = o.marker,
            onChange = function(v) f:Set(o.key, v) end,
        })
        c.Refresh = function(self) self:SetValue(tonumber(f:Get(o.key)) or o.min) end
        c.maxW = 360
    elseif o.kind == "choice" then
        c = W.Choice(parent, "", type(o.choices) == "function" and o.choices() or o.choices, function(v) f:Set(o.key, v) end)
        c.Refresh = function(self) self:SetValue(f:Get(o.key)) end
        c.maxW = 240
        c.Resize = function(self, w) self:SetWidth(w) self.button:SetWidth(w) end
    elseif o.kind == "color" then
        c = W.Swatch(parent, "", function(v) f:Set(o.key, v) end)
        c:SetWidth(40)
        c.Refresh = function(self) self:SetValue(f:Get(o.key) or { 1, 1, 1 }) end
        c.fixed = true
    elseif o.kind == "edit" then
        c = W.Edit(parent, "", function(v) f:Set(o.key, v) end)
        c.Refresh = function(self) self:SetValue(f:Get(o.key)) end
        c.maxW = 240
        c.Resize = function(self, w) self:SetWidth(w) if self.box then self.box:SetWidth(w - 8) end end
    elseif o.kind == "button" then
        c = W.Button(parent, o.name, function() o.onClick(f) end, 110)
        c:SetWidth(math.max(110, (c:GetFontString() and c:GetFontString():GetStringWidth() or #(o.name or "") * 6) + 26))
        c.always = o.always -- usable while the feature is off (e.g. Preview)
    end
    if c then c.kind = o.kind end
    if c and o.tip then W.Tooltip(c.button or c.slider or c, o.name, o.tip) end
    return c
end

-- Settings can be changed while a feature is off; buttons act, so they need it on (unless always).
local function lockControl(f, c)
    if not c.SetLocked then return end
    c:SetLocked(f.owner ~= nil or (c.kind == "button" and not c.always and not f.active))
end

-- Back to the feature's defaults (asks first).
StaticPopupDialogs = StaticPopupDialogs or {}
StaticPopupDialogs.ENCORE_QOL_RESET_FEATURE = {
    text = "Set every setting of %s back to its default?",
    button1 = YES or "Yes", button2 = NO or "No",
    OnAccept = function(_, f)
        if not f then return end
        for _, o in ipairs(f.options or {}) do
            if o.key and isSetting(o) then
                local d = f.defaults and f.defaults[o.key]
                if type(d) == "table" then d = CopyTable and CopyTable(d) or { unpack(d) } end
                f:Set(o.key, d)
            end
        end
        Q:RefreshWindow(true)
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}
StaticPopupDialogs.ENCORE_QOL_ALL_OFF = {
    text = "Turn off every Encore-QoL feature that Encore runs now?",
    button1 = YES or "Yes", button2 = NO or "No",
    OnAccept = function()
        for _, f in ipairs(Q.order) do
            if f.status == "on" or (f.status == "error" and f:Saved().on) then Q:SetEnabled(f.id, false) end
        end
        Q:RefreshWindow(true)
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

---------------------------------------------------------------------------
-- A feature's settings pane: header (name, big switch, what it does), the lock notice, notes, the cards, and the
-- row of buttons at the bottom. Built once per feature, laid out for the pane's width.
---------------------------------------------------------------------------
local function rowHover(card, o)
    if not o.tip then return nil end
    local h = CreateFrame("Frame", nil, card)
    h:EnableMouse(true)
    W.Tooltip(h, o.name, o.tip)
    return h
end

local function buildCard(pane, f, g)
    local card = CreateFrame("Frame", nil, pane.content)
    UI.Card(card)
    card.group = g
    card.title = UI.Text(card, "GameFontNormalSmall", (g.title or ""):upper(), UI.COPPER)
    card.title:SetPoint("TOPLEFT", 10, -8)
    card.title:SetPoint("RIGHT", -10, 0)
    card.title:SetJustifyH("LEFT")
    card.title:SetWordWrap(false)
    card.line = card:CreateTexture(nil, "ARTWORK")
    card.line:SetHeight(1)
    card.line:SetPoint("TOPLEFT", 8, -24)
    card.line:SetPoint("TOPRIGHT", -8, -24)
    card.line:SetColorTexture(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 0.18)
    card.rows = {}
    for i, o in ipairs(g.items) do
        local c = buildControl(card, f, o)
        if c then
            local row = { o = o, control = c }
            if i % 2 == 0 then
                row.stripe = card:CreateTexture(nil, "BACKGROUND", nil, 1)
                row.stripe:SetColorTexture(1, 1, 1, 0.025)
            end
            if o.kind ~= "check" then
                row.label = UI.Text(card, "GameFontHighlight", o.name or o.key or "", UI.INK)
                row.label:SetJustifyH("LEFT")
                row.label:SetWordWrap(false)
                row.hover = rowHover(card, o)
            end
            -- lit up for a moment when Search all's "Show in" opens this setting
            row.flash = card:CreateTexture(nil, "BACKGROUND", nil, 2)
            row.flash:SetColorTexture(UI.GOLD[1], UI.GOLD[2], UI.GOLD[3], 0.16)
            row.flash:Hide()
            card.rows[#card.rows + 1] = row
            pane.controls[#pane.controls + 1] = c
            pane.rowByKey[o.key or ""] = row
        end
    end
    card.height = 28 + #card.rows * ROW + 6
    card:SetHeight(card.height)

    -- Lays the rows out for this card width: tick boxes sit before their label (which gets the full width); other
    -- controls sit in the right-hand column.
    function card:Layout(cw)
        self:SetWidth(cw)
        local lw = math.min(380, math.floor(cw * 0.5))
        local ctrlW = math.min(360, cw - lw - 14)
        for i, row in ipairs(self.rows) do
            local o, c = row.o, row.control
            local top = -(28 + (i - 1) * ROW)
            local mid = top - ROW / 2
            if row.stripe then
                row.stripe:ClearAllPoints()
                row.stripe:SetPoint("TOPLEFT", 1, top)
                row.stripe:SetPoint("TOPRIGHT", -1, top)
                row.stripe:SetHeight(ROW)
            end
            row.flash:ClearAllPoints()
            row.flash:SetPoint("TOPLEFT", 1, top)
            row.flash:SetPoint("TOPRIGHT", -1, top)
            row.flash:SetHeight(ROW)
            c:ClearAllPoints()
            if o.kind == "check" then
                c:SetPoint("LEFT", self, "TOPLEFT", 7, mid)
                c.label:SetWidth(cw - 46)
                c:SetHitRectInsets(0, -(cw - 46), 0, 0)
            else
                row.label:ClearAllPoints()
                row.label:SetPoint("LEFT", self, "TOPLEFT", 10, mid)
                row.label:SetWidth(lw - 14)
                if row.hover then
                    row.hover:ClearAllPoints()
                    row.hover:SetPoint("TOPLEFT", 1, top)
                    row.hover:SetSize(lw - 4, ROW)
                end
                if not c.fixed then
                    local w = math.max(80, math.min(c.maxW or 220, ctrlW))
                    if c.Resize then c:Resize(w) else c:SetWidth(w) end
                end
                c:SetPoint("LEFT", self, "TOPLEFT", lw, mid)
            end
        end
    end
    return card
end

local function buildPane(f, holder, buttonBar)
    local pane = CreateFrame("Frame", nil, holder)
    pane:SetAllPoints()
    pane:Hide()
    pane.feature = f
    pane.controls, pane.rowByKey = {}, {}

    pane.title = pane:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    UI.TitleFont(pane.title, 20)
    pane.title:SetPoint("TOPLEFT", 14, -12)
    pane.title:SetPoint("RIGHT", -150, 0)
    pane.title:SetJustifyH("LEFT")
    pane.title:SetWordWrap(false)
    pane.title:SetText(f.name)
    pane.switch = UI.Switch(pane, function(self) Q:SetEnabled(f.id, not self.on) end)
    pane.switch:SetScale(1.15)
    pane.switch:SetPoint("TOPRIGHT", -16 / 1.15, -12 / 1.15)
    W.Tooltip(pane.switch, function() return f.owner and f.owner or (f:Saved().on and "Turn off" or "Turn on") end, function()
        if f.owner then return "That addon already does this. Turn it off there and this switch unlocks." end
    end)
    pane.state = UI.Text(pane, "GameFontNormal", "")
    pane.state:SetPoint("RIGHT", pane.switch, "LEFT", -8, 0)

    -- Everything under the header scrolls
    pane.scroll = CreateFrame("ScrollFrame", nil, pane, "UIPanelScrollFrameTemplate")
    pane.scroll:SetPoint("TOPLEFT", 0, -40)
    pane.scroll:SetPoint("BOTTOMRIGHT", -26, 44)
    pane.content = CreateFrame("Frame", nil, pane.scroll)
    pane.content:SetSize(400, 10)
    pane.scroll:SetScrollChild(pane.content)

    pane.desc = UI.Text(pane.content, "GameFontHighlightSmall", f.desc or "", UI.INK)
    pane.desc:SetJustifyH("LEFT")
    pane.desc:SetSpacing(2)

    pane.lock = CreateFrame("Frame", nil, pane.content)
    UI.Card(pane.lock, true)
    pane.lock:SetPicked(true)
    pane.lock.text = UI.Text(pane.lock, "GameFontHighlightSmall", "", UI.INK)
    pane.lock.text:SetPoint("TOPLEFT", 10, -8)
    pane.lock.text:SetJustifyH("LEFT")

    local groups, buttons, notes = optionGroups(f)
    pane.notes = {}
    for _, o in ipairs(notes) do
        local fs = UI.Text(pane.content, "GameFontHighlightSmall", "", UI.DIM)
        fs:SetJustifyH("LEFT")
        fs:SetSpacing(2)
        fs.o = o
        pane.notes[#pane.notes + 1] = fs
    end
    pane.sep = pane.content:CreateTexture(nil, "ARTWORK")
    pane.sep:SetHeight(1)
    pane.sep:SetColorTexture(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 0.3)
    pane.cards = {}
    for _, g in ipairs(groups) do pane.cards[#pane.cards + 1] = buildCard(pane, f, g) end

    -- The row of buttons at the bottom of the pane, Reset to defaults on the right
    pane.buttons = CreateFrame("Frame", nil, buttonBar)
    pane.buttons:SetAllPoints()
    pane.buttons:Hide()
    local bx = 0
    for _, o in ipairs(buttons) do
        local c = buildControl(pane.buttons, f, o)
        c:SetPoint("LEFT", bx, 0)
        bx = bx + c:GetWidth() + 8
        pane.controls[#pane.controls + 1] = c
    end
    if #groups > 0 then
        pane.reset = UI.Button(pane.buttons, "Reset to defaults", function() StaticPopup_Show("ENCORE_QOL_RESET_FEATURE", f.name, nil, f) end, 130)
        pane.reset:SetPoint("RIGHT", 0, 0)
    end
    pane.hasButtons = #buttons > 0 or #groups > 0

    function pane:Layout(width)
        self.width = width
        local cw = width - 26 -- the scroll bar sits in the gap on the right
        self.content:SetWidth(cw)
        local y = -2
        self.desc:ClearAllPoints()
        self.desc:SetPoint("TOPLEFT", 15, y)
        self.desc:SetWidth(cw - 30)
        y = y - math.max(14, self.desc:GetStringHeight() or 14) - 10
        if f.owner then
            self.lock.text:SetWidth(cw - 44)
            self.lock.text:SetText(("%s already does this, so Encore leaves it alone. Turn it off in %s to use Encore's.")
                :format(f.owner, f.owner))
            local h = (self.lock.text:GetStringHeight() or 12) + 16
            self.lock:ClearAllPoints()
            self.lock:SetPoint("TOPLEFT", 12, y)
            self.lock:SetSize(cw - 24, h)
            self.lock:Show()
            y = y - h - 10
        else
            self.lock:Hide()
        end
        for _, fs in ipairs(self.notes) do
            local text = noteText(f, fs.o)
            fs:SetText(text)
            fs:SetShown(text ~= "")
            if text ~= "" then
                fs:ClearAllPoints()
                fs:SetPoint("TOPLEFT", 15, y)
                fs:SetWidth(cw - 30)
                y = y - math.max(14, fs:GetStringHeight() or 14) - 6
            end
        end
        self.sep:ClearAllPoints()
        self.sep:SetPoint("TOPLEFT", 12, y)
        self.sep:SetPoint("TOPRIGHT", self.content, "TOPRIGHT", -12, y)
        y = y - 10
        -- Cards in columns: two side by side (more when wider, never more columns than cards); each card goes in
        -- the shorter column.
        local shown = {}
        self.visible = ""
        for _, card in ipairs(self.cards) do
            local on = groupShown(f, card.group)
            self.visible = self.visible .. (on and "1" or "0")
            card:SetShown(on)
            if on then shown[#shown + 1] = card end
        end
        local n = math.max(1, math.min(#shown, math.max(2, math.floor((cw - 16) / CARD_MIN))))
        local colW = math.floor((cw - 24 - (n - 1) * 10) / n)
        local colY = {}
        for k = 1, n do colY[k] = y end
        for _, card in ipairs(shown) do
            local k = 1
            for j = 2, n do if colY[j] > colY[k] then k = j end end
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", 12 + (k - 1) * (colW + 10), colY[k])
            card:Layout(colW)
            colY[k] = colY[k] - card.height - 10
        end
        local bottom = y
        for k = 1, n do bottom = math.min(bottom, colY[k]) end
        self.content:SetHeight(math.max(10, -bottom + 4))
    end

    function pane:Refresh()
        local on = f:Saved().on == true and not f.owner
        self.switch:SetOn(on)
        self.switch:SetLocked(f.owner ~= nil)
        local word, colour = statusWord(f)
        if f.owner then word = "Locked" end
        self.state:SetText(word)
        UI.Color(self.state, colour)
        for _, c in ipairs(self.controls) do
            if c.Refresh then c:Refresh() end
            lockControl(f, c)
        end
        if self.reset then self.reset:SetEnabled(f.owner == nil) end
    end

    -- True when a card appears or goes (e.g. Custom rules after picking Custom), or a note changes.
    function pane:NeedsLayout()
        local s = ""
        for _, card in ipairs(self.cards) do s = s .. (groupShown(f, card.group) and "1" or "0") end
        if s ~= self.visible then return true end
        for _, fs in ipairs(self.notes) do
            if noteText(f, fs.o) ~= (fs:GetText() or "") then return true end
        end
        return (f.owner ~= nil) ~= self.lock:IsShown()
    end

    -- Lights one setting row for a moment (Search all's "Show in").
    function pane:Flash(key)
        local row = key and self.rowByKey[key]
        if not row then return end
        row.flash:Show()
        if C_Timer then C_Timer.After(2.5, function() row.flash:Hide() end) end
        -- scroll it into view
        local top, rowTop = self.content:GetTop(), row.flash:GetTop()
        if top and rowTop and self.scroll.GetVerticalScrollRange then
            self.scroll:SetVerticalScroll(math.max(0, math.min(top - rowTop - 40, self.scroll:GetVerticalScrollRange() or 0)))
        end
    end
    return pane
end

---------------------------------------------------------------------------
-- List rows (the tree in a tab, and the side lists of Search all and the Overview): UI.NavRow headings with the
-- +/- box, entries indented 16 units with a guide line down from the heading, a count or a small switch on the right.
---------------------------------------------------------------------------
local function listRow(list, i)
    local r = list.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, list.child)
    UI.NavRow(r)
    r.rail = r:CreateTexture(nil, "BACKGROUND", nil, 3)
    r.rail:SetWidth(1)
    r.rail:SetPoint("TOP", r, "TOPLEFT", 11, 0)
    r.rail:SetPoint("BOTTOM", r, "BOTTOMLEFT", 11, 0)
    r.rail:SetColorTexture(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 0.28)
    r.right = UI.Text(r, "GameFontHighlightSmall", "", UI.DIM)
    r.right:SetPoint("RIGHT", -8, 0)
    r.switch = UI.Switch(r, function(self) if r.feature then Q:SetEnabled(r.feature.id, not self.on) end end)
    r.switch:SetScale(0.7)
    r.switch:SetPoint("RIGHT", -8 / 0.7, 0)
    r:SetScript("OnClick", function(self) if self.onClick then self.onClick(self) end end)
    list.rows[i] = r
    return r
end

-- items = { { head = true, text, open, key } | { text, right, selected, feature, onClick, dim } }
local function fillList(list, items)
    local y = 0
    for i, d in ipairs(items) do
        local r = listRow(list, i)
        local h = d.head and GROUP_ROW or (d.feature and TREE_ROW or (d.height or GROUP_ROW))
        r:SetHeight(h)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 2, -y)
        r:SetPoint("RIGHT", list.child, "RIGHT", -2, 0)
        UI.NavSet(r, { text = d.text, head = d.head, open = d.open, selected = d.selected, indent = d.head and 0 or 4, dim = d.dim, colour = d.colour })
        r.sel:ClearAllPoints()
        r.sel:SetPoint("TOPLEFT", d.head and 0 or 18, -1)
        r.sel:SetPoint("BOTTOMRIGHT", 0, 1)
        r.selBar:ClearAllPoints()
        r.selBar:SetPoint("TOPLEFT", d.head and 0 or 18, -1)
        r.selBar:SetPoint("BOTTOMLEFT", d.head and 0 or 18, 1)
        r.rail:SetShown(not d.head)
        r.feature = d.feature
        r.switch:SetShown(d.feature ~= nil)
        if d.feature then
            local f = d.feature
            r.switch:SetOn(f:Saved().on == true and not f.owner)
            r.switch:SetLocked(f.owner ~= nil)
            r.label:SetPoint("RIGHT", -44, 0)
            if not d.selected then UI.Color(r.label, f.status == "off" and UI.INK or { 1, 1, 1 }) end
        end
        r.right:SetText(d.right or "")
        if d.right then r.label:SetPoint("RIGHT", -40, 0) end
        r.onClick = d.onClick
        r:Show()
        y = y + h
    end
    for i = #items + 1, #list.rows do list.rows[i]:Hide() end
    list.child:SetHeight(math.max(10, y + 4))
end

-- A list pane: a well with a search box at the top and a scrolling list under it.
local function makeList(view, width, placeholder, onSearch)
    local well = UI.Well(view)
    well:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, PANE_TOP)
    well:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 12, PANE_BOTTOM)
    well:SetWidth(width)
    local list = { well = well, rows = {} }
    list.search = CreateFrame("EditBox", nil, well, "SearchBoxTemplate")
    list.search:SetSize(width - 22, 20)
    list.search:SetPoint("TOPLEFT", 14, -8)
    list.search:SetAutoFocus(false)
    if type(list.search.Instructions) == "table" then list.search.Instructions:SetText(placeholder or "Search") end
    list.search:HookScript("OnTextChanged", function(self) if onSearch then onSearch(strtrim(self:GetText() or "")) end end)
    list.scroll = CreateFrame("ScrollFrame", nil, well, "UIPanelScrollFrameTemplate")
    list.scroll:SetPoint("TOPLEFT", 4, -36)
    list.scroll:SetPoint("BOTTOMRIGHT", -24, 6)
    list.child = CreateFrame("Frame", nil, list.scroll)
    list.child:SetSize(width - 30, 10)
    list.scroll:SetScrollChild(list.child)
    return list
end

---------------------------------------------------------------------------
-- Result grid (Search all and the Overview): rows of one height side by side, sortable headers over each column.
-- grid:Set(rows, spec) with rows = { { icon, name, nameColour, sub, cells = { text, ... }, selected, onClick } } and
-- spec = { head = "Setting", cols = { { title, width, key } }, sort = { key, desc }, onSort = fn(key) }.
---------------------------------------------------------------------------
local function makeGrid(parent)
    local g = { rows = {}, heads = {} }
    g.frame = CreateFrame("Frame", nil, parent)
    g.scroll = CreateFrame("ScrollFrame", nil, g.frame, "UIPanelScrollFrameTemplate")
    g.scroll:SetPoint("TOPLEFT", 0, -22)
    g.scroll:SetPoint("BOTTOMRIGHT", -22, 0)
    g.child = CreateFrame("Frame", nil, g.scroll)
    g.child:SetSize(400, 10)
    g.scroll:SetScrollChild(g.child)
    g.line = g.frame:CreateTexture(nil, "ARTWORK")
    g.line:SetHeight(1)
    g.line:SetPoint("TOPLEFT", 0, -20)
    g.line:SetPoint("TOPRIGHT", -22, -20)
    g.line:SetColorTexture(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 0.3)

    local function head(i)
        local h = g.heads[i]
        if h then return h end
        h = CreateFrame("Button", nil, g.frame)
        h:SetHeight(18)
        h.text = UI.Text(h, "GameFontNormalSmall", "", UI.GOLD)
        h.text:SetPoint("LEFT", 4, 0)
        h.text:SetPoint("RIGHT", -2, 0)
        local hl = h:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 0.12)
        h:SetScript("OnClick", function(self) if g.spec and g.spec.onSort then g.spec.onSort(self.key) end end)
        g.heads[i] = h
        return h
    end

    local function row(i)
        local r = g.rows[i]
        if r then return r end
        r = CreateFrame("Button", nil, g.child)
        r:SetHeight(GRID_ROW - 2)
        r.bg = r:CreateTexture(nil, "BACKGROUND")
        r.bg:SetAllPoints()
        r.bg:SetColorTexture(1, 1, 1, 0.03)
        r.sel = r:CreateTexture(nil, "BACKGROUND", nil, 1)
        r.sel:SetAllPoints()
        if UI.look == "modern" then
            r.sel:SetColorTexture(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 0.16)
        else
            UI.Fade(r.sel, "VERTICAL", 0.38, 0.04, 0.02, 0.9, 0.62, 0.09, 0.05, 0.9)
        end
        r.edge = UI.Border(r, UI.COPPER, 0.7)
        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 0.9, 0.6, 0.07)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(36, 36)
        r.icon:SetPoint("LEFT", 6, 0)
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.iconEdge = CreateFrame("Frame", nil, r)
        r.iconEdge:SetAllPoints(r.icon)
        UI.Border(r.iconEdge, { 0, 0, 0 }, 1)
        r.name = UI.Text(r, "GameFontNormal", "")
        r.name:SetJustifyH("LEFT")
        r.name:SetMaxLines(2)
        r.sub = UI.Text(r, "GameFontHighlightSmall", "", UI.DIM)
        r.sub:SetJustifyH("LEFT")
        r.sub:SetWordWrap(false)
        r.cells = {}
        r:SetScript("OnClick", function(self) if self.onClick then self.onClick(self) end end)
        g.rows[i] = r
        return r
    end

    function g:Set(rows, spec)
        self.data, self.spec = rows, spec
        self:Layout()
    end

    function g:Layout()
        local rows, spec = self.data or {}, self.spec or { cols = {} }
        local width = math.max(200, (self.widthFn and self.widthFn() or self.frame:GetWidth() or 400) - 22)
        self.child:SetWidth(width)
        local n = math.max(1, math.min(4, math.floor(width / (spec.min or 260))))
        if n < 2 and width >= 400 then n = 2 end
        local colW = math.floor((width - (n - 1) * 8) / n)
        local cellsW = 0
        for _, c in ipairs(spec.cols) do cellsW = cellsW + c.width end
        -- headers: one set per column
        local hi = 0
        for k = 1, n do
            local x = (k - 1) * (colW + 8)
            local function arrow(key) return spec.sort and spec.sort.key == key and (spec.sort.desc and " ^" or " v") or "" end
            hi = hi + 1
            local h = head(hi)
            h.key = "name"
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", x, 0)
            h:SetWidth(colW - cellsW - 8)
            h.text:SetText((spec.head or "Name") .. arrow("name"))
            h.text:SetJustifyH("LEFT")
            h:Show()
            local cx = x + colW - cellsW - 4
            for _, c in ipairs(spec.cols) do
                hi = hi + 1
                local hc = head(hi)
                hc.key = c.key
                hc:ClearAllPoints()
                hc:SetPoint("TOPLEFT", cx, 0)
                hc:SetWidth(c.width)
                hc.text:SetText(c.title .. arrow(c.key))
                hc.text:SetJustifyH("CENTER")
                hc:Show()
                cx = cx + c.width
            end
        end
        for i = hi + 1, #self.heads do self.heads[i]:Hide() end
        for i, d in ipairs(rows) do
            local r = row(i)
            local k, line = (i - 1) % n, math.floor((i - 1) / n)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", k * (colW + 8), -(line * GRID_ROW) - 2)
            r:SetWidth(colW)
            r.icon:SetTexture(d.icon)
            r.sel:SetShown(d.selected == true)
            for _, t in ipairs(r.edge) do t:SetShown(d.selected == true) end
            r.name:ClearAllPoints()
            r.name:SetPoint("BOTTOMLEFT", r, "LEFT", 50, -1)
            r.name:SetWidth(colW - 56 - cellsW)
            r.name:SetText(d.name or "")
            UI.Color(r.name, d.nameColour or UI.INK)
            -- name above the line's middle when it fits one line, the sub line under it
            local twoLines = (r.name:GetStringHeight() or 12) > 16
            r.name:ClearAllPoints()
            if twoLines then
                r.name:SetPoint("TOPLEFT", 50, -4)
            else
                r.name:SetPoint("BOTTOMLEFT", r, "LEFT", 50, 1)
            end
            r.name:SetWidth(colW - 56 - cellsW)
            r.sub:ClearAllPoints()
            r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
            r.sub:SetWidth(colW - 56 - cellsW)
            r.sub:SetText(d.sub or "")
            local cx = colW - cellsW - 4
            for ci, c in ipairs(spec.cols) do
                local fs = r.cells[ci]
                if not fs then
                    fs = UI.Text(r, "GameFontHighlightSmall", "")
                    fs:SetJustifyH("CENTER")
                    fs:SetWordWrap(false)
                    r.cells[ci] = fs
                end
                fs:ClearAllPoints()
                fs:SetPoint("LEFT", cx, 0)
                fs:SetWidth(c.width)
                fs:SetText(d.cells and d.cells[ci] or "")
                UI.Color(fs, UI.INK)
                fs:Show()
                cx = cx + c.width
            end
            for ci = #spec.cols + 1, #r.cells do r.cells[ci]:Hide() end
            r.onClick = d.onClick
            r:Show()
        end
        for i = #rows + 1, #self.rows do self.rows[i]:Hide() end
        self.child:SetHeight(math.max(10, math.ceil(#rows / n) * GRID_ROW + 4))
    end
    return g
end

-- Sorts grid rows by name or by a column key; ties by name.
local function sortRows(rows, sort)
    table.sort(rows, function(a, b)
        local p, q = a.sort[sort.key] or "", b.sort[sort.key] or ""
        if p == q then return lower(a.name) < lower(b.name) end
        if sort.desc then return p > q end
        return p < q
    end)
end
local function toggleSort(sort, key)
    if sort.key == key then sort.desc = not sort.desc else sort.key, sort.desc = key, false end
end

---------------------------------------------------------------------------
-- Footer line
---------------------------------------------------------------------------
local function setStatus(text) if statusText then statusText:SetText(text or "") end end

---------------------------------------------------------------------------
-- A tab: the tree of sections and features, and the picked feature's pane
---------------------------------------------------------------------------
local function sectionsOf(tab)
    local list, seen = {}, {}
    for _, f in ipairs(Q.order) do
        if f.tab == tab and f.section and not seen[f.section] then
            seen[f.section] = true
            list[#list + 1] = f.section
        end
    end
    return list
end

local function featuresOf(tab)
    local list = {}
    for _, f in ipairs(Q.order) do if f.tab == tab then list[#list + 1] = f end end
    return list
end

local function matches(f, text)
    if text == "" then return true end
    local hay = lower(f.name) .. " " .. lower(f.desc) .. " " .. lower(f.section)
    for _, o in ipairs(f.options or {}) do hay = hay .. " " .. lower(o.name) end
    return hay:find(text, 1, true) ~= nil
end

local tabView = {}
local function pickedFeature(tab)
    local s = saved()
    local id = s.feat[tab]
    local f = id and Q.features[id]
    if f and f.tab == tab then return f end
    local first
    for _, x in ipairs(Q.order) do
        if x.tab == tab then
            first = first or x
            if x.status == "on" then return x end
        end
    end
    return first
end

local function paneFor(f)
    local p = panes[f.id]
    if not p then
        p = buildPane(f, tabView.holder, tabView.buttonBar)
        panes[f.id] = p
    end
    return p
end

local function layoutTab()
    local s = saved()
    local tab = s.tab
    local f = pickedFeature(tab)
    local text = lower(strtrim(tabView.list.search:GetText() or ""))
    local items = {}
    for _, section in ipairs(sectionsOf(tab)) do
        local key = tab .. "\001" .. section
        local list = {}
        for _, x in ipairs(Q.order) do
            if x.tab == tab and x.section == section and matches(x, text) then list[#list + 1] = x end
        end
        if #list > 0 then
            local open = text ~= "" or not s.closed[key]
            items[#items + 1] = { head = true, text = section, open = open, onClick = function()
                s.closed[key] = not s.closed[key] or nil
                layoutTab()
            end }
            if open then
                for _, x in ipairs(list) do
                    items[#items + 1] = { text = x.name, feature = x, selected = x == f, onClick = function()
                        s.feat[tab] = x.id
                        layoutTab()
                    end }
                end
            end
        end
    end
    fillList(tabView.list, items)

    for id, p in pairs(panes) do
        if not f or id ~= f.id then p:Hide(); p.buttons:Hide() end
    end
    if not f then setStatus("") return end
    local p = paneFor(f)
    local width = math.floor((frame:GetWidth() or DEFAULT_W) - (12 + LIST_W + 6) - 12) -- the pane's width
    p:Refresh()
    p:Layout(width)
    p:Show()
    p.buttons:Show()
    tabView.buttonLine:SetShown(p.hasButtons)
    local word = f.status == "on" and "on" or f.owner and ("run by " .. f.owner) or f.status == "error" and "error" or "off"
    setStatus(("%s: %s. Hover a setting for what it does."):format(f.name, word))
end

local function buildTabView()
    local v = CreateFrame("Frame", nil, frame)
    v:SetAllPoints()
    tabView.frame = v
    tabView.list = makeList(v, LIST_W, "Search", function() if v:IsShown() then layoutTab() end end)
    local well = UI.Well(v)
    well:SetPoint("TOPLEFT", frame, "TOPLEFT", 12 + LIST_W + 6, PANE_TOP)
    well:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, PANE_BOTTOM)
    tabView.holder = CreateFrame("Frame", nil, well)
    tabView.holder:SetAllPoints()
    tabView.buttonBar = CreateFrame("Frame", nil, well)
    tabView.buttonBar:SetPoint("BOTTOMLEFT", 12, 10)
    tabView.buttonBar:SetPoint("BOTTOMRIGHT", -12, 10)
    tabView.buttonBar:SetHeight(24)
    tabView.buttonBar:SetFrameLevel((well:GetFrameLevel() or 1) + 10)
    tabView.buttonLine = well:CreateTexture(nil, "ARTWORK")
    tabView.buttonLine:SetHeight(1)
    tabView.buttonLine:SetPoint("BOTTOMLEFT", 12, 42)
    tabView.buttonLine:SetPoint("BOTTOMRIGHT", -12, 42)
    tabView.buttonLine:SetColorTexture(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 0.3)
    v.Layout = layoutTab
    return v
end

---------------------------------------------------------------------------
-- Search all: features and single settings in every tab, a detail pane for the picked one
---------------------------------------------------------------------------
local searchView = { sort = { key = "name", desc = false } }
local LOOK_IN = { { "all", "Everything" }, { "features", "Features" }, { "settings", "Settings" } }

local function searchResults(text)
    local feats, sets = {}, {}
    if text == "" then return feats, sets end
    for _, f in ipairs(Q.order) do
        local where = (TAB_NAME[f.tab] or f.tab) .. "  ›  " .. (f.section or "")
        local hay = lower(f.name) .. " " .. lower(f.desc) .. " " .. lower(f.section) .. " " .. lower(TAB_NAME[f.tab])
        if hay:find(text, 1, true) then
            feats[#feats + 1] = { f = f, name = f.name, sub = where, feature = true }
        end
        for _, o in ipairs(f.options or {}) do
            if isSetting(o) and o.name and (lower(o.name):find(text, 1, true) or lower(o.tip):find(text, 1, true)) then
                sets[#sets + 1] = { f = f, o = o, name = o.name, sub = f.name }
            end
        end
    end
    return feats, sets
end

local function detailControl(f, o)
    searchView.controls = searchView.controls or {}
    local key = f.id .. "\001" .. (o.key or "")
    local c = searchView.controls[key]
    if not c then
        c = buildControl(searchView.card, f, o)
        searchView.controls[key] = c
    end
    return c
end

local function showDetail(r)
    local d = searchView.detail
    for _, c in pairs(searchView.controls or {}) do c:Hide() end
    if not r then d.content:Hide() d.empty:Show() return end
    d.empty:Hide()
    d.content:Show()
    local f, o = r.f, r.o
    d.icon:SetTexture(TAB_ICON[f.tab] or Q.ICON)
    d.title:SetText(r.name)
    d.path:SetText((TAB_NAME[f.tab] or f.tab) .. "  ›  " .. (f.section or "") .. "  ›  " .. f.name)
    local card = searchView.card
    card.title:SetText(f.name:upper())
    card.switch:SetOn(f:Saved().on == true and not f.owner)
    card.switch:SetLocked(f.owner ~= nil)
    card.switch.feature = f
    local y = -(28 + ROW)
    if o then
        card.label:Show()
        card.hint:Hide()
        local c = detailControl(f, o)
        c:ClearAllPoints()
        if o.kind == "check" then
            card.label:Hide()
            c:SetPoint("LEFT", card, "TOPLEFT", 7, -(28 + ROW / 2))
            c.label:SetWidth(DETAIL_W - 80)
        else
            card.label:SetText(o.name or "")
            local w = DETAIL_W - 24 - 150 - 10
            if not c.fixed then if c.Resize then c:Resize(w) else c:SetWidth(w) end end
            c:SetPoint("LEFT", card, "TOPLEFT", 150, -(28 + ROW / 2))
        end
        if c.Refresh then c:Refresh() end
        lockControl(f, c)
        c:Show()
    else
        card.label:Hide()
        card.hint:Show()
        card.hint:SetText(f.owner and (f.owner .. " already does this.") or "Turn it on with the switch above.")
    end
    card:SetHeight(-y + 2)
    local ty = -(74 + 30 + ROW + 12)
    d.tip:ClearAllPoints()
    d.tip:SetPoint("TOPLEFT", 14, ty)
    d.tip:SetWidth(DETAIL_W - 28)
    d.tip:SetText(o and o.tip or "")
    if o and o.tip then ty = ty - (d.tip:GetStringHeight() or 12) - 10 end
    d.desc:ClearAllPoints()
    d.desc:SetPoint("TOPLEFT", 14, ty)
    d.desc:SetWidth(DETAIL_W - 28)
    d.desc:SetText(f.desc or "")
    ty = ty - (d.desc:GetStringHeight() or 12) - 14
    d.go:ClearAllPoints()
    d.go:SetPoint("TOPLEFT", 12, ty)
    d.go:SetPoint("RIGHT", -12, 0)
    d.go:SetText(("Show in %s: %s"):format(TAB_NAME[f.tab] or f.tab, f.name))
    d.go:SetScript("OnClick", function() Q:ShowFeature(f, o and o.key) end)
end

local function rememberSearch(text)
    if #text < 3 then return end
    local token = searchView.typed
    if not C_Timer then return end
    C_Timer.After(2, function()
        if token ~= searchView.typed then return end
        local s = saved()
        local list = { text }
        for _, old in ipairs(s.recent or {}) do
            if old:lower() ~= text:lower() and #list < 6 then list[#list + 1] = old end
        end
        s.recent = list
        if searchView.frame:IsShown() and text == (searchView.text or "") then searchView.frame.Layout() end
    end)
end

local function layoutSearch()
    local s = saved()
    local text = lower(searchView.text or "")
    local feats, sets = searchResults(text)
    local lookIn = s.lookIn or "all"
    local items = { { head = true, text = "Look in", open = true } }
    local counts = { all = #feats + #sets, features = #feats, settings = #sets }
    for _, l in ipairs(LOOK_IN) do
        items[#items + 1] = { text = l[2], right = text ~= "" and tostring(counts[l[1]]) or nil, selected = lookIn == l[1], onClick = function()
            s.lookIn = l[1]
            searchView.pick = nil
            layoutSearch()
        end }
    end
    if s.recent and #s.recent > 0 then
        items[#items + 1] = { head = true, text = "Recent searches", open = true }
        for _, r in ipairs(s.recent) do
            items[#items + 1] = { text = r, colour = UI.DIM, height = 20, onClick = function() searchView.list.search:SetText(r) end }
        end
    end
    fillList(searchView.list, items)

    local rows = {}
    if lookIn ~= "settings" then for _, r in ipairs(feats) do rows[#rows + 1] = r end end
    if lookIn ~= "features" then for _, r in ipairs(sets) do rows[#rows + 1] = r end end
    for _, r in ipairs(rows) do r.sort = { name = lower(r.name), status = statusWord(r.f) } end
    sortRows(rows, searchView.sort)
    local main = searchView.main
    if text == "" then
        main.heading:SetText("Search all")
        main.sub:SetText("Type in the box to find a feature or a single setting in any tab.")
        main.count:SetText("")
    else
        main.heading:SetText(("%d results for \"%s\""):format(#rows, searchView.text))
        main.sub:SetText("Features and settings in every tab")
        main.count:SetText(("Results (%d)"):format(#rows))
    end
    local pick = searchView.pick
    if not pick or not rows[pick] then pick = #rows > 0 and 1 or nil end
    searchView.pick = pick
    local data = {}
    for i, r in ipairs(rows) do
        data[i] = {
            icon = TAB_ICON[r.f.tab] or Q.ICON, name = r.name, nameColour = r.feature and UI.GOLD or { 1, 1, 1 },
            sub = r.sub, cells = { statusLabel(r.f) }, selected = i == pick,
            onClick = function() searchView.pick = i layoutSearch() end,
        }
    end
    searchView.grid.frame:SetShown(text ~= "")
    searchView.grid:Set(data, { head = "Setting", cols = { { title = "Status", width = 70, key = "status" } }, sort = searchView.sort, min = 260,
        onSort = function(key) toggleSort(searchView.sort, key) layoutSearch() end })
    showDetail(pick and rows[pick] or nil)
    if text == "" then
        setStatus("Search every feature and setting.")
    else
        setStatus(("%d results. Change a setting here, or open its feature."):format(#rows))
    end
end

local function buildSearchView()
    local v = CreateFrame("Frame", nil, frame)
    v:SetAllPoints()
    searchView.frame = v
    searchView.list = makeList(v, SEARCH_LIST_W, "Search everything", function(text)
        searchView.text = text
        searchView.typed = (searchView.typed or 0) + 1
        searchView.pick = nil
        if v:IsShown() then layoutSearch() end
        rememberSearch(text)
    end)
    local left = 12 + SEARCH_LIST_W + 6
    local main = UI.Well(v)
    main:SetPoint("TOPLEFT", frame, "TOPLEFT", left, PANE_TOP)
    main:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -(12 + DETAIL_W + 6), PANE_BOTTOM)
    searchView.main = main
    main.heading = UI.Text(main, "GameFontNormalLarge", "", UI.GOLD)
    main.heading:SetPoint("TOPLEFT", 12, -10)
    main.sub = UI.Text(main, "GameFontHighlightSmall", "", UI.DIM)
    main.sub:SetPoint("TOPLEFT", 12, -32)
    main.count = UI.Text(main, "GameFontNormal", "", UI.GOLD)
    main.count:SetPoint("TOPLEFT", 12, -56)
    searchView.grid = makeGrid(main)
    searchView.grid.frame:SetPoint("TOPLEFT", 6, -78)
    searchView.grid.frame:SetPoint("BOTTOMRIGHT", -6, 6)
    searchView.grid.widthFn = function() return frame:GetWidth() - left - (12 + DETAIL_W + 6) - 12 end

    -- the detail pane, only in Search all
    local d = UI.Well(v)
    d:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -12, PANE_TOP)
    d:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, PANE_BOTTOM)
    d:SetWidth(DETAIL_W)
    searchView.detail = d
    d.empty = UI.Text(d, "GameFontHighlightSmall", "Pick a result to see it here.", UI.DIM)
    d.empty:SetPoint("TOPLEFT", 14, -14)
    d.content = CreateFrame("Frame", nil, d)
    d.content:SetAllPoints()
    d.icon = d.content:CreateTexture(nil, "ARTWORK")
    d.icon:SetSize(40, 40)
    d.icon:SetPoint("TOPLEFT", 14, -14)
    d.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local iconEdge = CreateFrame("Frame", nil, d.content)
    iconEdge:SetAllPoints(d.icon)
    UI.Border(iconEdge, { 0, 0, 0 }, 1)
    d.title = UI.Text(d.content, "GameFontNormalLarge", "", { 1, 1, 1 })
    d.title:SetPoint("TOPLEFT", 64, -14)
    d.title:SetPoint("RIGHT", -10, 0)
    d.title:SetJustifyH("LEFT")
    d.title:SetWordWrap(false)
    d.path = UI.Text(d.content, "GameFontHighlightSmall", "", UI.DIM)
    d.path:SetPoint("TOPLEFT", 64, -38)
    d.path:SetPoint("RIGHT", -10, 0)
    d.path:SetJustifyH("LEFT")
    local card = CreateFrame("Frame", nil, d.content)
    UI.Card(card)
    card:SetPoint("TOPLEFT", 12, -74)
    card:SetPoint("RIGHT", -12, 0)
    card:SetHeight(30 + ROW)
    card.title = UI.Text(card, "GameFontNormalSmall", "", UI.COPPER)
    card.title:SetPoint("TOPLEFT", 10, -8)
    card.title:SetPoint("RIGHT", -44, 0)
    card.title:SetJustifyH("LEFT")
    card.title:SetWordWrap(false)
    card.switch = UI.Switch(card, function(self) if self.feature then Q:SetEnabled(self.feature.id, not self.on) end end)
    card.switch:SetScale(0.7)
    card.switch:SetPoint("TOPRIGHT", -10 / 0.7, -5 / 0.7)
    card.label = UI.Text(card, "GameFontHighlight", "", UI.INK)
    card.label:SetPoint("LEFT", card, "TOPLEFT", 10, -(28 + ROW / 2))
    card.label:SetWidth(136)
    card.label:SetJustifyH("LEFT")
    card.label:SetWordWrap(false)
    card.hint = UI.Text(card, "GameFontHighlightSmall", "", UI.DIM)
    card.hint:SetPoint("LEFT", card, "TOPLEFT", 10, -(28 + ROW / 2))
    searchView.card = card
    d.tip = UI.Text(d.content, "GameFontHighlightSmall", "", UI.DIM)
    d.tip:SetJustifyH("LEFT")
    d.tip:SetSpacing(2)
    d.desc = UI.Text(d.content, "GameFontHighlightSmall", "", UI.INK)
    d.desc:SetJustifyH("LEFT")
    d.desc:SetSpacing(2)
    d.go = UI.Button(d.content, "", nil, DETAIL_W - 24, "on")
    d.go:SetHeight(26)
    local hint = UI.Text(d.content, "GameFontHighlightSmall", "Show in... opens the tab and the feature, with this setting lit up.", UI.DIM)
    hint:SetPoint("BOTTOMLEFT", 12, 10)
    hint:SetPoint("RIGHT", -12, 0)
    hint:SetJustifyH("LEFT")
    v.Layout = layoutSearch
    return v
end

---------------------------------------------------------------------------
-- Overview: counts per tab, then every feature that is on or run by another addon, sortable
---------------------------------------------------------------------------
local ovView = { sort = { key = "name", desc = false } }
local SHOW = { { "active", "On or locked" }, { "off", "Off" }, { "all", "All features" } }

local function layoutOverview()
    local s = saved()
    local show = s.ovShow or "active"
    local text = lower(strtrim(ovView.list.search:GetText() or ""))
    local all, on, locked, off = #Q.order, 0, 0, 0
    for _, f in ipairs(Q.order) do
        if f.status == "on" then on = on + 1 elseif f.status == "off" then off = off + 1 else locked = locked + 1 end
    end
    local counts = { active = all - off, off = off, all = all }
    local items = { { head = true, text = "Show", open = true } }
    for _, x in ipairs(SHOW) do
        items[#items + 1] = { text = x[2], right = tostring(counts[x[1]]), selected = show == x[1], onClick = function()
            s.ovShow = x[1]
            layoutOverview()
        end }
    end
    items[#items + 1] = { head = true, text = "Tabs", open = true }
    for _, t in ipairs(Q.TABS) do
        local list = featuresOf(t.id)
        if t.id ~= "overview" and #list > 0 then
            local n = 0
            for _, f in ipairs(list) do if f.status == "on" then n = n + 1 end end
            items[#items + 1] = { text = t.name, right = n .. " / " .. #list, onClick = function() Q:ShowTab(t.id) end }
        end
    end
    fillList(ovView.list, items)

    local main = ovView.main
    main.summary:SetText(("%d features  ·  %d on in Encore  ·  %d run by another addon, so their switches stay locked"):format(all, on, locked))
    main.allOff:SetEnabled(on > 0)
    local rows = {}
    for _, f in ipairs(Q.order) do
        local want = show == "all" or (show == "off") == (f.status == "off")
        if want and matches(f, text) then
            local addon = f.owner or (f.status == "off" and "" or "Encore")
            rows[#rows + 1] = {
                f = f, name = f.name, sort = { name = lower(f.name), addon = lower(addon), status = statusWord(f) },
                icon = TAB_ICON[f.tab] or Q.ICON, sub = (TAB_NAME[f.tab] or f.tab) .. "  ›  " .. (f.section or ""),
                cells = { addon, statusLabel(f) }, nameColour = UI.INK,
                onClick = function() Q:ShowFeature(f) end,
            }
        end
    end
    sortRows(rows, ovView.sort)
    ovView.grid:Set(rows, { head = "Feature", cols = { { title = "Addon", width = 90, key = "addon" }, { title = "Status", width = 70, key = "status" } },
        sort = ovView.sort, min = 300, onSort = function(key) toggleSort(ovView.sort, key) layoutOverview() end })
    main.empty:SetShown(#rows == 0)
    main.empty:SetText(show == "active" and "Nothing is on yet. Open a tab on the left and turn a feature on." or "No features here.")
    setStatus("Click a feature to open it in its tab.")
end

local function buildOverview()
    local v = CreateFrame("Frame", nil, frame)
    v:SetAllPoints()
    ovView.frame = v
    ovView.list = makeList(v, LIST_W, "Search features", function() if v:IsShown() then layoutOverview() end end)
    local main = UI.Well(v)
    main:SetPoint("TOPLEFT", frame, "TOPLEFT", 12 + LIST_W + 6, PANE_TOP)
    main:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, PANE_BOTTOM)
    ovView.main = main
    main.title = main:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    UI.TitleFont(main.title, 20)
    main.title:SetPoint("TOPLEFT", 14, -12)
    main.title:SetText("Encore-QoL")
    main.summary = UI.Text(main, "GameFontHighlightSmall", "", UI.DIM)
    main.summary:SetPoint("TOPLEFT", 15, -40)
    main.allOff = UI.Button(main, "Turn all off", function() StaticPopup_Show("ENCORE_QOL_ALL_OFF") end, 100)
    main.allOff:SetPoint("TOPRIGHT", -12, -14)
    ovView.grid = makeGrid(main)
    ovView.grid.frame:SetPoint("TOPLEFT", 6, -66)
    ovView.grid.frame:SetPoint("BOTTOMRIGHT", -6, 6)
    ovView.grid.widthFn = function() return frame:GetWidth() - (12 + LIST_W + 6) - 12 - 12 end
    main.empty = UI.Text(main, "GameFontHighlight", "", UI.DIM)
    main.empty:SetPoint("TOPLEFT", 14, -96)
    v.Layout = layoutOverview
    return v
end

---------------------------------------------------------------------------
-- Side tabs and views
---------------------------------------------------------------------------
local function tabHasFeatures(key)
    if key == "search" or key == "overview" then return true end
    return #sectionsOf(key) > 0
end

-- Places the side tabs; a tab without features (PvP when Encore-PvP isn't installed) isn't shown.
local function layoutSideTabs()
    local y = 76
    local cur = saved().tab
    for _, b in ipairs(sideButtons) do
        local shown = tabHasFeatures(b.key)
        b:SetShown(shown)
        if shown then
            b:ClearAllPoints()
            b:SetPoint("TOPRIGHT", frame, "TOPLEFT", 2, -y)
            b:SetOn(b.key == cur)
            y = y + 54 + (b.gap and 14 or 0)
        end
    end
end

local function currentView()
    local key = saved().tab
    if key == "search" then return views.search end
    if key == "overview" then return views.overview end
    return views.tab
end

local function layoutAll()
    needsLayout = false
    if not frame then return end
    local s = saved()
    if not tabHasFeatures(s.tab) then s.tab = "overview" end
    local cur = currentView()
    for _, v in pairs(views) do v:SetShown(v == cur) end
    layoutSideTabs()
    local name = s.tab == "search" and "Search all" or s.tab == "overview" and "Overview" or TAB_NAME[s.tab] or ""
    frame.title:SetText("Encore-QoL  ·  " .. name)
    if cur == views.tab then
        local box = tabView.list.search
        if type(box.Instructions) == "table" then box.Instructions:SetText("Search " .. name) end
    end
    cur.Layout()
end

local function selectTab(key)
    local s = saved()
    if s.tab ~= key and views.tab and key ~= "search" and key ~= "overview" then
        tabView.list.search:SetText("")
        tabView.list.scroll:SetVerticalScroll(0)
    end
    s.tab = key
    layoutAll()
end

---------------------------------------------------------------------------
-- Public calls (other modules and older callers)
---------------------------------------------------------------------------
function Q:RefreshWindow(full)
    if not (frame and frame:IsShown()) then return end
    if full or saved().tab == "search" or saved().tab == "overview" then return layoutAll() end
    -- A setting changed in a tab: the tree's switches, the pane's values; a full layout only when cards come or go.
    local f = pickedFeature(saved().tab)
    local p = f and panes[f.id]
    if p and p:IsShown() and not p:NeedsLayout() then
        p:Refresh()
        for _, r in ipairs(tabView.list.rows) do
            if r:IsShown() and r.feature then
                r.switch:SetOn(r.feature:Saved().on == true and not r.feature.owner)
                r.switch:SetLocked(r.feature.owner ~= nil)
            end
        end
        return
    end
    layoutAll()
end

-- Opens the tab that holds this feature, with the feature picked; key lights up one of its settings.
function Q:ShowFeature(f, key)
    if type(f) == "string" then f = self.features[f] end
    if not f then return end
    local s = saved()
    s.feat[f.tab] = f.id
    if f.section then s.closed[f.tab .. "\001" .. f.section] = nil end
    if not frame then self:ToggleWindow() else frame:Show() end
    if not frame then return end
    selectTab(f.tab)
    local p = panes[f.id]
    if p and key then
        p.scroll:SetVerticalScroll(0)
        p:Flash(key)
    end
end

-- Opens a tab at one of its sections (the first feature of that section), or the Overview / Search all.
function Q:ShowPage(tab, section)
    local s = saved()
    if tab ~= "overview" and tab ~= "search" and section then
        local cur = Q.features[s.feat[tab] or ""]
        if not (cur and cur.tab == tab and cur.section == section) then
            for _, f in ipairs(Q.order) do
                if f.tab == tab and f.section == section then s.feat[tab] = f.id break end
            end
        end
        s.closed[tab .. "\001" .. section] = nil
    end
    if not frame then self:ToggleWindow() else frame:Show() end
    if frame then selectTab(tab) end
end

function Q:ShowTab(id) self:ShowPage(id) end

---------------------------------------------------------------------------
-- Frame
---------------------------------------------------------------------------
local function create()
    local s = saved()
    if type(s.feat) ~= "table" then s.feat = {} end
    if type(s.closed) ~= "table" then s.closed = {} end
    if not s.tab or (s.tab ~= "overview" and s.tab ~= "search" and not TAB_NAME[s.tab]) then s.tab = "overview" end
    s.section, s.open, s.w, s.h = nil, nil, nil, nil -- the old window's saved layout

    frame = CreateFrame("Frame", "EncoreQoLFrame", UIParent, "PortraitFrameTemplate")
    frame:Hide()
    tinsert(UISpecialFrames, "EncoreQoLFrame")
    local size = type(s.size) == "table" and s.size or {}
    frame:SetSize(math.max(MIN_W, tonumber(size[1]) or DEFAULT_W), math.max(MIN_H, tonumber(size[2]) or DEFAULT_H))
    if frame.SetDontSavePosition then frame:SetDontSavePosition(true) end
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:SetResizable(true)
    if frame.SetResizeBounds then
        frame:SetResizeBounds(MIN_W, MIN_H)
    elseif frame.SetMinResize then
        frame:SetMinResize(MIN_W, MIN_H)
    end
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    local function savePosition()
        local p, _, rp, x, y = frame:GetPoint(1)
        saved().point = { p, rp, x, y }
    end
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        savePosition()
    end)
    local p = s.point
    if type(p) == "table" and p[1] then frame:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else frame:SetPoint("CENTER") end
    if frame.CloseButton then frame.CloseButton:SetScript("OnClick", function() frame:Hide() end) end
    -- The shared Encore frame with the Encore-QoL icon (EncoreEssentials/UI/Kit.lua); 1100 x 680 carries the mark
    UI.Skin(frame, Q.ICON)
    -- The panes start under the title bar; the Encore and Blizzlike frames also leave room for the portrait.
    PANE_TOP = UI.IsSoft() and -34 or -62

    -- Side tabs down the outside of the left edge, named on hover
    for _, t in ipairs(SIDE) do
        local b = UI.SideTab(frame, t.icon, t.name, function() selectTab(t.key) end, "LEFT")
        b.key, b.gap = t.key, t.gap
        if t.coords then b.icon:SetTexCoord(unpack(t.coords)) end
        sideButtons[#sideButtons + 1] = b
    end

    views.tab = buildTabView()
    views.search = buildSearchView()
    views.overview = buildOverview()

    statusText = UI.Text(frame, "GameFontHighlightSmall", "", UI.DIM)
    statusText:SetPoint("BOTTOMLEFT", 16, 12)
    statusText:SetPoint("RIGHT", frame, "BOTTOMRIGHT", -140, 0)
    statusText:SetJustifyH("LEFT")
    statusText:SetWordWrap(false)
    local version = UI.Text(frame, "GameFontHighlightSmall", "v" .. Q.version .. "  ·  /eqol", UI.DIM)
    version:SetPoint("BOTTOMRIGHT", -26, 12)

    -- Resize grip, bottom right. Sized by hand from the cursor, as Encore-DB does: the client's StartSizing() snaps
    -- some frames straight to their maximum size.
    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -5, 5)
    grip:SetFrameLevel((frame:GetFrameLevel() or 1) + 40)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    local sizing
    local function stopSizing()
        if not sizing then return end
        sizing = nil
        grip:SetScript("OnUpdate", nil)
        saved().size = { math.floor(frame:GetWidth() + 0.5), math.floor(frame:GetHeight() + 0.5) }
        savePosition()
        layoutAll()
    end
    local function cursor()
        local x, y = GetCursorPosition()
        local sc = frame:GetEffectiveScale()
        return x / sc, y / sc
    end
    grip:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" then return end
        local left, top = frame:GetLeft(), frame:GetTop()
        if not left or not top then return end
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
        local ratio = UIParent:GetEffectiveScale() / frame:GetEffectiveScale()
        local cx, cy = cursor()
        sizing = {
            x = cx, y = cy, w = frame:GetWidth(), h = frame:GetHeight(),
            maxW = math.max(MIN_W, UIParent:GetWidth() * ratio - left),
            maxH = math.max(MIN_H, top),
        }
        grip:SetScript("OnUpdate", function()
            if not IsMouseButtonDown("LeftButton") then return stopSizing() end
            local x, y = cursor()
            frame:SetSize(math.min(sizing.maxW, math.max(MIN_W, sizing.w + (x - sizing.x))),
                math.min(sizing.maxH, math.max(MIN_H, sizing.h + (sizing.y - y))))
        end)
    end)
    grip:SetScript("OnMouseUp", stopSizing)
    grip:SetScript("OnHide", stopSizing)
    W.Tooltip(grip, "Resize", "Drag to make the window bigger or smaller.")

    -- Lay out again while resizing, at most once a frame.
    frame:SetScript("OnSizeChanged", function() needsLayout = true end)
    frame:SetScript("OnUpdate", function()
        if needsLayout then
            layoutAll()
        end
    end)
    frame:SetScript("OnShow", function()
        Q:Recheck()
        layoutAll()
    end)
    Q.callbacks[#Q.callbacks + 1] = function() Q:RefreshWindow() end
end

function Q:ToggleWindow()
    if not self.ready then return end
    if not frame then create() end
    frame:SetShown(not frame:IsShown())
end

-- Self-test (SelfTest.lua): builds the window and every feature's settings pane without showing them.
-- Returns { [feature id or "window"] = error } and how many panes were built.
function Q:SelfTestWindow()
    local errors, built = {}, 0
    if not frame then
        local ok, err = pcall(create)
        if not ok then errors.window = err return errors, 0 end
    end
    for _, f in ipairs(Q.order) do
        local ok, err = pcall(function()
            local p = paneFor(f)
            p:Refresh()
            p:Layout(700)
            p:Hide()
            p.buttons:Hide()
        end)
        if ok then built = built + 1 else errors[f.id] = err end
    end
    for _, name in ipairs({ "overview", "search" }) do
        local ok, err = pcall(views[name].Layout)
        if not ok then errors[name] = err end
    end
    return errors, built
end

-- Options > AddOns > Encore Essentials > Encore-QoL: a short page that opens the window.
local Encore = _G.EncoreEssentials
if Encore and Encore.AddOptionsPage then
    Q.optionsCategory = Encore:AddOptionsPage("Encore-QoL", {
        { kind = "header", text = "Encore-QoL" },
        { kind = "button", text = "Open Encore-QoL", tooltip = "All Encore-QoL features are in their own window. /eqol opens it too.",
            onClick = function()
                HideUIPanel(SettingsPanel)
                Q:ToggleWindow()
            end },
    })
end
