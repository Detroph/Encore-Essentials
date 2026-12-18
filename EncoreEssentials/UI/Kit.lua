-- Encore Essentials: the shared look for every Encore window (the copper-tinted portrait frame with the Encore crest
-- or the module icon, copper-edged buttons, dark wells, gold title).
-- Modules reach it as EncoreEssentials.UI. Built from plain frames so it works on every client.
--
-- Two looks, picked in Options and applied to every Encore window after a reload (UI.look):
--   encore  the copper-tinted portrait frame described above (the default)
--   modern  shown as "Soft" (it replaced Modern, Det 2026-12-01; the saved key stays "modern"): warm dark panels
--           with rounded corners and hairline edges, the module icon and an upper-case title in a title bar,
--           underlined tabs, calmer colours
-- (The Blizzlike look was dropped after the Dec 2026 code audit; a saved "blizz" shows the Encore look.)
-- All look-specific drawing lives in this file: modules ask the kit (UI.IsSoft, UI.TitleInset, UI.PaneTop,
-- UI.Style) instead of checking UI.look themselves.
-- Every large window (700 x 420 or more) also gets the Encore mark, the corner medallion at 5%, in every look.
-- UI.SetLook runs once the saved settings are loaded (Core.lua). It changes UI.COPPER, UI.INK, UI.DIM and UI.BG in
-- place, so code that keeps a reference to those tables gets the chosen look's colours too.
local _, ns = ...
local Encore = ns.Encore
local UI = {}
Encore.UI = UI

UI.COPPER = { 0.85, 0.69, 0.47 }
UI.GOLD = { 0.96, 0.84, 0.60 }
UI.INK = { 0.94, 0.91, 0.86 }
UI.DIM = { 0.62, 0.59, 0.56 }
UI.RED = { 0.66, 0.17, 0.26 }
UI.GREEN = { 0.45, 0.85, 0.40 }
UI.TEAL = { 0.40, 0.72, 0.72 }
UI.BG = { 0.07, 0.06, 0.07 }

UI.FONT_TITLE = "Interface\\AddOns\\EncoreEssentials\\Media\\MarcellusSC.ttf"
UI.FONT_MODERN = "Interface\\AddOns\\EncoreEssentials\\Media\\BarlowSemiCondensed-SemiBold.ttf"

UI.LOOKS = { "encore", "modern" }
UI.look = "encore"
local LOOK_COLOURS = {
    -- Encore: matches the module icons (2026-12): brushed gold rim, wine red, slate teal on near-black slate
    encore = { COPPER = { 0.85, 0.69, 0.47 }, GOLD = { 0.96, 0.84, 0.60 }, INK = { 0.94, 0.91, 0.86 }, DIM = { 0.62, 0.59, 0.56 },
        BG = { 0.07, 0.06, 0.07 }, RED = { 0.66, 0.17, 0.26 }, TEAL = { 0.40, 0.72, 0.72 } },
    -- Soft: a paler gold, warm ink, muted wine and slate teal
    modern = { COPPER = { 0.82, 0.71, 0.56 }, GOLD = { 0.93, 0.83, 0.64 }, INK = { 0.93, 0.90, 0.87 }, DIM = { 0.61, 0.58, 0.56 },
        BG = { 0.105, 0.095, 0.10 }, RED = { 0.74, 0.34, 0.41 }, TEAL = { 0.47, 0.73, 0.73 } },
}
-- Soft's hairline: a pale sand edge at low alpha (SOFT_EDGE_A), for buttons, panels, wells and dropdowns.
local MODERN_EDGE = { 0.88, 0.79, 0.66 }
local SOFT_EDGE_A = 0.14
function UI.IsSoft() return UI.look == "modern" end
-- The Soft look's colours whatever look is in use, for other addons' theme systems that take a palette (Encore-Reskin's
-- AtlasLoot theme): the look colours above plus the window pane, its title-bar tint and the hairline. Fresh tables.
function UI.SoftPalette()
    local p = {}
    for k, c in pairs(LOOK_COLOURS.modern) do p[k] = { c[1], c[2], c[3] } end
    p.PANE = { 0.125, 0.10, 0.084 }
    p.BAR = { 0.88, 0.79, 0.66, 0.05 }
    p.EDGE = { MODERN_EDGE[1], MODERN_EDGE[2], MODERN_EDGE[3], SOFT_EDGE_A }
    p.PICKED = { 0.52, 0.19, 0.26 }
    p.WIDGET_EDGE = { 0.23, 0.19, 0.16 }
    return p
end
-- Where a window's own content starts. The Encore frame has the portrait in the top-left corner; Soft has the round
-- medallion there (UI.SOFT_LEFT / UI.SOFT_TOP, set with it below). TitleInset: left edge of a strip beside the
-- portrait (tabs, header text); PaneTop: the top of a full-width pane under the title.
function UI.TitleInset(encore, soft) return UI.look == "modern" and (soft or UI.SOFT_LEFT) or (encore or 64) end
function UI.PaneTop(encore, soft) return UI.look == "modern" and (soft or -UI.SOFT_TOP) or (encore or -62) end
---------------------------------------------------------------------------
-- Small on-screen widgets (Encore-PvP's resurrection timer and the like): every look decision for them lives here,
-- so widget code reads UI.Widget() instead of checking UI.look. Colours are the kit's own tables (changed in place
-- by UI.SetLook), so a widget keeps the chosen look's colours.
---------------------------------------------------------------------------
local WIDGET_EDGE_SOFT = { 0.23, 0.19, 0.16 }
local widgetStyles = {}
function UI.Widget()
    local key = UI.look == "modern" and "modern" or "encore"
    if widgetStyles[key] then return widgetStyles[key] end
    local soft = key == "modern"
    local w = {
        soft = soft,
        titleFont = soft and UI.FONT_MODERN or UI.FONT_TITLE,
        caps = soft,                                    -- graveyard names in capitals
        rim = soft and { light = WIDGET_EDGE_SOFT, dark = WIDGET_EDGE_SOFT }
            or { light = { 0.98, 0.70, 0.34 }, dark = { 0.33, 0.19, 0.07 } },
        edge = soft and WIDGET_EDGE_SOFT or UI.COPPER,  -- edges of small parts
        accent = soft and UI.COPPER or UI.GOLD,         -- the leading bar, lit dial marks
        num = soft and UI.INK or UI.GOLD,               -- big numbers
        name = soft and UI.INK or UI.GOLD,              -- the leading graveyard's name
        other = soft and { 0.44, 0.39, 0.35 } or { 0.69, 0.54, 0.29 }, -- the other graveyards' fill
        pipOff = soft and { 1, 1, 1, 0.08 } or { 0.35, 0.23, 0.11, 0.75 },
        sep = soft and { 0.16, 0.14, 0.13 } or UI.COPPER,
        sepAlpha = soft and 1 or 0.5,
        sepFade = not soft,                             -- Encore: a separator brightest in the middle
        plateLine = soft,                               -- Soft: a sand underline on the name plate
        flatBars = soft,                                -- Soft: flat bar fill and a thin spark
        flatDial = soft,                                -- Soft: a flat dial edge instead of the bevelled ring
        disc = soft and { 0.07, 0.063, 0.066 } or nil,  -- Soft: flat dial face (Encore shades it)
        dieFilled = soft,                               -- Soft: "DIE NOW" on red; Encore: red edge and text
        numScale = soft and 0.36 or 0.33, dialNumScale = soft and 0.36 or 0.31, pipWidth = soft and 2 or 3,
        plateSize = soft and 11 or 12, plateY = soft and 1 or 0, nameSize = soft and 12 or 13, dieSize = soft and 12 or 14,
        sec = soft and "SEC" or "sec",
    }
    widgetStyles[key] = w
    return w
end
-- A widget's heading ("Resurrection" over a list): the look's title font; capitals in sand for Soft.
function UI.WidgetTitle(fs, text)
    if UI.look == "modern" then
        if not fs:SetFont(UI.FONT_MODERN, 11, "OUTLINE") then fs:SetFontObject(GameFontNormalSmall) end
        fs:SetText(text:upper())
        UI.Color(fs, UI.COPPER)
    else
        UI.TitleFont(fs, 13)
        fs:SetText(text)
    end
end

-- Fills a texture as a picked row or tile: Encore red, a sand wash in Soft.
function UI.PaintPicked(tex)
    if UI.look == "modern" then
        tex:SetColorTexture(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 0.16)
    else
        UI.Fade(tex, "VERTICAL", 0.38, 0.04, 0.02, 0.9, 0.62, 0.09, 0.05, 0.9)
    end
end

function UI.SetLook(key)
    if not LOOK_COLOURS[key] then key = "encore" end
    UI.look = key
    for name, c in pairs(LOOK_COLOURS[key]) do
        UI[name][1], UI[name][2], UI[name][3] = c[1], c[2], c[3]
    end
end

function UI.Color(fs, c, a) fs:SetTextColor(c[1], c[2], c[3], a or 1) end

