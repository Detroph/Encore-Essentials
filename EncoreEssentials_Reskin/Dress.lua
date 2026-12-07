-- Encore-Reskin: dressing other addons' frames in Encore's look, from the shared kit (Encore.UI) pieces only.
-- Every helper follows the look the player picked for Encore (UI.IsSoft()):
--   Encore  the game's frame art stays and is tinted copper, the Encore gem sits in the corner, buttons, tabs and
--           boxes get the Encore copper edge on a dark fade
--   Soft    the frame art is hidden and Encore's warm rounded panes, hairlines and title font are drawn instead
-- A dressed frame is marked (frame.encoreDressed) and never dressed twice.
local _, ns = ...
local R, UI = ns.R, ns.UI

local SOFT_EDGE = { 0.88, 0.79, 0.66 }

-- Keeps a region of the other addon's art out of sight, even when that addon later sets its alpha again (Baganator's
-- transparency slider, a template's state change). Hide() alone does not hold: many templates Show() their parts.
local hushing = false
function R.Hush(region)
    if not region or region.encoreHushed or not region.SetAlpha then return end
    region.encoreHushed = true
    region:SetAlpha(0)
    hooksecurefunc(region, "SetAlpha", function(self, a)
        if hushing or a == 0 then return end
        hushing = true
        self:SetAlpha(0)
        hushing = false
    end)
end

-- The template parts that draw a button, tab or edit box shape. Covers the modern names (parentKey) and the classic
-- ones (named regions $parentLeft and the like).
local PARTS = { "Left", "Middle", "Right", "Mid", "LeftActive", "MiddleActive", "RightActive", "LeftDisabled",
    "MiddleDisabled", "RightDisabled", "LeftHighlight", "MiddleHighlight", "RightHighlight", "TopLeft", "TopRight",
    "BottomLeft", "BottomRight", "TopMiddle", "BottomMiddle", "MiddleLeft", "MiddleRight", "MiddleMiddle" }
local function hushParts(f)
    local name = f.GetName and f:GetName()
    for _, key in ipairs(PARTS) do
        R.Hush(f[key])
        if name then R.Hush(_G[name .. key]) end
    end
end

-- A fill and an edge in the kit's look, drawn on f. Returns a painter: paint(state) with state "off", "on" (picked)
-- or "hover".
local function plate(f, fillOff, fillOn)
    if UI.IsSoft() then
        local off = UI.Round(f, 5, { SOFT_EDGE[1], SOFT_EDGE[2], SOFT_EDGE[3], 0.07 }, "BACKGROUND", 1)
        local on = UI.Round(f, 5, { 0.52, 0.19, 0.26, 1 }, "BACKGROUND", 1)
        local edge = UI.RoundEdge(f, 5, nil, "BORDER", 1)
        return function(state)
            on:SetShown(state == "on")
            off:SetShown(state ~= "on")
            if state == "on" then edge:SetColor(0.74, 0.34, 0.41, 1)
            elseif state == "hover" then edge:SetColor(0.82, 0.71, 0.56, 0.6)
            else edge:SetColor(SOFT_EDGE[1], SOFT_EDGE[2], SOFT_EDGE[3], 0.14) end
        end
    end
    local off = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    off:SetPoint("TOPLEFT", 1, -1); off:SetPoint("BOTTOMRIGHT", -1, 1)
    local a, b = fillOff[1], fillOff[2]
    UI.Fade(off, "VERTICAL", a[1], a[2], a[3], 1, b[1], b[2], b[3], 1)
    local on = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    on:SetPoint("TOPLEFT", 1, -1); on:SetPoint("BOTTOMRIGHT", -1, 1)
    a, b = fillOn[1], fillOn[2]
    UI.Fade(on, "VERTICAL", a[1], a[2], a[3], 1, b[1], b[2], b[3], 1)
    local edge = UI.Border(f, UI.COPPER, 0.8, "BORDER")
    return function(state)
        on:SetShown(state == "on")
        off:SetShown(state ~= "on")
        local c = state == "on" and { 0.85, 0.30, 0.36 } or UI.COPPER
        for _, t in ipairs(edge) do t:SetColorTexture(c[1], c[2], c[3], state == "hover" and 1 or 0.8) end
    end
end

local BUTTON_OFF = { { 0.07, 0.05, 0.06 }, { 0.15, 0.12, 0.13 } }
local BUTTON_ON = { { 0.20, 0.03, 0.07 }, { 0.56, 0.13, 0.21 } }
local TAB_OFF = { { 0.06, 0.04, 0.03 }, { 0.15, 0.11, 0.08 } }
local TAB_ON = { { 0.16, 0.11, 0.07 }, { 0.32, 0.22, 0.12 } }

