-- Encore-Loot widgets, built from the shared Encore UI kit (EncoreEssentials/UI/Kit.lua):
--   W.List   the left list: a search box over a scrolling list of kit side-list rows (UI.NavRow)
--   W.Grid   item rows side by side (icon, name, line under it, cells), every column sorts on click
--   W.Strip  a strip of round pictures across the top (boss portraits, professions, kinds, classes)
--   W.Cards  a scrolling list of cards (dungeon quests)
local _, ns = ...
local Encore = _G.EncoreEssentials
local UI = Encore.UI
local Loot = ns.Loot
local W = {}
ns.W = W

local ROUND_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

-- A label with the kit's colours.
function W.Text(parent, template, text, c) return UI.Text(parent, template, text, c) end

-- A round picture: masked texture with a thin ring.
local function roundIcon(parent, size)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetSize(size, size)
    if parent.CreateMaskTexture and t.AddMaskTexture then
        local m = parent:CreateMaskTexture()
        m:SetTexture(ROUND_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        m:SetAllPoints(t)
        t:AddMaskTexture(m)
    end
    local ring = parent:CreateTexture(nil, "OVERLAY")
    ring:SetTexture(UI.MEDIA .. "soft-ring")
    ring:SetPoint("TOPLEFT", t, -2, 2); ring:SetPoint("BOTTOMRIGHT", t, 2, -2)
    t.ring = ring
    function t:SetRing(c, a) ring:SetVertexColor(c[1], c[2], c[3], a or 1) end
    t:SetRing(UI.COPPER, 0.7)
    return t
end
W.RoundIcon = roundIcon

---------------------------------------------------------------------------
-- Left list
---------------------------------------------------------------------------
local ROW_H = 20
function W.List(parent, placeholder, onSearch)
    local l = { rows = {} }
    l.well = UI.Well(parent)
    l.search = CreateFrame("EditBox", nil, l.well, "SearchBoxTemplate")
    l.search:SetHeight(20)
    l.search:SetPoint("TOPLEFT", 14, -8)
    l.search:SetPoint("TOPRIGHT", -8, -8)
    l.search:SetAutoFocus(false)
    if type(l.search.Instructions) == "table" then l.search.Instructions:SetText(placeholder or "Search") end
    l.search:HookScript("OnTextChanged", function(self) if onSearch then onSearch(strtrim(self:GetText() or "")) end end)
    l.scroll = CreateFrame("ScrollFrame", nil, l.well, "UIPanelScrollFrameTemplate")
    l.scroll:SetPoint("TOPLEFT", 4, -36)
    l.scroll:SetPoint("BOTTOMRIGHT", -26, 6)
    l.child = CreateFrame("Frame", nil, l.scroll)
    l.child:SetSize(200, 10)
    l.scroll:SetScrollChild(l.child)

    function l:SetPlaceholder(text)
        if type(self.search.Instructions) == "table" then self.search.Instructions:SetText(text) end
    end
    function l:Query() return strtrim(self.search:GetText() or ""):lower() end

    -- entries = { { text, right, head, open, selected, indent, dim, colour, onClick, tip } }
    function l:Set(entries)
        local w = math.max(120, (self.well:GetWidth() or 220) - 30)
        self.child:SetWidth(w)
        for i, e in ipairs(entries) do
            local r = self.rows[i]
            if not r then
                r = CreateFrame("Button", nil, self.child)
                r:SetHeight(ROW_H)
                UI.NavRow(r)
                r.right = UI.Text(r, "GameFontHighlightSmall", "", UI.DIM)
                r.right:SetPoint("RIGHT", -4, 0)
                r.right:SetJustifyH("RIGHT")
                r:SetScript("OnClick", function(self, button) if self.entry and self.entry.onClick then self.entry.onClick(button) end end)
                r:SetScript("OnEnter", function(self)
                    local tip = self.entry and self.entry.tip
                    if not tip then return end
                    GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
                    GameTooltip:SetText(self.entry.text, UI.GOLD[1], UI.GOLD[2], UI.GOLD[3])
                    GameTooltip:AddLine(tip, UI.INK[1], UI.INK[2], UI.INK[3], true)
                    UI.StyleTooltip()
                    GameTooltip:Show()
                end)
                r:SetScript("OnLeave", function() GameTooltip:Hide() end)
                self.rows[i] = r
            end
            r.entry = e
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
            r:SetWidth(w)
            UI.NavSet(r, { text = e.text, head = e.head, open = e.open, selected = e.selected, indent = e.indent,
                dim = e.dim, colour = e.colour })
            r.right:SetText(e.right or "")
            if e.right then r.label:SetPoint("RIGHT", -math.floor((r.right:GetStringWidth() or 30) + 10), 0) end
            r:Show()
        end
        for i = #entries + 1, #self.rows do self.rows[i]:Hide(); self.rows[i].entry = nil end
        self.child:SetHeight(math.max(10, #entries * ROW_H))
    end

    -- Scroll so row i shows.
    function l:ShowRow(i)
        local top, h = (i - 1) * ROW_H, self.scroll:GetHeight() or 300
        local cur = self.scroll:GetVerticalScroll() or 0
        if top < cur or top + ROW_H > cur + h then
            local max = math.max(0, self.child:GetHeight() - h)
            self.scroll:SetVerticalScroll(math.min(max, math.max(0, top - h / 3)))
        end
    end
    return l
end

---------------------------------------------------------------------------
-- Item grid
---------------------------------------------------------------------------
local GRID_ROW = 46
function W.Grid(parent)
    local g = { rows = {}, heads = {}, sort = { key = nil, desc = false } }
    g.frame = CreateFrame("Frame", nil, parent)
    g.scroll = CreateFrame("ScrollFrame", nil, g.frame, "UIPanelScrollFrameTemplate")
    g.scroll:SetPoint("TOPLEFT", 0, -22)
    g.scroll:SetPoint("BOTTOMRIGHT", -24, 0)
    g.child = CreateFrame("Frame", nil, g.scroll)
    g.child:SetSize(400, 10)
    g.scroll:SetScrollChild(g.child)
    g.line = g.frame:CreateTexture(nil, "ARTWORK")
    g.line:SetHeight(1)
    g.line:SetPoint("TOPLEFT", 0, -20)
    g.line:SetPoint("TOPRIGHT", -24, -20)
    g.line:SetColorTexture(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 0.3)
    g.empty = UI.Text(g.frame, "GameFontHighlight", "", UI.DIM)
    g.empty:SetPoint("TOP", 0, -60)
    g.empty:SetJustifyH("CENTER")

    local function head(i)
        local h = g.heads[i]
        if h then return h end
        h = CreateFrame("Button", nil, g.frame)
        h:SetHeight(18)
        h.text = UI.Text(h, "GameFontNormalSmall", "", UI.GOLD)
        h.text:SetPoint("LEFT", 2, 0)
        h.text:SetPoint("RIGHT", -2, 0)
        local hl = h:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 0.12)
        h:SetScript("OnClick", function(self)
            if g.sort.key == self.key then g.sort.desc = not g.sort.desc else g.sort.key, g.sort.desc = self.key, self.right == true end
            if g.onSort then g.onSort(g.sort) end
            g:Layout()
        end)
        g.heads[i] = h
        return h
    end

    local function row(i)
        local r = g.rows[i]
        if r then return r end
        r = CreateFrame("Button", nil, g.child)
        r:SetHeight(GRID_ROW - 2)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        r.bg = r:CreateTexture(nil, "BACKGROUND")
        r.bg:SetAllPoints()
        r.bg:SetColorTexture(1, 1, 1, 0.03)
        r.sel = r:CreateTexture(nil, "BACKGROUND", nil, 1)
        r.sel:SetAllPoints()
        UI.PaintPicked(r.sel)
        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 0.9, 0.6, 0.07)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(36, 36)
        r.icon:SetPoint("LEFT", 4, 0)
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.iconEdge = CreateFrame("Frame", nil, r)
        r.iconEdge:SetAllPoints(r.icon)
        UI.Border(r.iconEdge, { 0, 0, 0 }, 1)
        r.tick = UI.Text(r, "GameFontNormal", "", UI.GREEN)
        r.tick:SetPoint("BOTTOMRIGHT", r.icon, 2, -2)
        r.name = UI.Text(r, "GameFontNormal", "")
        r.name:SetMaxLines(2)
        r.sub = UI.Text(r, "GameFontHighlightSmall", "", UI.DIM)
        r.sub:SetWordWrap(false)
        r.cells, r.bars = {}, {}
        r:SetScript("OnClick", function(self, button) if self.data and self.data.onClick then self.data.onClick(button, self) end end)
        r:SetScript("OnEnter", function(self)
            local d = self.data
            if not (d and d.tooltip) then return end
            GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
            if d.tooltip(GameTooltip) ~= false then
                UI.StyleTooltip()
                GameTooltip:Show()
            end
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        g.rows[i] = r
        return r
    end

    local function cell(r, k)
        local c = r.cells[k]
        if c then return c end
        c = UI.Text(r, "GameFontHighlightSmall", "")
        c:SetWordWrap(false)
        c.sub = UI.Text(r, "GameFontDisableSmall", "")
        c.sub:SetWordWrap(false)
        local bar = r:CreateTexture(nil, "ARTWORK")
        bar:SetHeight(3)
        bar:SetColorTexture(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 0.8)
        local track = r:CreateTexture(nil, "BORDER")
        track:SetHeight(3)
        track:SetColorTexture(1, 1, 1, 0.08)
        c.bar, c.track = bar, track
        r.cells[k] = c
        return c
    end

    -- rows = { { icon, name, nameColour, sub, cells = { { text, colour, sub, bar (0-1) } }, selected, tick,
    --            onClick(button, row), tooltip(tip), sortValues = { [key] = value } } }
    -- spec = { cols = { { title, width, key, right } }, nameTitle, nameKey, min (column width), empty }
    function g:Set(rows, spec)
        self.data, self.spec = rows, spec
        if self.sort.key == nil and spec.sort then self.sort.key, self.sort.desc = spec.sort.key, spec.sort.desc end
        self.scroll:SetVerticalScroll(0)
        self:Layout()
    end

    function g:SetSort(key, desc) self.sort.key, self.sort.desc = key, desc end

    function g:Layout()
        local spec = self.spec or { cols = {} }
        local list = {}
        for i, r in ipairs(self.data or {}) do list[i] = r end
        local key, desc = self.sort.key, self.sort.desc
        if key then
            local pos = {}
            for i, r in ipairs(list) do pos[r] = i end
            table.sort(list, function(a, b)
                local x, y = a.sortValues and a.sortValues[key], b.sortValues and b.sortValues[key]
                if x == nil or y == nil then
                    if x == nil and y == nil then return pos[a] < pos[b] end
                    return y == nil
                end
                if type(x) ~= type(y) then x, y = tostring(x), tostring(y) end
                if x == y then return pos[a] < pos[b] end
                if desc then return x > y end
                return x < y
            end)
        end
        local width = math.max(200, (self.frame:GetWidth() or 400) - 24)
        self.child:SetWidth(width)
        local cellsW = 0
        for _, c in ipairs(spec.cols) do cellsW = cellsW + c.width + 6 end
        local n = math.max(1, math.min(3, math.floor(width / (spec.min or 380))))
        local colW = math.floor((width - (n - 1) * 8) / n)
        -- headers, one set per column of rows
        local hi = 0
        local heads = { { spec.nameTitle or "Item", spec.nameKey or "name", 0, false } }
        for _, c in ipairs(spec.cols) do heads[#heads + 1] = { c.title, c.key, c.width, c.right } end
        for k = 1, n do
            local base = (k - 1) * (colW + 8)
            local x = base + colW - cellsW
            for j, hd in ipairs(heads) do
                hi = hi + 1
                local h = head(hi)
                h:ClearAllPoints()
                if j == 1 then
                    h:SetPoint("TOPLEFT", self.frame, "TOPLEFT", base + 44, 0)
                    h:SetWidth(math.max(10, colW - cellsW - 50))
                else
                    h:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x, 0)
                    h:SetWidth(hd[3])
                    x = x + hd[3] + 6
                end
                h.key, h.right = hd[2], hd[4]
                h.text:SetJustifyH(hd[4] and "RIGHT" or "LEFT")
                local sorted = key == hd[2]
                h.text:SetText(hd[1] .. (sorted and (desc and " v" or " ^") or ""))
                UI.Color(h.text, sorted and UI.GOLD or (UI.look == "modern" and UI.DIM or UI.COPPER))
                h:Show()
            end
        end
        for i = hi + 1, #self.heads do self.heads[i]:Hide() end
        local per = math.ceil(#list / n)
        for i, d in ipairs(list) do
            local r = row(i)
            r.data = d
            local col, line = math.floor((i - 1) / math.max(1, per)), (i - 1) % math.max(1, per)
            if n == 1 then col, line = 0, i - 1 end
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", col * (colW + 8), -line * GRID_ROW)
            r:SetWidth(colW)
            r.bg:SetShown(line % 2 == 0)
            r.sel:SetShown(d.selected == true)
            r.icon:SetTexture(d.icon or 134400)
            r.icon:SetDesaturated(d.dim == true)
            r.tick:SetText(d.tick and "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t" or "")
            local nameW = colW - cellsW - 50
            r.name:ClearAllPoints()
            r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, d.sub and 0 or -10)
            r.name:SetWidth(nameW)
            r.name:SetText(d.name or "")
            UI.Color(r.name, d.nameColour or UI.INK)
            r.sub:ClearAllPoints()
            r.sub:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 8, 1)
            r.sub:SetWidth(nameW)
            r.sub:SetText(d.sub or "")
            local x = colW - cellsW
            for k, c in ipairs(spec.cols) do
                local fs = cell(r, k)
                local v = d.cells and d.cells[k] or {}
                fs:ClearAllPoints()
                fs:SetPoint("TOPLEFT", r, "TOPLEFT", x, v.sub and -8 or -15)
                fs:SetWidth(c.width)
                fs:SetJustifyH(c.right and "RIGHT" or "LEFT")
                fs:SetText(v[1] or "")
                UI.Color(fs, v[2] or UI.INK)
                fs.sub:ClearAllPoints()
                fs.sub:SetPoint("TOPLEFT", fs, "BOTTOMLEFT", 0, -3)
                fs.sub:SetWidth(c.width)
                fs.sub:SetJustifyH(c.right and "RIGHT" or "LEFT")
                fs.sub:SetText(v.sub or "")
                local bar = v.bar
                fs.bar:SetShown(bar ~= nil); fs.track:SetShown(bar ~= nil)
                if bar then
                    fs.track:ClearAllPoints()
                    fs.track:SetPoint("TOPRIGHT", fs, "BOTTOMRIGHT", 0, -5)
                    fs.track:SetWidth(c.width - 8)
                    fs.bar:ClearAllPoints()
                    fs.bar:SetPoint("TOPLEFT", fs.track, "TOPLEFT")
                    fs.bar:SetWidth(math.max(1, (c.width - 8) * math.min(1, bar)))
                end
                x = x + c.width + 6
            end
            for k = #spec.cols + 1, #r.cells do r.cells[k]:SetText(""); r.cells[k].sub:SetText(""); r.cells[k].bar:Hide(); r.cells[k].track:Hide() end
            r:Show()
        end
        for i = #list + 1, #self.rows do self.rows[i]:Hide(); self.rows[i].data = nil end
        self.child:SetHeight(math.max(10, (n == 1 and #list or per) * GRID_ROW))
        self.empty:SetText(#list == 0 and (spec.empty or "Nothing here.") or "")
    end
    return g
end

---------------------------------------------------------------------------
-- Strip of round pictures, paged with arrows when they don't all fit
---------------------------------------------------------------------------
local STRIP_W = 82
function W.Strip(parent, size)
    size = size or 46
    local s = { buttons = {}, page = 1 }
    s.frame = CreateFrame("Frame", nil, parent)
    s.frame:SetHeight(size + 40)
    local function arrow(text, dx)
        local b = UI.Button(s.frame, text, function() s.page = s.page + dx; s:Layout() end, 22)
        b:SetHeight(size)
        return b
    end
    s.prev = arrow("<", -1)
    s.prev:SetPoint("LEFT", 0, 10)
    s.next = arrow(">", 1)
    s.next:SetPoint("RIGHT", 0, 10)

    local function button(i)
        local b = s.buttons[i]
        if b then return b end
        b = CreateFrame("Button", nil, s.frame)
        b:SetSize(STRIP_W - 4, size + 38)
        b.sel = b:CreateTexture(nil, "BACKGROUND")
        b.sel:SetAllPoints()
        b.sel:SetColorTexture(1, 1, 1, 0.06)
        b.selEdge = UI.Border(b, UI.COPPER, 0.6)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 0.9, 0.6, 0.06)
        b.pic = roundIcon(b, size)
        b.pic:SetPoint("TOP", 0, -4)
        b.badge = UI.Text(b, "GameFontHighlightSmall", "")
        b.badge:SetPoint("CENTER", b.pic, "BOTTOMRIGHT", -4, 4)
        b.badgeBg = b:CreateTexture(nil, "OVERLAY", nil, -1)
        b.badgeBg:SetSize(20, 20)
        b.badgeBg:SetPoint("CENTER", b.badge)
        b.badgeBg:SetTexture(UI.MEDIA .. "soft-corner")
        b.badgeBg:SetVertexColor(0.08, 0.06, 0.05, 0.95)
        b.label = UI.Text(b, "GameFontHighlightSmall", "")
        b.label:SetPoint("TOP", b.pic, "BOTTOM", 0, -4)
        b.label:SetWidth(STRIP_W - 6)
        b.label:SetJustifyH("CENTER")
        b.label:SetWordWrap(false)
        b.sub = UI.Text(b, "GameFontDisableSmall", "")
        b.sub:SetPoint("TOP", b.label, "BOTTOM", 0, -1)
        b.sub:SetWidth(STRIP_W - 6)
        b.sub:SetJustifyH("CENTER")
        b.sub:SetWordWrap(false)
        b:SetScript("OnClick", function(self, button) if self.entry and self.entry.onClick then self.entry.onClick(button) end end)
        b:SetScript("OnEnter", function(self)
            local e = self.entry
            if not (e and e.tip) then return end
            GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
            GameTooltip:SetText(e.label or "", UI.GOLD[1], UI.GOLD[2], UI.GOLD[3])
            GameTooltip:AddLine(e.tip, UI.INK[1], UI.INK[2], UI.INK[3], true)
            UI.StyleTooltip()
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        s.buttons[i] = b
        return b
    end

    -- entries = { { icon, coords, label, sub, badge, selected, dim, tip, onClick } }
    function s:Set(entries, keepPage)
        self.entries = entries
        if not keepPage then
            self.page = 1
            for i, e in ipairs(entries) do if e.selected then self.selectedIndex = i end end
            self.jump = true
        end
        self:Layout()
    end

    function s:Layout()
        local entries = self.entries or {}
        local width = self.frame:GetWidth() or 700
        local fit = math.max(1, math.floor(width / STRIP_W))
        local paged = #entries > fit
        if paged then fit = math.max(1, math.floor((width - 56) / STRIP_W)) end
        local pages = math.max(1, math.ceil(#entries / fit))
        if self.jump and self.selectedIndex then self.page = math.ceil(self.selectedIndex / fit) end
        self.jump = nil
        self.page = math.max(1, math.min(pages, self.page))
        self.prev:SetShown(paged); self.next:SetShown(paged)
        self.prev:SetEnabled(self.page > 1); self.next:SetEnabled(self.page < pages)
        local first = (self.page - 1) * fit + 1
        local shown = math.min(fit, #entries - first + 1)
        local x0 = paged and 28 or 0
        for i = 1, math.max(#self.buttons, fit) do
            local b = (i <= shown) and button(i) or self.buttons[i]
            if b then
                local e = i <= shown and entries[first + i - 1]
                b.entry = e or nil
                if e then
                    b:ClearAllPoints()
                    b:SetPoint("TOPLEFT", x0 + (i - 1) * STRIP_W, 0)
                    b.pic:SetTexture(e.icon or 134400)
                    if e.coords then b.pic:SetTexCoord(unpack(e.coords)) else b.pic:SetTexCoord(0, 1, 0, 1) end
                    b.pic:SetDesaturated(e.dim == true)
                    b.pic:SetRing(e.selected and UI.GOLD or UI.COPPER, e.selected and 1 or 0.6)
                    b.label:SetText(e.label or "")
                    UI.Color(b.label, e.dim and UI.DIM or (e.selected and UI.GOLD or UI.INK))
                    b.sub:SetText(e.sub or "")
                    b.badge:SetText(e.badge or "")
                    b.badgeBg:SetShown(e.badge ~= nil)
                    b.sel:SetShown(e.selected == true)
                    for _, t in ipairs(b.selEdge) do t:SetShown(e.selected == true) end
                    b:Show()
                else
                    b:Hide()
                end
            end
        end
    end
    return s
end

---------------------------------------------------------------------------
-- Buttons in a row (Everything / Gear / Recipes, source filters): one is on.
-- items = { { key, label } }; onPick(key)
---------------------------------------------------------------------------
function W.ButtonRow(parent, items, onPick, width)
    local r = { buttons = {} }
    r.frame = CreateFrame("Frame", nil, parent)
    r.frame:SetSize(10, 22)
    local x = 0
    for i, it in ipairs(items) do
        local b = UI.Button(r.frame, it[2], function() onPick(it[1]) end, it[3] or width or 80)
        b:SetPoint("LEFT", x, 0)
        b.key = it[1]
        x = x + (it[3] or width or 80) + 6
        r.buttons[i] = b
    end
    r.frame:SetWidth(math.max(10, x - 6))
    function r:Select(key)
        for _, b in ipairs(self.buttons) do b:SetOn(b.key == key) end
    end
    function r:SetLabel(key, text, enabled)
        for _, b in ipairs(self.buttons) do
            if b.key == key then b:SetText(text); if enabled ~= nil then b:SetEnabled(enabled) end end
        end
    end
    return r
end

-- A switch with its label after it.
function W.Switch(parent, label, onClick)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(180, 20)
    f.switch = UI.Switch(f, function(self) onClick(not self.on) end)
    f.switch:SetPoint("LEFT")
    f.label = UI.Text(f, "GameFontHighlightSmall", label)
    f.label:SetPoint("LEFT", f.switch, "RIGHT", 6, 0)
    f:SetWidth(44 + (f.label:GetStringWidth() or 100))
    function f:SetOn(on) self.switch:SetOn(on) end
    return f
end

---------------------------------------------------------------------------
-- Cards in a scrolling list (dungeon quests)
---------------------------------------------------------------------------
function W.Cards(parent, build, fill, height)
    local c = { cards = {} }
    c.frame = CreateFrame("Frame", nil, parent)
    c.scroll = CreateFrame("ScrollFrame", nil, c.frame, "UIPanelScrollFrameTemplate")
    c.scroll:SetPoint("TOPLEFT")
    c.scroll:SetPoint("BOTTOMRIGHT", -24, 0)
    c.child = CreateFrame("Frame", nil, c.scroll)
    c.child:SetSize(400, 10)
    c.scroll:SetScrollChild(c.child)
    c.empty = UI.Text(c.frame, "GameFontHighlight", "", UI.DIM)
    c.empty:SetPoint("TOP", 0, -60)
    function c:Set(list, emptyText, keepScroll)
        local width = math.max(200, (self.frame:GetWidth() or 400) - 26)
        self.child:SetWidth(width)
        if not keepScroll then self.scroll:SetVerticalScroll(0) end
        for i, d in ipairs(list) do
            local card = self.cards[i]
            if not card then
                card = CreateFrame("Button", nil, self.child)
                UI.Card(card)
                build(card)
                self.cards[i] = card
            end
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", 0, -(i - 1) * (height + 8))
            card:SetSize(width, height)
            fill(card, d, width)
            card:Show()
        end
        for i = #list + 1, #self.cards do self.cards[i]:Hide() end
        self.child:SetHeight(math.max(10, #list * (height + 8)))
        self.empty:SetText(#list == 0 and (emptyText or "") or "")
    end
    return c
end