-- Money as the game shows it: "12[g] 34[s] 5[c]" with the gold, silver and copper coin icons, zero parts left out.
-- Built here because WoW Forever has no GetCoinTextureString. short: no copper once there is gold.
local GOLD_ICON = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t"
local SILVER_ICON = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t"
local COPPER_ICON = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t"
function UI.Coins(copper, short)
    copper = math.floor((tonumber(copper) or 0) + 0.5)
    local neg = copper < 0
    if neg then copper = -copper end
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local out = {}
    if g > 0 then out[#out + 1] = (BreakUpLargeNumbers and BreakUpLargeNumbers(g) or tostring(g)) .. GOLD_ICON end
    if s > 0 then out[#out + 1] = s .. SILVER_ICON end
    if c > 0 and not (short and g > 0) then out[#out + 1] = c .. COPPER_ICON end
    if #out == 0 then out[1] = "0" .. COPPER_ICON end
    return (neg and "-" or "") .. table.concat(out, " ")
end

-- Title text in the Encore title font, or the game's large font when that file isn't there.
-- Soft uses its own title font.
function UI.TitleFont(fs, size)
    local modern = UI.look == "modern"
    local ok = fs:SetFont(modern and UI.FONT_MODERN or UI.FONT_TITLE, size or 16, "")
    if not ok then fs:SetFontObject(GameFontNormalLarge) end
    UI.Color(fs, UI.GOLD)
end

-- A 1-unit edge on all four sides, kept at least one real screen pixel at small UI scales.
function UI.Border(f, c, a, layer)
    local t = {}
    for i = 1, 4 do
        t[i] = f:CreateTexture(nil, layer or "BORDER")
        t[i]:SetColorTexture(c[1], c[2], c[3], a or 1)
        if t[i].SetSnapToPixelGrid then t[i]:SetSnapToPixelGrid(false); t[i]:SetTexelSnappingBias(0) end
    end
    t[1]:SetPoint("TOPLEFT"); t[1]:SetPoint("TOPRIGHT")
    t[2]:SetPoint("BOTTOMLEFT"); t[2]:SetPoint("BOTTOMRIGHT")
    t[3]:SetPoint("TOPLEFT"); t[3]:SetPoint("BOTTOMLEFT")
    t[4]:SetPoint("TOPRIGHT"); t[4]:SetPoint("BOTTOMRIGHT")
    local function thickness()
        local size = 1
        local scale = f.GetEffectiveScale and f:GetEffectiveScale()
        if PixelUtil and PixelUtil.GetNearestPixelSize and scale and scale > 0 then
            size = PixelUtil.GetNearestPixelSize(1, scale, 1)
        end
        t[1]:SetHeight(size); t[2]:SetHeight(size); t[3]:SetWidth(size); t[4]:SetWidth(size)
    end
    thickness()
    if f.HookScript then f:HookScript("OnShow", thickness) end
    function f:SetBorderColor(c2, a2) for _, x in ipairs(t) do x:SetColorTexture(c2[1], c2[2], c2[3], a2 or 1) end end
    return t
end

-- The same edge from separate colour values (Encore-DB and Encore-Stonks call it this way).
function UI.Edges(f, r, g, b, a, layer) return UI.Border(f, { r, g, b }, a, layer) end

-- The same edge one unit inside the frame's own edge (an inner rim).
local function innerBorder(f, c, a, layer)
    local saved = f.SetBorderColor
    local t = UI.Border(f, c, a, layer)
    f.SetBorderColor = saved -- keep the outer edge's colour setter
    t[1]:ClearAllPoints(); t[1]:SetPoint("TOPLEFT", 1, -1); t[1]:SetPoint("TOPRIGHT", -1, -1)
    t[2]:ClearAllPoints(); t[2]:SetPoint("BOTTOMLEFT", 1, 1); t[2]:SetPoint("BOTTOMRIGHT", -1, 1)
    t[3]:ClearAllPoints(); t[3]:SetPoint("TOPLEFT", 1, -1); t[3]:SetPoint("BOTTOMLEFT", 1, 1)
    t[4]:ClearAllPoints(); t[4]:SetPoint("TOPRIGHT", -1, -1); t[4]:SetPoint("BOTTOMRIGHT", -1, 1)
    return t
end
UI.InnerBorder = innerBorder

local function paint(t, c, a)
    for _, x in ipairs(t) do x:SetColorTexture(c[1], c[2], c[3], a or 1) end
end

---------------------------------------------------------------------------
-- Rounded shapes for the Soft look. UI.Round fills a frame with rounded corners (a quarter of a white disc in each
-- corner, three bands between them); UI.RoundEdge draws a hairline round it (quarter rings and four thin lines).
-- Both return an object with :SetColor(r, g, b, a), :SetShown(shown), :SetAlpha(a) and .parts (the textures).
---------------------------------------------------------------------------
local CORNER, RING = nil, nil -- set below once UI.MEDIA exists
local QUADS = { { "TOPLEFT", 0, 0.5, 0, 0.5 }, { "TOPRIGHT", 0.5, 1, 0, 0.5 }, { "BOTTOMLEFT", 0, 0.5, 0.5, 1 }, { "BOTTOMRIGHT", 0.5, 1, 0.5, 1 } }
local function shape(parts)
    local o = { parts = parts }
    function o:SetColor(r, g, b, a) for _, t in ipairs(self.parts) do t:SetVertexColor(r, g, b, a or 1) end end
    function o:SetShown(shown) for _, t in ipairs(self.parts) do t:SetShown(shown) end end
    function o:SetAlpha(a) for _, t in ipairs(self.parts) do t:SetAlpha(a) end end
    function o:Show() self:SetShown(true) end
    function o:Hide() self:SetShown(false) end
    return o
end
local function plain(f, layer, sub)
    local t = f:CreateTexture(nil, layer, nil, sub)
    t:SetColorTexture(1, 1, 1, 1)
    if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false); t:SetTexelSnappingBias(0) end
    return t
end
-- inset: distance from the frame's edges (default 0); r: corner radius
function UI.Round(f, r, colour, layer, sub, inset)
    layer, sub, inset, r = layer or "BACKGROUND", sub or 0, inset or 0, r or 8
    local parts = {}
    for i, q in ipairs(QUADS) do
        local t = f:CreateTexture(nil, layer, nil, sub)
        t:SetTexture(CORNER)
        t:SetTexCoord(q[2], q[3], q[4], q[5])
        t:SetSize(r, r)
        local dx = q[1]:find("LEFT") and inset or -inset
        local dy = q[1]:find("TOP") and -inset or inset
        t:SetPoint(q[1], dx, dy)
        parts[i] = t
    end
    local top = plain(f, layer, sub)
    top:SetPoint("TOPLEFT", parts[1], "TOPRIGHT"); top:SetPoint("BOTTOMRIGHT", parts[2], "BOTTOMLEFT")
    local bottom = plain(f, layer, sub)
    bottom:SetPoint("TOPLEFT", parts[3], "TOPRIGHT"); bottom:SetPoint("BOTTOMRIGHT", parts[4], "BOTTOMLEFT")
    local mid = plain(f, layer, sub)
    mid:SetPoint("TOPLEFT", parts[1], "BOTTOMLEFT"); mid:SetPoint("BOTTOMRIGHT", parts[4], "TOPRIGHT")
    parts[5], parts[6], parts[7] = top, bottom, mid
    local o = shape(parts)
    if colour then o:SetColor(colour[1], colour[2], colour[3], colour[4]) end
    return o
end
function UI.RoundEdge(f, r, colour, layer, sub, inset)
    layer, sub, inset, r = layer or "BORDER", sub or 0, inset or 0, r or 8
    local parts, w = {}, r / 8 -- the ring texture's line is an eighth of its radius
    for i, q in ipairs(QUADS) do
        local t = f:CreateTexture(nil, layer, nil, sub)
        t:SetTexture(RING)
        t:SetTexCoord(q[2], q[3], q[4], q[5])
        t:SetSize(r, r)
        t:SetPoint(q[1], q[1]:find("LEFT") and inset or -inset, q[1]:find("TOP") and -inset or inset)
        parts[i] = t
    end
    -- top, bottom, left, right
    local top = plain(f, layer, sub); top:SetPoint("TOPLEFT", parts[1], "TOPRIGHT"); top:SetPoint("TOPRIGHT", parts[2], "TOPLEFT"); top:SetHeight(w)
    local bottom = plain(f, layer, sub); bottom:SetPoint("BOTTOMLEFT", parts[3], "BOTTOMRIGHT"); bottom:SetPoint("BOTTOMRIGHT", parts[4], "BOTTOMLEFT"); bottom:SetHeight(w)
    local left = plain(f, layer, sub); left:SetPoint("TOPLEFT", parts[1], "BOTTOMLEFT"); left:SetPoint("BOTTOMLEFT", parts[3], "TOPLEFT"); left:SetWidth(w)
    local right = plain(f, layer, sub); right:SetPoint("TOPRIGHT", parts[2], "BOTTOMRIGHT"); right:SetPoint("BOTTOMRIGHT", parts[4], "TOPRIGHT"); right:SetWidth(w)
    parts[5], parts[6], parts[7], parts[8] = top, bottom, left, right
    local o = shape(parts)
    if colour then o:SetColor(colour[1], colour[2], colour[3], colour[4]) end
    return o
end
-- A Soft pane: rounded fill and hairline, with f:SetBorderColor(c, a) like UI.Border gives
local function softPane(f, r, fill, edgeA)
    local bg = UI.Round(f, r, fill, "BACKGROUND", 0)
    local edge = UI.RoundEdge(f, r, { MODERN_EDGE[1], MODERN_EDGE[2], MODERN_EDGE[3], edgeA or SOFT_EDGE_A }, "BORDER", 0)
    function f:SetBorderColor(c, a) edge:SetColor(c[1], c[2], c[3], a or 1) end
    return bg, edge
end

function UI.Panel(f, alpha)
    if UI.look == "modern" then
        local bg = softPane(f, 6, { UI.BG[1], UI.BG[2], UI.BG[3], alpha or 0.94 })
        return bg
    end
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(UI.BG[1], UI.BG[2], UI.BG[3], alpha or 0.94)
    UI.Border(f, UI.COPPER, 0.8)
    return bg
end

function UI.Text(parent, template, text, c)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
    fs:SetText(text or "")
    fs:SetJustifyH("LEFT")
    if c then UI.Color(fs, c) end
    return fs
end

-- Modern: Encore's own tooltips get a flat dark fill and a copper edge; the game's tooltip goes back to normal as
-- soon as it is cleared or hidden, so other tooltips are never changed. Call right before GameTooltip:Show().
local tipStyled = false
local function restoreTip()
    if not tipStyled then return end
    tipStyled = false
    local nine = GameTooltip.NineSlice
    pcall(function()
        if TOOLTIP_DEFAULT_COLOR then nine:SetBorderColor(TOOLTIP_DEFAULT_COLOR:GetRGB()) end
        if TOOLTIP_DEFAULT_BACKGROUND_COLOR then nine:SetCenterColor(TOOLTIP_DEFAULT_BACKGROUND_COLOR:GetRGB()) end
    end)
end
function UI.StyleTooltip(tip)
    tip = tip or GameTooltip
    if UI.look ~= "modern" or tip ~= GameTooltip then return end
    local nine = tip.NineSlice
    if not (nine and nine.SetBorderColor) then return end
    if pcall(function()
        nine:SetBorderColor(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 0.45)
        if nine.SetCenterColor then nine:SetCenterColor(0.125, 0.10, 0.082, 0.97) end
    end) then tipStyled = true end
end
if GameTooltip and GameTooltip.HookScript then
    GameTooltip:HookScript("OnHide", restoreTip)
    pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipCleared", restoreTip)
end

-- Tooltip that follows the mouse. title and body can be strings or functions of the frame.
function UI.Tooltip(frame, title, body)
    frame:HookScript("OnEnter", function(self)
        local t = title
        if type(t) == "function" then t = t(self) end
        if type(t) ~= "string" and type(t) ~= "number" then return end
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        GameTooltip:SetText(t, UI.GOLD[1], UI.GOLD[2], UI.GOLD[3])
        local b = body
        if type(b) == "function" then b = b(self) end
        if type(b) == "string" then GameTooltip:AddLine(b, UI.INK[1], UI.INK[2], UI.INK[3], true) end
        UI.StyleTooltip()
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-- A colour fade on a texture: VERTICAL goes bottom to top, HORIZONTAL left to right. Each texture gets its
-- gradient once, then is only shown, hidden or faded.
function UI.Fade(tex, orientation, r1, g1, b1, a1, r2, g2, b2, a2)
    tex:SetColorTexture(1, 1, 1, 1)
    if tex.SetGradient and CreateColor then
        tex:SetGradient(orientation, CreateColor(r1, g1, b1, a1), CreateColor(r2, g2, b2, a2))
    else
        tex:SetColorTexture(r2, g2, b2, math.max(a1, a2))
    end
end

local function fade(tex, bottom, top)
    UI.Fade(tex, "VERTICAL", bottom[1], bottom[2], bottom[3], 1, top[1], top[2], top[3], 1)
end

-- The Encore button: copper edge on a dark fade, as Encore-DB and Encore-Stonks have them. Red is for what is
-- picked: b:SetOn(true) lights it (the chosen mode or tab), style "on" starts it lit.
-- Soft: flat dark with a quiet edge that turns sand on hover, muted red when picked.
local BUTTON = {
    encore = { off = { { 0.07, 0.05, 0.06 }, { 0.15, 0.12, 0.13 } }, on = { { 0.20, 0.03, 0.07 }, { 0.56, 0.13, 0.21 } } },
    -- Soft: a faint sand wash with a hairline and rounded corners; picked = muted red (drawn by softButton)
    modern = { off = { { 0.88, 0.79, 0.66 } }, offA = 0.07, on = { { 0.52, 0.19, 0.26 } }, edge = MODERN_EDGE, edgeA = SOFT_EDGE_A,
        onEdge = { 0.74, 0.34, 0.41 }, hoverEdge = { 0.82, 0.71, 0.56 }, hoverA = 0.6 },
}
local function softButton(b, look)
    b.bgOn = UI.Round(b, 5, { look.on[1][1], look.on[1][2], look.on[1][3], 1 }, "BACKGROUND", 0)
    b.bgOff = UI.Round(b, 5, { look.off[1][1], look.off[1][2], look.off[1][3], look.offA }, "BACKGROUND", 0)
    local edge = UI.RoundEdge(b, 5, nil, "BORDER", 0)
    local hl = UI.Round(b, 5, { 1, 0.95, 0.85, 0.06 }, "HIGHLIGHT", 0)
    local function paintEdge(self)
        if self.on then edge:SetColor(look.onEdge[1], look.onEdge[2], look.onEdge[3], 1)
        elseif self.hover then edge:SetColor(look.hoverEdge[1], look.hoverEdge[2], look.hoverEdge[3], look.hoverA)
        else edge:SetColor(look.edge[1], look.edge[2], look.edge[3], look.edgeA) end
    end
    return paintEdge, hl
end
function UI.Button(parent, text, onClick, width, style)
    local look = BUTTON[UI.look] or BUTTON.encore
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width or 120, 22)
    if UI.look == "modern" then
        local paintEdge = softButton(b, look)
        local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetPoint("LEFT", 4, 0); fs:SetPoint("RIGHT", -4, 0)
        fs:SetWordWrap(false)
        b:SetFontString(fs)
        b:SetNormalFontObject(GameFontHighlightSmall)
        b:SetHighlightFontObject(GameFontHighlightSmall)
        b:SetDisabledFontObject(GameFontDisableSmall)
        b:SetPushedTextOffset(1, -1)
        function b:SetOn(on)
            self.on = on and true or false
            self.bgOn:SetShown(self.on)
            self.bgOff:SetShown(not self.on)
            paintEdge(self)
        end
        b:HookScript("OnEnter", function(self) self.hover = true; paintEdge(self) end)
        b:HookScript("OnLeave", function(self) self.hover = nil; paintEdge(self) end)
        b:SetScript("OnEnable", function(self) self.bgOn:SetAlpha(1); self.bgOff:SetAlpha(1) end)
        b:SetScript("OnDisable", function(self) self.bgOn:SetAlpha(0.4); self.bgOff:SetAlpha(0.6) end)
        b:SetOn(style == "on")
        b:SetText(text or "")
        b:SetScript("OnClick", function(self, button) if onClick then onClick(self, button) end end)
        return b
    end
    b.bgOn = b:CreateTexture(nil, "BACKGROUND")
    b.bgOn:SetPoint("TOPLEFT", 1, -1); b.bgOn:SetPoint("BOTTOMRIGHT", -1, 1)
    fade(b.bgOn, look.on[1], look.on[2])
    b.bgOff = b:CreateTexture(nil, "BACKGROUND")
    b.bgOff:SetPoint("TOPLEFT", 1, -1); b.bgOff:SetPoint("BOTTOMRIGHT", -1, 1)
    fade(b.bgOff, look.off[1], look.off[2])
    local edge = UI.Border(b, look.edge or UI.COPPER, look.edge and 1 or 0.8)
    local rim = look.rim and innerBorder(b, look.rim, 0.55, "ARTWORK")
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1)
    hl:SetColorTexture(1, 0.9, 0.6, 0.10)
    local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("LEFT", 4, 0); fs:SetPoint("RIGHT", -4, 0)
    fs:SetWordWrap(false)
    b:SetFontString(fs)
    local normal = GameFontHighlightSmall
    b:SetNormalFontObject(normal)
    b:SetHighlightFontObject(GameFontHighlightSmall)
    b:SetDisabledFontObject(GameFontDisableSmall)
    b:SetPushedTextOffset(1, -1)
    local function paintEdge(self)
        if not look.edge then return end
        if self.on then paint(edge, look.onEdge, 1)
        elseif self.hover and UI.look == "modern" then paint(edge, UI.COPPER, 1)
        else paint(edge, look.edge, 1) end
    end
    function b:SetOn(on)
        self.on = on and true or false
        self.bgOn:SetShown(self.on)
        self.bgOff:SetShown(not self.on)
        if rim then for _, x in ipairs(rim) do x:SetShown(not self.on) end end
        paintEdge(self)
    end
    if UI.look == "modern" then
        b:HookScript("OnEnter", function(self) self.hover = true; paintEdge(self) end)
        b:HookScript("OnLeave", function(self) self.hover = nil; paintEdge(self) end)
    end
    b:SetScript("OnEnable", function(self) self.bgOn:SetAlpha(1); self.bgOff:SetAlpha(1) end)
    b:SetScript("OnDisable", function(self) self.bgOn:SetAlpha(0.4); self.bgOff:SetAlpha(0.6) end)
    b:SetOn(style == "on")
    b:SetText(text or "")
    b:SetScript("OnClick", function(self, button) if onClick then onClick(self, button) end end)
    return b
end

-- A dark inset pane with a black edge and a faint copper inner edge (sections inside a window).
-- Soft: flat and darker with one quiet edge.
function UI.Well(parent)
    local f = CreateFrame("Frame", nil, parent)
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    if UI.look == "modern" then
        bg:Hide()
        softPane(f, 6, { 0.04, 0.03, 0.035, 0.30 }, 0.07)
    else
        bg:SetColorTexture(0.016, 0.012, 0.008, 0.72)
        UI.Border(f, { 0, 0, 0 }, 1)
        innerBorder(f, UI.COPPER, 0.22)
    end
    return f
end

-- A card: a lighter pane for one item of a grid (the Encore window's modules, the setup window's looks and module
-- rows). UI.Card(f, warm) paints an existing frame or button; warm = a faint gold fill (the Encore Essentials card).
-- f:SetPicked(on) gives the card the copper edge of a picked card.
local CARD = {
    modern = { fill = { 1, 0.95, 0.92, 0.035 }, warm = { 0.93, 0.83, 0.64, 0.05 }, edge = MODERN_EDGE, edgeA = 0.10 },
    encore = { fill = { 0, 0, 0, 0.32 }, warm = { 0.85, 0.69, 0.47, 0.07 }, edge = { 0.85, 0.69, 0.47 }, edgeA = 0.22 },
}
local PICKED = { 0.85, 0.69, 0.47 }
function UI.Card(f, warm)
    local look = CARD[UI.look] or CARD.encore
    local fill = warm and look.warm or look.fill
    if UI.look == "modern" then
        softPane(f, 8, fill, look.edgeA)
    else
        local bg = f:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(fill[1], fill[2], fill[3], fill[4])
        UI.Border(f, look.edge, look.edgeA)
    end
    function f:SetPicked(on)
        if on then self:SetBorderColor(PICKED, 0.75) else self:SetBorderColor(look.edge, look.edgeA) end
    end
    return f
end

-- A small round dot in a status colour, beside a status line. UI.Dot(parent) -> texture with :SetTone(tone),
-- tone "good" (green), "bad" (red) or anything else (dim).
UI.TONES = { good = UI.GREEN, bad = { 1, 0.35, 0.30 } }
function UI.ToneColor(tone) return UI.TONES[tone] or UI.DIM end
function UI.Dot(parent)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetSize(7, 7)
    t:SetTexture(CORNER) -- the whole disc
    function t:SetTone(tone)
        local c = UI.ToneColor(tone)
        self:SetVertexColor(c[1], c[2], c[3], 1)
    end
    t:SetTone()
    return t
end

-- An on/off switch: a green track with the knob on the right when on, a dark one with the knob on the left when off.
-- UI.Switch(parent, onClick) -> button with :SetOn(on) and :SetLocked(locked); onClick(self) runs on a click unless
-- the switch is locked (a module that is always on, or one that can't load while another is off).
local SWITCH_ON = { modern = { 0.31, 0.63, 0.27, 0.85 }, encore = { 0.31, 0.63, 0.27, 0.85 } }
function UI.Switch(parent, onClick)
    local s = CreateFrame("Button", nil, parent)
    s:SetSize(38, 20)
    local track, setEdge
    local knob = CreateFrame("Frame", nil, s)
    knob:SetSize(16, 16)
    if UI.look == "modern" then
        track = UI.Round(s, 10, nil, "BACKGROUND", 0)
        local edge = UI.RoundEdge(s, 10, nil, "BORDER", 0)
        setEdge = function(c, a) edge:SetColor(c[1], c[2], c[3], a) end
        UI.Round(knob, 8, { 0.93, 0.89, 0.83, 1 }, "ARTWORK", 0)
    else
        local t = s:CreateTexture(nil, "BACKGROUND")
        t:SetAllPoints()
        t:SetColorTexture(1, 1, 1, 1)
        track = { SetColor = function(_, r, g, b, a) t:SetVertexColor(r, g, b, a) end }
        UI.Border(s, { 1, 1, 1 }, 0.14)
        setEdge = function(c, a) s:SetBorderColor(c, a) end
        local k = knob:CreateTexture(nil, "ARTWORK")
        k:SetAllPoints()
        UI.Fade(k, "VERTICAL", 0.74, 0.70, 0.64, 1, 0.96, 0.93, 0.88, 1)
    end
    local onColour = SWITCH_ON[UI.look] or SWITCH_ON.encore
    function s:SetOn(on)
        self.on = on and true or false
        if self.on then
            track:SetColor(onColour[1], onColour[2], onColour[3], onColour[4])
            setEdge({ 0.55, 0.90, 0.47 }, 0.6)
        else
            track:SetColor(0, 0, 0, 0.55)
            setEdge({ 1, 1, 1 }, 0.14)
        end
        knob:ClearAllPoints()
        knob:SetPoint("LEFT", self.on and 20 or 2, 0)
    end
    function s:SetLocked(locked)
        self.locked = locked and true or false
        self:SetAlpha(self.locked and 0.55 or 1)
    end
    s:SetScript("OnClick", function(self)
        if self.locked then return end
        if onClick then onClick(self) end
    end)
    s:SetOn(false)
    return s
end

-- The teal gem in a copper setting that sits on the corner of every Encore window.
-- Soft: no gem (the frame is returned hidden).
function UI.Gem(parent, point, x, y)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(18, 18)
    f:SetPoint("CENTER", parent, point, x, y)
    f:SetFrameLevel(parent:GetFrameLevel() + 30)
    if UI.look == "modern" then
        f:Hide()
        return f
    end
    local sizes = { { 15, 0, 0, 0 }, { 13, UI.COPPER[1], UI.COPPER[2], UI.COPPER[3] }, { 9, UI.TEAL[1], UI.TEAL[2], UI.TEAL[3] } }
    for i, sz in ipairs(sizes) do
        local t = f:CreateTexture(nil, "OVERLAY", nil, i)
        t:SetColorTexture(sz[2], sz[3], sz[4], 1)
        t:SetSize(sz[1], sz[1])
        t:SetPoint("CENTER")
        if t.SetRotation then t:SetRotation(math.rad(45)) end
    end
    local shine = f:CreateTexture(nil, "OVERLAY", nil, 5)
    shine:SetColorTexture(0.75, 1, 1, 0.9)
    shine:SetSize(3, 3)
    shine:SetPoint("CENTER", -1.5, 1.5)
    if shine.SetRotation then shine:SetRotation(math.rad(45)) end
    return f
end

UI.MEDIA = "Interface\\AddOns\\EncoreEssentials\\Media\\"
UI.CREST = UI.MEDIA .. "encore-crest"
CORNER, RING = UI.MEDIA .. "soft-corner", UI.MEDIA .. "soft-ring"

---------------------------------------------------------------------------
-- The Encore mark: the corner medallion (ring, four points, the ribbon infinity) at 5%, in the bottom right of
-- every large window and cut by its edge (Det 2026-12-01). It sits on top of the window's background layer, so the
-- Encore background texture still shows, and under everything else. Shown while the window is at
-- least 700 x 420; it follows the window's size.
---------------------------------------------------------------------------
UI.MARK = UI.MEDIA .. "encore-mark"
local MARK_W, MARK_H, MARK_A = 700, 420, 0.05
function UI.Mark(f, inset)
    if f.encoreMark then return f.encoreMark end
    inset = inset or 3
    local t = f:CreateTexture(nil, "BACKGROUND", nil, 7)
    t:SetTexture(UI.MARK)
    t:SetVertexColor(UI.GOLD[1], UI.GOLD[2], UI.GOLD[3], MARK_A)
    t:SetPoint("BOTTOMRIGHT", -inset, inset)
    f.encoreMark = t
    local function place()
        local w, h = f:GetWidth() or 0, f:GetHeight() or 0
        if w < MARK_W or h < MARK_H then t:Hide() return end
        -- the medallion is 0.95 x the window's height, pushed 20% past the right edge and 24% past the bottom
        local s = h * 0.95
        local u0 = math.max(0, 0.8 * s - w + inset) -- mark units cut off on the left (only in very tall windows)
        local u1, v1 = 0.8 * s - inset, 0.76 * s - inset
        t:SetSize(u1 - u0, v1)
        t:SetTexCoord(u0 / s, u1 / s, 0, v1 / s)
        t:Show()
    end
    place()
    if f.HookScript then f:HookScript("OnSizeChanged", place) end
    return t
end

---------------------------------------------------------------------------
-- Side tabs: square icon tabs outside a window's edge, like the spellbook's skill-line tabs. Each icon gets a frame
-- of its own that covers the black edge baked into the game's icons, one per look; the picked tab sticks out
-- further and its frame glows. UI.SideTab(parent, icon, title, onClick) -> button with :SetOn(on).
-- Anchor it with its window-side edge tucked 4 units under the window (side = "LEFT" or "RIGHT": which side of the
-- window it sits on).
---------------------------------------------------------------------------
UI.ICON_MASK, UI.ICON_FRAME = UI.MEDIA .. "icon-mask", UI.MEDIA .. "icon-frame"
local TAB_FRAME = {
    modern = { body = { 0.13, 0.12, 0.125, 1 }, ring = { 0.155, 0.14, 0.145 }, line = { 0.93, 0.83, 0.64, 0.85 }, off = { 0.88, 0.79, 0.66, 0.20 }, glow = { 0.93, 0.83, 0.64 } },
    encore = { body = { 0.055, 0.045, 0.05, 1 }, ring = { 0.03, 0.025, 0.03 }, line = { 0.85, 0.69, 0.47, 1 }, off = { 0.43, 0.35, 0.25, 1 }, glow = { 0.85, 0.69, 0.47 } },
}
function UI.SideTab(parent, icon, title, onClick, side)
    local look = TAB_FRAME[UI.look] or TAB_FRAME.encore
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(50, 50)
    b.side = side or "LEFT"
    if UI.look == "modern" then
        UI.Round(b, 8, look.body, "BACKGROUND", 0)
        UI.RoundEdge(b, 8, { MODERN_EDGE[1], MODERN_EDGE[2], MODERN_EDGE[3], SOFT_EDGE_A }, "BORDER", 0)
    else
        local bg = b:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(look.body[1], look.body[2], look.body[3], 1)
        UI.Border(b, { 0, 0, 0 }, 1)
        b.edge = innerBorder(b, { 0.29, 0.22, 0.16 }, 1)
    end
    -- the icon, cut to a rounded square by the mask, so the game's own black icon edge never shows
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(36, 36)
    b.icon:SetPoint("CENTER", b.side == "LEFT" and -2 or 2, 0)
    b.icon:SetTexture(icon)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if b.CreateMaskTexture and b.icon.AddMaskTexture then
        local mask = b:CreateMaskTexture()
        mask:SetTexture(UI.ICON_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(b.icon)
        b.icon:AddMaskTexture(mask)
    end
    b.frame = b:CreateTexture(nil, "OVERLAY", nil, 1)
    b.frame:SetTexture(UI.ICON_FRAME)
    b.frame:SetPoint("TOPLEFT", b.icon, -1, 1); b.frame:SetPoint("BOTTOMRIGHT", b.icon, 1, -1)
    b.glow = b:CreateTexture(nil, "OVERLAY", nil, 0)
    b.glow:SetTexture(UI.ICON_MASK)
    b.glow:SetPoint("TOPLEFT", b.icon, -4, 4); b.glow:SetPoint("BOTTOMRIGHT", b.icon, 4, -4)
    b.glow:SetVertexColor(look.glow[1], look.glow[2], look.glow[3], 0.28)
    b.glow:SetBlendMode("ADD")
    b.dim = b:CreateTexture(nil, "ARTWORK", nil, 1)
    b.dim:SetAllPoints(b.icon)
    b.dim:SetColorTexture(0, 0, 0, 0.28)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(b.icon)
    hl:SetColorTexture(1, 1, 1, 0.10)
    function b:SetOn(on)
        self.on = on and true or false
        local c = self.on and look.line or look.off
        self.frame:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
        self.glow:SetShown(self.on)
        self.dim:SetShown(not self.on)
        self:SetWidth(self.on and 54 or 50)
    end
    b:SetOn(false)
    if title then UI.Tooltip(b, title) end
    b:SetScript("OnClick", function(self, button) if onClick then onClick(self, button) end end)
    return b
end

---------------------------------------------------------------------------
-- Module toggle: a module's painted round medallion as an on/off button on a game window (the Encore-Professions
-- guide on the profession window, the Stonks graph on the auction house). Off: grey and dim. On: full colour with a
-- gold ring and a soft halo round it (Soft: a paler, quieter sand ring). Hover brightens the medallion.
-- UI.ModuleToggle(parent, icon, size) -> button with :SetOn(on); the caller sets OnClick and the tooltip.
---------------------------------------------------------------------------
UI.GLOW = UI.MEDIA .. "soft-glow"
local TOGGLE_HALO = {
    encore = { ring = 0.95, glow = 0.55 },
    modern = { ring = 0.70, glow = 0.35 },
}
function UI.ModuleToggle(parent, icon, size)
    size = size or 36
    local look = TOGGLE_HALO[UI.look] or TOGGLE_HALO.encore
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    -- the halo: a soft glow behind, a thin ring just outside the medallion's edge (soft-ring's line is 1/16 of its size)
    b.glow = b:CreateTexture(nil, "BACKGROUND")
    b.glow:SetTexture(UI.GLOW)
    b.glow:SetSize(size * 1.6, size * 1.6)
    b.glow:SetPoint("CENTER")
    b.glow:SetBlendMode("ADD")
    b.ring = b:CreateTexture(nil, "BORDER")
    b.ring:SetTexture(UI.MEDIA .. "soft-ring")
    b.ring:SetSize(size + 6, size + 6)
    b.ring:SetPoint("CENTER")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexture(icon)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetTexture(icon)
    hl:SetBlendMode("ADD")
    hl:SetAlpha(0.3)
    function b:SetOn(on)
        self.on = on and true or false
        -- UI.GOLD is the look's own gold (sand in Soft): SetLook changes it in place
        self.ring:SetVertexColor(UI.GOLD[1], UI.GOLD[2], UI.GOLD[3], look.ring)
        self.glow:SetVertexColor(UI.GOLD[1], UI.GOLD[2], UI.GOLD[3], look.glow)
        self.ring:SetShown(self.on)
        self.glow:SetShown(self.on)
        self.icon:SetDesaturated(not self.on)
        if self.on then self.icon:SetVertexColor(1, 1, 1, 1) else self.icon:SetVertexColor(0.6, 0.6, 0.6, 0.85) end
    end
    b:SetOn(false)
    return b
end

-- The Encore frame on a PortraitFrameTemplate frame: the module's icon in the portrait (the Encore crest unless
-- given), the frame tinted copper, the gem in the bottom corner.
-- Soft hides the frame art and draws a rounded warm panel with a slim title bar and the module icon in a round
-- medallion over the top-left corner, the title beside it.
-- frame.title is the title text, so frame.title:SetText() works on every Encore window.
local function modernClose(button)
    for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do
        local t = button[get] and button[get](button)
        if t then t:SetAlpha(0) end
    end
    local lines = {}
    for i, angle in ipairs({ 45, -45 }) do
        local l = button:CreateTexture(nil, "OVERLAY")
        l:SetSize(14, 1.5)
        l:SetPoint("CENTER")
        l:SetColorTexture(UI.DIM[1], UI.DIM[2], UI.DIM[3], 1)
        if l.SetRotation then l:SetRotation(math.rad(angle)) end
        lines[i] = l
    end
    button:HookScript("OnEnter", function() for _, l in ipairs(lines) do l:SetColorTexture(1, 0.42, 0.36, 1) end end)
    button:HookScript("OnLeave", function() for _, l in ipairs(lines) do l:SetColorTexture(UI.DIM[1], UI.DIM[2], UI.DIM[3], 1) end end)