-- A push button (UIPanelButtonTemplate and the like): the Encore button.
-- primary: the button that does the window's main thing, drawn in the picked (red) fill at rest.
function R.Button(b, primary)
    if not b or b.encoreDressed then return end
    b.encoreDressed = true
    hushParts(b)
    for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture" }) do
        local t = b[get] and b[get](b)
        if t then R.Hush(t) end
    end
    local paint = plate(b, BUTTON_OFF, BUTTON_ON)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", 1, -1); hl:SetPoint("BOTTOMRIGHT", -1, 1)
    hl:SetColorTexture(1, 0.9, 0.6, 0.10)
    local rest = primary and "on" or "off"
    paint(rest)
    b:HookScript("OnEnter", function(self) if self:IsEnabled() and not primary then paint("hover") end end)
    b:HookScript("OnLeave", function() paint(rest) end)
end

-- A tab (CharacterFrameTabButtonTemplate, PanelTabButtonTemplate): the Encore tab; picked = the warm fill.
local tabs = setmetatable({}, { __mode = "k" })
local function paintTab(b)
    local paint = tabs[b]
    if not paint then return end
    local picked = b.isSelected or (b.IsEnabled and not b:IsEnabled() and b.encoreTabDisables)
    paint(picked and "on" or "off")
    if b.Text and b.Text.SetTextColor then
        local c = picked and (UI.IsSoft() and { 1, 1, 1 } or UI.GOLD) or UI.DIM
        b.Text:SetTextColor(c[1], c[2], c[3])
    end
end
function R.Tab(b)
    if not b or b.encoreDressed then return end
    b.encoreDressed = true
    hushParts(b)
    local hl = b.GetHighlightTexture and b:GetHighlightTexture()
    if hl then R.Hush(hl) end
    -- The game's tab templates show a picked tab by disabling it (PanelTemplates_SelectTab)
    b.encoreTabDisables = true
    tabs[b] = plate(b, TAB_OFF, TAB_ON)
    b:HookScript("OnEnable", paintTab)
    b:HookScript("OnDisable", paintTab)
    b:HookScript("OnShow", paintTab)
    paintTab(b)
end
if PanelTemplates_SelectTab then hooksecurefunc("PanelTemplates_SelectTab", paintTab) end
if PanelTemplates_DeselectTab then hooksecurefunc("PanelTemplates_DeselectTab", paintTab) end

-- An edit or search box: a dark well with the kit edge.
function R.EditBox(e)
    if not e or e.encoreDressed then return end
    e.encoreDressed = true
    hushParts(e)
    if UI.IsSoft() then
        UI.Round(e, 4, { 0, 0, 0, 0.35 }, "BACKGROUND", 1, -1)
        UI.RoundEdge(e, 4, { SOFT_EDGE[1], SOFT_EDGE[2], SOFT_EDGE[3], 0.14 }, "BORDER", 1, -1)
        return
    end
    local bg = e:CreateTexture(nil, "BACKGROUND", nil, 1)
    bg:SetPoint("TOPLEFT", -4, 1); bg:SetPoint("BOTTOMRIGHT", 0, -1)
    bg:SetColorTexture(0.016, 0.012, 0.008, 0.8)
    local holder = CreateFrame("Frame", nil, e)
    holder:SetPoint("TOPLEFT", -5, 2); holder:SetPoint("BOTTOMRIGHT", 1, -2)
    UI.Border(holder, UI.COPPER, 0.6)
end

-- An inset pane (InsetFrameTemplate): the kit's well.
function R.Inset(f)
    if not f or f.encoreDressed then return end
    f.encoreDressed = true
    R.Hush(f.NineSlice)
    R.Hush(f.Bg)
    if UI.IsSoft() then
        UI.Round(f, 6, { 0.04, 0.03, 0.035, 0.30 }, "BACKGROUND", -7)
        UI.RoundEdge(f, 6, { SOFT_EDGE[1], SOFT_EDGE[2], SOFT_EDGE[3], 0.07 }, "BORDER", -7)
        return
    end
    local bg = f:CreateTexture(nil, "BACKGROUND", nil, -7)
    bg:SetAllPoints()
    bg:SetColorTexture(0.016, 0.012, 0.008, 0.72)
    UI.Border(f, { 0, 0, 0 }, 1)
    UI.InnerBorder(f, UI.COPPER, 0.22)
end

-- Soft's close button: two thin lines, red on hover (the kit's own Soft windows have it).
local function softClose(button)
    for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do
        local t = button[get] and button[get](button)
        if t then R.Hush(t) end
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

local FRAME_ART = { "NineSlice", "Bg", "TopTileStreaks", "TitleBg", "PortraitContainer", "PortraitButton", "PortraitFrame" }

