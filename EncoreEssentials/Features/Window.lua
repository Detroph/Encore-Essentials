-- Settings window for the shared feature engine: Encore-PvP (PvP tab) and Encore-Professions (Professions tab:
-- one-button fishing, Train all), in the Encore-DB style (redesign approved by Det 2026-12-01).
-- 1100 x 680 by default (drag the corner to resize). Square icon tabs down the outside of the left edge, one per
-- tab. A tab shows a tree of its sections and features on the left (each feature with a small
-- switch), and the picked feature on the right: its name, a big switch and what it does, then its settings in cards,
-- two side by side (more when the window is wider), every row the same height. A feature's buttons sit in one row at
-- the bottom, Reset to defaults on the right. Everything is built from the feature list, so new features show up here.
-- Every piece comes from the shared Encore UI kit (EncoreEssentials/UI/Kit.lua) and follows the Look setting.
local Q = _G.EncoreQoL
local W = Q.W
local UI = _G.EncoreEssentials.UI

local DEFAULT_W, DEFAULT_H = 1100, 680
local MIN_W, MIN_H = 1000, 560
local LIST_W = 250          -- the tree list in a tab
local ROW = 30              -- one setting row in a card
local TREE_ROW = 26         -- one feature row in the tree
local GROUP_ROW = 22        -- a heading or plain entry in a list
local CARD_MIN = 380        -- a card column is at least this wide (but there are always two, unless one card)
local PANE_TOP, PANE_BOTTOM = -62, 34 -- PANE_TOP sits under the medallion in the Soft look, set in create()
local ICONS = "Interface\\Icons\\"

-- Side tabs, top to bottom.
local SIDE = {
    { key = "pvp", icon = ICONS .. "INV_BannerPVP_02" },
    { key = "professions", icon = ICONS .. "Trade_Fishing" },
}
local TAB_NAME = {}
for _, t in ipairs(Q.TABS) do TAB_NAME[t.id] = t.name end
for _, t in ipairs(SIDE) do t.name = TAB_NAME[t.key] or t.key end

local frame, statusText
local views, sideButtons = {}, {}
local panes = {}        -- feature id -> its settings pane (built once)
local needsLayout = false

-- The window's saved state. feat and closed exist from the start: ShowPage can run before the window is built
-- (Fishing on the Encore window's Professions tile opened it with a fresh saved table and hit a nil s.feat).
local function saved()
    local s = Q.db.window
    if type(s.feat) ~= "table" then s.feat = {} end
    if type(s.closed) ~= "table" then s.closed = {} end
    return s
end

local function lower(s) return (type(s) == "string" and s or ""):lower() end

---------------------------------------------------------------------------
-- Status of a feature, as text and colour
---------------------------------------------------------------------------
local function statusWord(f)
    if f.status == "on" then return "On", UI.GREEN end
    if f.status == "locked" then return "In " .. (f.owner or "another addon"), UI.GOLD end
    if f.status == "error" then return "Error", { 1, 0.35, 0.30 } end
    return "Off", UI.DIM
end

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
local function isSetting(o) return o.kind == "check" or o.kind == "slider" or o.kind == "choice" end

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
    text = "Turn off every feature that Encore runs now?",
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
            card.rows[#card.rows + 1] = row
            pane.controls[#pane.controls + 1] = c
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
                local w = math.max(80, math.min(c.maxW or 220, ctrlW))
                if c.Resize then c:Resize(w) else c:SetWidth(w) end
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
    pane.controls = {}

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
    return pane
end

---------------------------------------------------------------------------
-- List rows (the tree in a tab): UI.NavRow headings with the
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
-- Side tabs and views
---------------------------------------------------------------------------
local function tabHasFeatures(key)
    return #sectionsOf(key) > 0
end

-- The open tab, or the first one with features when it has none (or an old saved "overview"/"search").
local function openTab()
    local s = saved()
    if not tabHasFeatures(s.tab) then
        for _, t in ipairs(SIDE) do
            if tabHasFeatures(t.key) then s.tab = t.key break end
        end
    end
    return s.tab
end

-- Places the side tabs; a tab without features (PvP when Encore-PvP isn't installed, Professions when
-- Encore-Professions isn't) isn't shown.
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
            y = y + 54
        end
    end
end

local function layoutAll()
    needsLayout = false
    if not frame then return end
    local name = TAB_NAME[openTab()] or ""
    layoutSideTabs()
    -- Title, portrait and slash command of the module whose tab is open (or of the only module loaded).
    frame.title:SetText(Q.Name() .. "  ·  " .. name)
    local icon = Q.Icon()
    if frame.titleIcon then frame.titleIcon:SetTexture(icon) end
    local portrait = frame.GetPortrait and frame:GetPortrait() or frame.portrait
    if portrait and portrait.SetTexture then portrait:SetTexture(icon) end
    if frame.versionText then frame.versionText:SetText("v" .. tostring(Q.version):gsub("^[vV]", "") .. "  ·  " .. Q.Slash()) end
    local box = tabView.list.search
    if type(box.Instructions) == "table" then box.Instructions:SetText("Search " .. name) end
    views.tab.Layout()
end

local function selectTab(key)
    local s = saved()
    if not TAB_NAME[key] then return layoutAll() end -- older callers asking for "overview" or "search"
    if s.tab ~= key and views.tab then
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
    if full then return layoutAll() end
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

-- Opens a tab at one of its sections (the first feature of that section).
function Q:ShowPage(tab, section)
    local s = saved()
    if TAB_NAME[tab] and section then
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
    s.section, s.open, s.w, s.h = nil, nil, nil, nil -- the old window's saved layout
    s.recent, s.lookIn, s.ovShow = nil, nil, nil -- Search all and Overview, removed

    -- The shared Encore window (EncoreEssentials/UI/Kit.lua) with the icon of the module whose tab is open;
    -- 1100 x 680 carries the mark.
    frame = UI.Window({
        name = "EncoreQoLFrame", title = Q.Name(), icon = Q.Icon(), strata = "HIGH", bare = true,
        width = DEFAULT_W, height = DEFAULT_H, minW = MIN_W, minH = MIN_H, saved = s,
        onResized = function() layoutAll() end,
    })
    -- The panes start under the title bar; the Encore frame also leaves room for the portrait.
    PANE_TOP = UI.PaneTop()

    -- Side tabs down the outside of the left edge, named on hover
    for _, t in ipairs(SIDE) do
        local b = UI.SideTab(frame, t.icon, t.name, function() selectTab(t.key) end, "LEFT")
        b.key = t.key
        sideButtons[#sideButtons + 1] = b
    end

    views.tab = buildTabView()

    statusText = UI.Text(frame, "GameFontHighlightSmall", "", UI.DIM)
    statusText:SetPoint("BOTTOMLEFT", 16, 12)
    statusText:SetPoint("RIGHT", frame, "BOTTOMRIGHT", -140, 0)
    statusText:SetJustifyH("LEFT")
    statusText:SetWordWrap(false)
    local version = UI.Text(frame, "GameFontHighlightSmall", "v" .. tostring(Q.version):gsub("^[vV]", "") .. "  ·  " .. Q.Slash(), UI.DIM)
    frame.versionText = version
    version:SetPoint("BOTTOMRIGHT", -26, 12)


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
    local ok, err = pcall(views.tab.Layout)
    if not ok then errors.tab = err end
    return errors, built
end