end

-- The Soft medallion: its size, and how far it sticks out past the window's top and left edges
local MEDALLION, MEDALLION_OUT = 62, 16 -- its centre 15 units in from the top and left edges (Det 2026-12-02)
-- Where content may start beside it (left) and under it (top), for windows that lay out their own tops
UI.SOFT_LEFT, UI.SOFT_TOP = MEDALLION - MEDALLION_OUT + 8, MEDALLION - MEDALLION_OUT + 6
local function modernFrame(f, icon)
    for _, key in ipairs({ "NineSlice", "PortraitContainer", "PortraitButton", "Bg", "TopTileStreaks", "TitleBg" }) do
        local region = f[key]
        if type(region) == "table" and region.Hide then region:Hide() end
    end
    local portrait = f.GetPortrait and f:GetPortrait() or f.portrait
    if portrait and portrait.Hide then portrait:Hide() end
    -- Soft: a warm dark pane with rounded corners, a hairline inside a faint black outline, a lighter title bar
    UI.Round(f, 9, { 0, 0, 0, 0.5 }, "BACKGROUND", -8, -1)
    UI.Round(f, 8, { 0.125, 0.10, 0.084, 0.95 }, "BACKGROUND", -7)
    UI.RoundEdge(f, 8, { MODERN_EDGE[1], MODERN_EDGE[2], MODERN_EDGE[3], 0.13 }, "BORDER", 0)
    local tint = { 0.88, 0.79, 0.66, 0.05 }
    local bar = UI.Round(f, 8, tint, "BORDER", 1, 1)
    -- the bar is the top 27 units: its lower corners are squared off by a band of the same tint
    for i = 3, 4 do bar.parts[i]:ClearAllPoints() end
    bar.parts[3]:SetPoint("TOPLEFT", 1, -19); bar.parts[4]:SetPoint("TOPRIGHT", -1, -19)
    for i = 3, 4 do bar.parts[i]:SetTexture(nil); bar.parts[i]:SetColorTexture(1, 1, 1, 1); bar.parts[i]:SetVertexColor(tint[1], tint[2], tint[3], tint[4]) end
    local line = f:CreateTexture(nil, "BORDER", nil, 2)
    line:SetPoint("TOPLEFT", 1, -27); line:SetPoint("TOPRIGHT", -1, -27)
    line:SetHeight(1)
    line:SetColorTexture(tint[1], tint[2], tint[3], 0.10)
    -- The module icon as a round medallion over the top-left corner, as big as the portrait in the Encore look and
    -- sticking out of the window by the same amount on the top and the left (Det 2026-12-02). Its own frame, so it
    -- draws over the window's panes.
    local m = CreateFrame("Frame", nil, f)
    m:SetSize(MEDALLION, MEDALLION)
    m:SetPoint("TOPLEFT", -MEDALLION_OUT, MEDALLION_OUT)
    m:SetFrameLevel((f:GetFrameLevel() or 1) + 20)
    local function disc(layer, sub, size, colour)
        local t = m:CreateTexture(nil, layer, nil, sub)
        t:SetTexture(CORNER)
        t:SetSize(size, size)
        t:SetPoint("CENTER", 0, size > MEDALLION + 2 and -2 or 0)
        t:SetVertexColor(colour[1], colour[2], colour[3], colour[4])
        return t
    end
    -- the module icons carry their own gold rim (Det's upscaled set), so only a soft shadow goes under the icon
    disc("BACKGROUND", 0, MEDALLION + 6, { 0, 0, 0, 0.45 })
    f.titleIcon = m:CreateTexture(nil, "ARTWORK")
    f.titleIcon:SetAllPoints()
    f.titleIcon:SetTexture(icon or UI.CREST)
    f.medallion = m
    f.title:ClearAllPoints()
    f.title:SetPoint("LEFT", f, "TOPLEFT", MEDALLION - MEDALLION_OUT + 8, -14)
    f.title:SetPoint("RIGHT", f, "TOPRIGHT", -64, -14)
    f.title:SetJustifyH("LEFT")
    UI.TitleFont(f.title, 14)
    -- titles in capitals; colour codes keep their lower-case letters
    local setText = f.title.SetText
    f.title.SetText = function(self, text)
        if type(text) == "string" then text = text:upper():gsub("|C(%x%x%x%x%x%x%x%x)", "|c%1"):gsub("|R", "|r") end
        return setText(self, text)
    end
    if f.CloseButton then modernClose(f.CloseButton) end
end

local PORTRAIT_UP = 2
function UI.Skin(f, icon, dark)
    -- The frame's own background, as Encore-DB has it; dark = true lays a dark brown one over it (the profession
    -- window's darkness, for panels beside it).
    if dark then
        local bg = f:CreateTexture(nil, "BACKGROUND", nil, 2)
        bg:SetPoint("TOPLEFT", 4, -22); bg:SetPoint("BOTTOMRIGHT", -4, 4)
        bg:SetColorTexture(0.20, 0.16, 0.12, 0.95)
        f.encoreBg = bg
    end
    f.title = (f.GetTitleText and f:GetTitleText()) or (f.TitleContainer and f.TitleContainer.TitleText) or f.TitleText
    if not f.title then
        f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        f.title:SetPoint("TOP", 0, -5)
    end
    UI.Mark(f)
    if UI.look == "modern" then
        modernFrame(f, icon)
        return
    end
    local portrait = f.GetPortrait and f:GetPortrait() or f.portrait
    if portrait then
        portrait:SetTexture(icon or UI.CREST)
        portrait:SetTexCoord(0, 1, 0, 1)
        -- The Encore icons carry their own round rim; centre it in the ring of the frame art (measured on Det's
        -- 2026-12-02 screenshot: 2 units above the game's portrait slot)
        if not f.encorePortraitMoved and portrait.GetPoint then
            local points = {}
            for i = 1, (portrait.GetNumPoints and portrait:GetNumPoints() or 1) do points[i] = { portrait:GetPoint(i) } end
            if points[1] and points[1][1] then
                for _, pt in ipairs(points) do portrait:SetPoint(pt[1], pt[2], pt[3], pt[4] or 0, (pt[5] or 0) + PORTRAIT_UP) end
                f.encorePortraitMoved = true
            end
        end
    end
    if f.NineSlice then
        for _, region in ipairs({ f.NineSlice:GetRegions() }) do
            if region.SetVertexColor then region:SetVertexColor(1, 0.74, 0.5) end
        end
    end
    f.gem = UI.Gem(f, "BOTTOMLEFT", 3, 3)
end

-- Buttons on a window's title bar or corner (cogwheel, resize grip, title-bar tabs) stay above the window's border:
-- when a window is raised the client resets child frame levels, which let the border art (NineSlice) draw over
-- them, so they still took the mouse but looked invisible. UI.KeepOnTop(window, button) registers one.
function UI.KeepOnTop(f, button)
    if not f.encoreOnTop then
        local list = {}
        f.encoreOnTop = list
        local function lift()
            local level = f:GetFrameLevel() + 40
            if f.NineSlice then level = math.max(level, f.NineSlice:GetFrameLevel() + 5) end
            if f.CloseButton then level = math.max(level, f.CloseButton:GetFrameLevel()) end
            for _, b in ipairs(list) do b:SetFrameLevel(level) end
        end
        f.encoreLift = lift
        f:HookScript("OnShow", lift)
        f:HookScript("OnMouseDown", lift) -- a click raises the window
        hooksecurefunc(f, "Raise", lift)
        hooksecurefunc(f, "SetFrameLevel", lift)
    end
    if button then f.encoreOnTop[#f.encoreOnTop + 1] = button end
    f.encoreLift()
end

-- The resize grip of every resizable Encore window, bottom right. Sized by hand from the cursor: the client's
-- StartSizing() snaps some frames straight to their maximum size. The top-left corner stays put (unless
-- o.anchored() says the window is anchored to another one), so only the bottom-right edge follows the cursor.
-- o = { minW, minH, onStart(), onStop(w, h), anchored() }
function UI.ResizeGrip(f, o)
    local grip = CreateFrame("Button", nil, f)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -5, 5)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    UI.KeepOnTop(f, grip)
    local sizing
    local function cursor()
        local x, y = GetCursorPosition()
        local sc = f:GetEffectiveScale()
        return x / sc, y / sc
    end
    local function stop()
        if not sizing then return end
        sizing = nil
        grip:SetScript("OnUpdate", nil)
        if o.onStop then o.onStop(math.floor(f:GetWidth() + 0.5), math.floor(f:GetHeight() + 0.5)) end
    end
    grip:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" then return end
        if o.onStart then o.onStart() end
        local left, top = f:GetLeft(), f:GetTop()
        if not left or not top then return end
        if not (o.anchored and o.anchored()) then
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
        end
        local ratio = UIParent:GetEffectiveScale() / f:GetEffectiveScale()
        local cx, cy = cursor()
        sizing = {
            x = cx, y = cy, w = f:GetWidth(), h = f:GetHeight(),
            maxW = math.max(o.minW, UIParent:GetWidth() * ratio - left),
            maxH = math.max(o.minH, top),
        }
        grip:SetScript("OnUpdate", function()
            if not IsMouseButtonDown("LeftButton") then return stop() end
            local x, y = cursor()
            f:SetSize(math.min(sizing.maxW, math.max(o.minW, sizing.w + (x - sizing.x))),
                math.min(sizing.maxH, math.max(o.minH, sizing.h + (sizing.y - y))))
        end)
    end)
    grip:SetScript("OnMouseUp", stop)
    grip:SetScript("OnHide", stop)
    grip:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        GameTooltip:SetText(ns.L.UI_RESIZE)
        GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return grip
end

-- A cogwheel left of the close button that opens a window's options. tip: tooltip text; onClick(button).
function UI.Cog(f, tip, onClick, texture)
    local cog = CreateFrame("Button", nil, f)
    cog:SetSize(18, 18)
    if f.CloseButton then cog:SetPoint("RIGHT", f.CloseButton, "LEFT", -2, 0) else cog:SetPoint("TOPRIGHT", -30, -4) end
    local function art(layer)
        local t = cog:CreateTexture(nil, layer, nil, 7)
        t:SetAllPoints()
        -- A bundled texture: the client's own gear atlases don't render on every client version.
        if not texture or t:SetTexture(texture) == false then
            t:SetTexture("Interface\\Icons\\Trade_Engineering")
            t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        end
        return t
    end
    art("OVERLAY")
    local lit = art("HIGHLIGHT")
    lit:SetBlendMode("ADD")
    lit:SetAlpha(0.5)
    cog:SetScript("OnClick", function(self) onClick(self) end)
    cog:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        GameTooltip:SetText(tip)
        GameTooltip:Show()
    end)
    cog:SetScript("OnLeave", function() GameTooltip:Hide() end)
    UI.KeepOnTop(f, cog)
    return cog