-- A window built on the game's frame templates (ButtonFrameTemplate, PortraitFrameTemplate). o.close: its close
-- button when it isn't f.CloseButton; o.title: its title text when the template's isn't used.
function R.Window(f, o)
    if not f or f.encoreDressed then return end
    f.encoreDressed = true
    o = o or {}
    local title = o.title or (f.GetTitleText and f:GetTitleText()) or (f.TitleContainer and f.TitleContainer.TitleText) or f.TitleText
    local close = o.close or f.CloseButton
    if UI.IsSoft() then
        for _, key in ipairs(FRAME_ART) do R.Hush(f[key]) end
        local portrait = f.GetPortrait and f:GetPortrait() or f.portrait
        R.Hush(portrait)
        UI.Round(f, 9, { 0, 0, 0, 0.5 }, "BACKGROUND", -8, -1)
        UI.Round(f, 8, { 0.125, 0.10, 0.084, 0.95 }, "BACKGROUND", -7)
        UI.RoundEdge(f, 8, { SOFT_EDGE[1], SOFT_EDGE[2], SOFT_EDGE[3], 0.13 }, "BORDER", 0)
        local bar = f:CreateTexture(nil, "BORDER", nil, 1)
        bar:SetPoint("TOPLEFT", 1, -1); bar:SetPoint("TOPRIGHT", -1, -1)
        bar:SetHeight(23)
        bar:SetColorTexture(SOFT_EDGE[1], SOFT_EDGE[2], SOFT_EDGE[3], 0.05)
        if title then UI.TitleFont(title, 14) end
        if close then softClose(close) end
    else
        if f.NineSlice then
            for _, region in ipairs({ f.NineSlice:GetRegions() }) do
                if region.SetVertexColor then region:SetVertexColor(1, 0.74, 0.5) end
            end
        end
        if title then UI.Color(title, UI.GOLD) end
        f.encoreGem = UI.Gem(f, "BOTTOMLEFT", 3, 3)
    end
    UI.Mark(f)
end

-- A plain frame drawn with flat colour (no template): the kit panel behind it. bg: the frame's own background
-- texture, if any, which is recoloured to the kit's background and keeps the alpha the other addon gives it.
function R.Plate(f, bg, edges)
    if not f or f.encoreDressed then return end
    f.encoreDressed = true
    if bg and bg.SetColorTexture then
        local busy = false
        local function recolour(self, _, _, _, a)
            if busy then return end
            busy = true
            self:SetColorTexture(UI.BG[1], UI.BG[2], UI.BG[3], a or 0.94)
            busy = false
        end
        local _, _, _, a = bg:GetVertexColor()
        recolour(bg, nil, nil, nil, a)
        hooksecurefunc(bg, "SetColorTexture", recolour)
    end
    if edges then for _, e in ipairs(edges) do R.Hush(e) end end
    if UI.IsSoft() then
        UI.RoundEdge(f, 6, { SOFT_EDGE[1], SOFT_EDGE[2], SOFT_EDGE[3], 0.16 }, "BORDER", 2)
    else
        UI.Border(f, UI.COPPER, 0.8, "BORDER")
    end
end

---------------------------------------------------------------------------
-- R.Walk(root): dresses every known kind of widget under root (buttons, tabs, edit boxes, insets). Safe to call
-- again (on each show): only frames not dressed yet are touched. skip(frame) -> true leaves a frame and its children.
---------------------------------------------------------------------------
local function isTabArray(parent, f)
    local list = parent and parent.Tabs
    if type(list) ~= "table" then return false end
    for _, t in ipairs(list) do if t == f then return true end end
    return false
end

local function kind(f, parent)
    if f.encoreDressed then return nil end
    local t = f.GetObjectType and f:GetObjectType()
    if t == "Button" then
        if f.LeftActive or f.MiddleActive or isTabArray(parent, f) then return "tab" end
        if f.Left and f.Right and (f.Middle or f.Mid) then return "button" end
    elseif t == "EditBox" then
        if f.Left and f.Right then return "edit" end
    elseif t == "Frame" then
        local nine = f.NineSlice
        local layout = nine and nine.layoutType
        if type(layout) == "string" and layout:find("Inset") then return "inset" end
    end
    return nil
end

local DRESS = { tab = R.Tab, button = R.Button, edit = R.EditBox, inset = R.Inset }
function R.Walk(root, skip, depth)
    depth = depth or 0
    if depth > 12 or not root or not root.GetChildren then return end
    for _, child in ipairs({ root:GetChildren() }) do
        if not (skip and skip(child)) then
            local k = kind(child, root)
            if k then pcall(DRESS[k], child) end
            R.Walk(child, skip, depth + 1)
        end
    end
end