end

-- UI.Window{ name = "GlobalName", title = "Title", width = 400, height = 300, icon = texture path }
-- A movable Encore window with a close button and Escape to close. Put things in window.content; window.header is
-- the strip beside the portrait, under the title.
-- The big module windows (Encore-DB, Encore-Stonks, the Encore-PvP / Encore-Professions feature window) pass more:
--   saved = table        keeps size = { w, h } and point = { point, relPoint, x, y } there
--   minW, minH           resizable down to this size, with the shared grip (UI.ResizeGrip)
--   bare = true          no well/content pane: the module lays out its own panes
--   strata               default "DIALOG"
--   onMoved(), onResized(w, h)
--   cog = { tip, onClick(button), texture }
-- window:SavePosition(), window:RestorePosition(defaultX) and window:ResetSize() work on the saved table.
function UI.Window(o)
    local f = CreateFrame("Frame", o.name, UIParent, "PortraitFrameTemplate")
    f:Hide()
    local saved = o.saved
    if saved then
        local size = type(saved.size) == "table" and saved.size or {}
        f:SetSize(math.max(o.minW or 0, tonumber(size[1]) or o.width or 400),
            math.max(o.minH or 0, tonumber(size[2]) or o.height or 300))
    else
        f:SetSize(o.width or 400, (o.height or 300) + 16)
    end
    if f.SetDontSavePosition then f:SetDontSavePosition(true) end
    f:SetFrameStrata(o.strata or "DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")

    function f:SavePosition()
        if not saved or self.docked then return end -- docked: anchored to another window, not a free position
        local point, _, relPoint, x, y = self:GetPoint(1)
        if point then saved.point = { point, relPoint, x, y } end
    end
    function f:RestorePosition(defaultX)
        self:ClearAllPoints()
        local p = saved and saved.point
        if type(p) == "table" and p[1] then
            self:SetPoint(p[1], UIParent, p[2] or p[1], p[3] or 0, p[4] or 0)
        elseif saved then
            self:SetPoint("CENTER", UIParent, "CENTER", defaultX or 0, 0)
        else
            self:SetPoint("CENTER", 0, o.y or 80)
        end
    end
    function f:ResetSize()
        if saved then saved.size, saved.point = nil, nil end
        self:SetSize(o.width or 400, o.height or 300)
        self:RestorePosition()
    end
    f:RestorePosition(o.defaultX)
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        self.docked = nil
        self:SavePosition()
        if o.onMoved then o.onMoved() end
    end)

    UI.Skin(f, o.icon)
    f.title:SetText(o.title or "")
    if f.CloseButton then f.CloseButton:SetScript("OnClick", function() f:Hide() end) end
    f.closeButton = f.CloseButton
    UI.KeepOnTop(f)
    if o.cog then f.cog = UI.Cog(f, o.cog.tip, o.cog.onClick, o.cog.texture) end

    if o.minW then
        f:SetResizable(true)
        if f.SetResizeBounds then f:SetResizeBounds(o.minW, o.minH)
        elseif f.SetMinResize then f:SetMinResize(o.minW, o.minH) end
        f.grip = UI.ResizeGrip(f, {
            minW = o.minW, minH = o.minH, onStart = o.onResizeStart,
            anchored = function() return f.docked end,
            onStop = function(w, h)
                if saved then saved.size = { w, h } end
                f:SavePosition()
                if o.onResized then o.onResized(w, h) end
            end,
        })
    end

    f.header = CreateFrame("Frame", nil, f)
    f.header:SetPoint("TOPLEFT", UI.TitleInset(66), -28)
    f.header:SetPoint("TOPRIGHT", -14, -28)
    f.header:SetHeight(26)

    if not o.bare then
        -- The content sits in a dark pane, as in Encore-DB
        f.well = UI.Well(f)
        f.well:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -56)
        f.well:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 8)
        f.content = CreateFrame("Frame", nil, f.well)
        f.content:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -60)
        f.content:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 14)
    end

    if o.name then tinsert(UISpecialFrames, o.name) end
    return f
end

-- Side list rows (category trees in Encore-DB, Encore-Stonks and the feature window), Encore-DB's look: gold headings with
-- the copper +/- box, light entries, a gold fade with a gold bar on the left for the selected entry.
-- UI.NavRow(button) builds it once; UI.NavSet(button, { text, head, open, selected, indent, dim }) fills it.
function UI.NavRow(row)
    if row.nav then return row end
    row.nav = true
    -- Soft: a flat sand wash with a sand bar, the +/- as plain text.
    local look = UI.look
    row.sel = row:CreateTexture(nil, "BACKGROUND")
    row.sel:SetAllPoints()
    if look == "modern" then
        row.sel:SetColorTexture(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 0.14)
    else
        UI.Fade(row.sel, "HORIZONTAL", 1, 0.82, 0, 0.30, 1, 0.82, 0, 0)
    end
    row.selBar = row:CreateTexture(nil, "ARTWORK")
    row.selBar:SetPoint("TOPLEFT"); row.selBar:SetPoint("BOTTOMLEFT"); row.selBar:SetWidth(2)
    local bar = look == "modern" and UI.COPPER or UI.GOLD
    row.selBar:SetColorTexture(bar[1], bar[2], bar[3], 1)
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    if look == "modern" then
        hl:SetColorTexture(1, 1, 1, 0.04)
    else
        UI.Fade(hl, "HORIZONTAL", 1, 0.82, 0, 0.16, 1, 0.82, 0, 0)
    end
    row.pmEdge = row:CreateTexture(nil, "ARTWORK", nil, 1)
    row.pmEdge:SetSize(14, 14)
    row.pmEdge:SetPoint("LEFT", 4, 0)
    row.pmFill = row:CreateTexture(nil, "ARTWORK", nil, 2)
    row.pmFill:SetSize(12, 12)
    row.pmFill:SetPoint("CENTER", row.pmEdge)
    row.pmEdge:SetColorTexture(0.79, 0.47, 0.18, look == "modern" and 0 or 1)
    UI.Fade(row.pmFill, "VERTICAL", 0.14, 0.08, 0.04, 1, 0.36, 0.23, 0.11, 1)
    if look == "modern" then row.pmFill:SetAlpha(0) end
    row.pmText = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.pmText:SetPoint("CENTER", row.pmEdge, "CENTER", 0, 1)
    row.label = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(false)
    row.label:SetPoint("LEFT", 22, 0)
    row.label:SetPoint("RIGHT", -4, 0)
    return row
end

function UI.NavSet(row, o)
    UI.NavRow(row)
    local head = o.head and true or false
    row.pmEdge:SetShown(head); row.pmFill:SetShown(head); row.pmText:SetShown(head)
    row.pmText:SetText(o.open and "-" or "+")
    if UI.look == "modern" then UI.Color(row.pmText, UI.COPPER) end
    row.sel:SetShown(o.selected == true); row.selBar:SetShown(o.selected == true)
    row.label:SetFontObject(head and "GameFontNormal" or "GameFontHighlight")
    if o.dim then
        UI.Color(row.label, UI.DIM)
    elseif head then
        UI.Color(row.label, UI.look == "modern" and UI.COPPER or UI.GOLD)
    elseif o.selected then
        row.label:SetTextColor(1, 1, 1)
    else
        UI.Color(row.label, o.colour or UI.INK)
    end
    row.label:ClearAllPoints()
    row.label:SetPoint("LEFT", (head and 24 or 22) + (o.indent or 0), 0)
    row.label:SetPoint("RIGHT", -4, 0)
    row.label:SetText(o.text or "")
end

-- A dropdown in the Encore look: a dark box with the current choice and a gold arrow; click for a menu.
-- choices = { { value, label }, ... }. label (optional) is shown at the left of the frame.
-- f:SetValue(v) shows a value without calling onChange; f:SetLocked(locked).
function UI.Choice(parent, label, choices, onChange, width)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(300, 24)
    f.label = UI.Text(f, "GameFontHighlightSmall", label or "")
    f.label:SetPoint("LEFT")
    local b = CreateFrame("Button", nil, f)
    f.button = b
    b:SetSize(width or 170, 22)
    b:SetPoint("RIGHT")
    UI.Panel(b, 0.95)
    b.text = UI.Text(b, "GameFontHighlightSmall", "")
    b.text:SetPoint("LEFT", 6, 0)
    b.text:SetPoint("RIGHT", -16, 0)
    b.text:SetWordWrap(false)
    local arrow = UI.Text(b, "GameFontNormalSmall", "v", UI.look == "modern" and UI.COPPER or UI.GOLD)
    arrow:SetPoint("RIGHT", -5, 0)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1)
    hl:SetColorTexture(1, 0.9, 0.6, 0.10)
    function f:SetValue(v)
        self.current = v
        for _, c in ipairs(choices) do
            if c[1] == v then b.text:SetText(c[2]) return end
        end
        b.text:SetText(tostring(v))
    end
    local function pick(v)
        f:SetValue(v)
        if onChange then onChange(v) end
    end
    b:SetScript("OnClick", function(self)
        if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(self, function(_, root)
                for _, c in ipairs(choices) do
                    root:CreateRadio(c[2], function() return f.current == c[1] end, function() pick(c[1]) end)
                end
            end)
        else
            -- No menu API: step to the next choice.
            local idx = 1
            for i, c in ipairs(choices) do if c[1] == f.current then idx = i end end
            pick(choices[idx % #choices + 1][1])
        end
    end)
    function f:SetLocked(locked)
        b:SetEnabled(not locked)
        UI.Color(self.label, locked and UI.DIM or UI.INK)
        b:SetAlpha(locked and 0.5 or 1)
    end
    return f
end

-- A row of tabs in the game's tab shape with the Encore copper edge, for pages of one window (Encore-Professions'
-- Levelling guide and Selling guide). labels = { "First", "Second", ... }; onSelect(index) runs on a click.
-- row:Select(i) shows a tab as picked without calling onSelect; row.tabs[i] are the buttons. Anchor the row by
-- its BOTTOMLEFT: picked tabs stand 3 units taller and reach down over the frame's edge.
function UI.Tabs(parent, labels, onSelect)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(10, 28)
    row.tabs = {}
    local x = 0
    for i, label in ipairs(labels) do
        local b = CreateFrame("Button", nil, row)
        b.index = i
        b.bg = b:CreateTexture(nil, "BACKGROUND")
        b.bg:SetPoint("TOPLEFT", 1, -1); b.bg:SetPoint("BOTTOMRIGHT", -1, 0)
        b.bgOff = b:CreateTexture(nil, "BACKGROUND")
        b.bgOff:SetPoint("TOPLEFT", 1, -1); b.bgOff:SetPoint("BOTTOMRIGHT", -1, 1)
        fade(b.bg, { 0.16, 0.11, 0.07 }, { 0.32, 0.22, 0.12 })
        fade(b.bgOff, { 0.06, 0.04, 0.03 }, { 0.15, 0.11, 0.08 })
        b.edge = UI.Border(b, UI.COPPER, 0.8)
        if UI.look == "modern" then
            -- Modern: underlined words, no tab shapes
            b.bg:SetAlpha(0); b.bgOff:SetAlpha(0)
            for _, e in ipairs(b.edge) do e:SetAlpha(0) end
            b.under = b:CreateTexture(nil, "ARTWORK")
            b.under:SetPoint("BOTTOMLEFT", 6, 0); b.under:SetPoint("BOTTOMRIGHT", -6, 0)
            b.under:SetHeight(2)
            b.under:SetColorTexture(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 1)
        end
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1)
        hl:SetColorTexture(1, 0.9, 0.6, 0.08)
        b.text = UI.Text(b, "GameFontNormal", label)
        b.text:SetPoint("CENTER", 0, -1)
        b.text:SetJustifyH("CENTER")
        local w = math.max(96, math.floor((b.text:GetStringWidth() or 80) + 28))
        b:SetWidth(w)
        b:SetPoint("BOTTOMLEFT", x, 0)
        x = x + w + 3
        b:SetScript("OnClick", function(self)
            row:Select(self.index)
            if onSelect then onSelect(self.index) end
        end)
        row.tabs[i] = b
    end
    row:SetWidth(math.max(10, x - 3))
    function row:Select(index)
        self.selected = index
        for i, b in ipairs(self.tabs) do
            local on = i == index
            local modern = UI.look == "modern"
            b:SetHeight((on and not modern) and 28 or 25)
            b:ClearAllPoints()
            local left = 0
            for k = 1, i - 1 do left = left + self.tabs[k]:GetWidth() + 3 end
            b:SetPoint("BOTTOMLEFT", left, (on and not modern) and -3 or 0)
            b.bg:SetShown(on); b.bgOff:SetShown(not on)
            b.edge[2]:SetShown(not on) -- the picked tab opens into the frame below it
            if b.under then b.under:SetShown(on) end
            if modern then
                UI.Color(b.text, on and { 1, 1, 1 } or UI.DIM)
            else
                UI.Color(b.text, on and UI.GOLD or UI.DIM)
            end
        end
    end
    row:Select(1)
    return row
end

-- Text in a scroll box that can be selected and copied (Ctrl+A, Ctrl+C). Read-only unless editable is true.
function UI.ScrollText(parent, editable)
    local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    local box = CreateFrame("EditBox", nil, scroll)
    box:SetMultiLine(true)
    box:SetAutoFocus(false)
    box:SetFontObject(GameFontHighlightSmall)
    box:SetWidth(200)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnTextChanged", function(self, byUser)
        if byUser and not editable then self:SetText(self.shown or "") end
    end)
    scroll:SetScrollChild(box)
    scroll:SetScript("OnSizeChanged", function(self, w) box:SetWidth(math.max(50, w - 4)) end)
    function scroll:SetText(text)
        box.shown = text
        box:SetText(text)
        box:SetCursorPosition(0)
        self:SetVerticalScroll(0)
    end
    scroll.box = box
    return scroll
end

-- A list with a heading per column; every column sorts on click (again to reverse), like every Encore list.
-- cols = { { key, head, w, right, icon }, ... }. t:SetRows(rows, text(row, key) -> text [, colour [, icon texture]],
-- value(row, key) -> sort value). A column with icon = true shows the icon text() gives before its text.
-- opts.sort = { key, desc } (kept and changed in place), opts.rowHeight, opts.onRowClick(row, button),
-- opts.selected(row) -> true to keep that row marked as selected.
function UI.Table(parent, cols, opts)
    opts = opts or {}
    local t = CreateFrame("Frame", nil, parent)
    t.sort = opts.sort or { key = cols[1].key, desc = false }
    local rowH = opts.rowHeight or 18
    local width, heads = 0, {}
    for _, c in ipairs(cols) do
        local b = CreateFrame("Button", nil, t)
        b:SetSize(c.w, 18)
        b:SetPoint("TOPLEFT", width, 0)
        b.text = UI.Text(b, "GameFontNormalSmall", c.head, UI.GOLD)
        b.text:SetAllPoints()
        b.text:SetJustifyH(c.right and "RIGHT" or "LEFT")
        b:SetScript("OnClick", function()
            if t.sort.key == c.key then t.sort.desc = not t.sort.desc else t.sort.key, t.sort.desc = c.key, c.right == true end
            if opts.onSort then opts.onSort(t.sort) end
            t:Refresh()
        end)
        b.col = c
        heads[#heads + 1] = b
        width = width + c.w + 6
    end
    local scroll = CreateFrame("ScrollFrame", nil, t, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -22)
    scroll:SetPoint("BOTTOMRIGHT", -24, 0)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(width, 10)
    scroll:SetScrollChild(child)
    local rows = {}

    local function row(i)
        local r = rows[i]
        if r then return r end
        r = CreateFrame("Button", nil, child)
        r:SetSize(width, rowH)
        r:SetPoint("TOPLEFT", 0, -(i - 1) * rowH)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        if i % 2 == 0 then
            local bg = r:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints()
            bg:SetColorTexture(1, 1, 1, 0.04)
        end
        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 0.12)
        -- The selected row: a stronger copper wash with a copper bar on its left edge.
        r.sel = r:CreateTexture(nil, "BORDER")
        r.sel:SetAllPoints()
        r.sel:SetColorTexture(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 0.22)
        r.sel:Hide()
        r.selBar = r:CreateTexture(nil, "ARTWORK")
        r.selBar:SetPoint("TOPLEFT")
        r.selBar:SetPoint("BOTTOMLEFT")
        r.selBar:SetWidth(2)
        r.selBar:SetColorTexture(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 0.9)
        r.selBar:Hide()
        r.cells, r.icons = {}, {}
        local x = 0
        for k, c in ipairs(cols) do
            local fs = UI.Text(r, "GameFontHighlightSmall", "")
            local inset = 0
            if c.icon then
                -- An item icon before the text: text(row, key) returns its texture as a third value.
                local ic = r:CreateTexture(nil, "ARTWORK")
                ic:SetSize(rowH - 4, rowH - 4)
                ic:SetPoint("LEFT", x, 0)
                ic:SetTexCoord(0.07, 0.93, 0.07, 0.93)
                r.icons[k] = ic
                inset = rowH - 1
            end
            fs:SetPoint("LEFT", x + inset, 0)
            fs:SetWidth(c.w - inset)
            fs:SetJustifyH(c.right and "RIGHT" or "LEFT")
            fs:SetWordWrap(false)
            r.cells[k] = fs
            x = x + c.w + 6
        end
        r:SetScript("OnClick", function(self, button) if opts.onRowClick and self.data then opts.onRowClick(self.data, button) end end)
        if opts.tooltip then
            r:SetScript("OnEnter", function(self)
                if not self.data then return end
                GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
                if opts.tooltip(self.data, GameTooltip) ~= false then
                    UI.StyleTooltip()
                    GameTooltip:Show()
                end
            end)
            r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        rows[i] = r
        return r
    end

    function t:SetRows(list, text, value)
        self.list, self.text, self.value = list, text, value
        self:Refresh()
    end

    function t:Refresh()
        local list = {}
        for i, e in ipairs(self.list or {}) do list[i] = e end
        local key, desc, value = self.sort.key, self.sort.desc, self.value
        local pos = {}
        for i, e in ipairs(list) do pos[e] = i end
        table.sort(list, function(a, b)
            local x, y = value(a, key), value(b, key)
            if x == nil or y == nil then
                if x == nil and y == nil then return pos[a] < pos[b] end
                return y == nil
            end
            if type(x) ~= type(y) then x, y = tostring(x), tostring(y) end
            if x == y then return pos[a] < pos[b] end
            if desc then return x > y end
            return x < y
        end)
        for _, b in ipairs(heads) do
            local sorted = b.col.key == key
            b.text:SetText(b.col.head .. (sorted and (desc and " v" or " ^") or ""))
            -- Modern: quiet headings, the sorted column in copper
            if UI.look == "modern" then UI.Color(b.text, sorted and UI.COPPER or UI.DIM) end
        end
        for i, e in ipairs(list) do
            local r = row(i)
            r.data = e
            local selected = opts.selected and opts.selected(e) and true or false
            r.sel:SetShown(selected)
            r.selBar:SetShown(selected)
            for k, c in ipairs(cols) do
                local s, colour, icon = self.text(e, c.key)
                r.cells[k]:SetText(s or "")
                UI.Color(r.cells[k], colour or UI.INK)
                local ic = r.icons[k]
                if ic then
                    ic:SetTexture(icon)
                    ic:SetShown(icon ~= nil)
                end
            end
            r:Show()
        end
        for i = #list + 1, #rows do rows[i]:Hide(); rows[i].data = nil end
        child:SetHeight(math.max(10, #list * rowH))
    end

    t.width = width
    return t
end
