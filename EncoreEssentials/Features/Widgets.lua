-- Encore feature engine: small controls in the Encore look (copper, gold, dark panels), built from plain frames so they
-- work on every client without depending on Blizzard option templates.
local Q = _G.EncoreQoL
local W = {}
Q.W = W

-- Colours, edges, panels, text and tooltips come from the shared Encore look (EncoreEssentials/UI/Kit.lua).
local UI = _G.EncoreEssentials.UI
W.COPPER, W.GOLD, W.INK, W.DIM, W.RED, W.TEAL = UI.COPPER, UI.GOLD, UI.INK, UI.DIM, UI.RED, UI.TEAL
W.HORDE = { 1, 0.62, 0.56 }
W.ALLIANCE = { 0.56, 0.78, 1 }
W.FONT_TITLE = UI.FONT_TITLE
W.Color = UI.Color
W.Border = UI.Border
W.Text = UI.Text
W.Tooltip = UI.Tooltip
function W.Panel(f, alpha) return UI.Panel(f, alpha or 0.9) end

-- Checkbox with a label. cb.onChange(value) is called on click.
function W.Check(parent, label)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb.label = W.Text(cb, "GameFontHighlight", label)
    cb.label:SetPoint("LEFT", cb, "RIGHT", 2, 1)
    if cb.Text then cb.Text:SetText("") end
    cb:SetHitRectInsets(0, -math.min(220, (cb.label:GetStringWidth() or 0) + 6), 0, 0)
    cb:SetScript("OnClick", function(self)
        PlaySound(self:GetChecked() and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
        if self.onChange then self.onChange(self:GetChecked() == true) end
    end)
    function cb:SetLocked(locked)
        self:SetEnabled(not locked)
        W.Color(self.label, locked and W.DIM or W.INK)
    end
    return cb
end

-- Slider: { min, max, step, fmt(value) -> text, onChange(value), marker = value (a tick, e.g. the menu cap) }
function W.Slider(parent, label, o)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(o.width or 300, o.inline and 18 or 34)
    f.label = W.Text(f, "GameFontHighlightSmall", label or "")
    f.label:SetPoint("TOPLEFT")
    f.value = W.Text(f, "GameFontNormalSmall", "", W.GOLD)
    local s = CreateFrame("Slider", nil, f)
    f.slider = s
    s:SetOrientation("HORIZONTAL")
    if o.inline then
        -- One row: track, then the value at the right.
        f.label:Hide()
        f.value:SetPoint("RIGHT")
        f.value:SetWidth(52)
        f.value:SetJustifyH("RIGHT")
        s:SetPoint("LEFT", 0, 0)
        s:SetPoint("RIGHT", -58, 0)
    else
        f.value:SetPoint("TOPRIGHT")
        s:SetPoint("TOPLEFT", 0, -16)
        s:SetPoint("TOPRIGHT", 0, -16)
    end
    s:SetHeight(14)
    s:SetMinMaxValues(o.min, o.max)
    s:SetValueStep(o.step or 1)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    local track = s:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("LEFT"); track:SetPoint("RIGHT"); track:SetHeight(6)
    track:SetColorTexture(0, 0, 0, 1)
    local fill = s:CreateTexture(nil, "BORDER")
    fill:SetHeight(4)
    fill:SetColorTexture(W.GOLD[1], W.GOLD[2], W.GOLD[3], 0.85)
    local thumb = s:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(10, 16)
    thumb:SetColorTexture(1, 0.88, 0.54, 1)
    s:SetThumbTexture(thumb)
    -- The fill ends at the thumb's centre, so the two always meet (the thumb travels inside the track).
    fill:SetPoint("LEFT")
    fill:SetPoint("RIGHT", thumb, "CENTER")
    if o.marker then
        local tick = s:CreateTexture(nil, "ARTWORK")
        tick:SetSize(2, 12)
        tick:SetColorTexture(W.COPPER[1], W.COPPER[2], W.COPPER[3], 1)
        f.tick = tick
    end
    local function place()
        local w = s:GetWidth()
        if not w or w <= 0 then return end
        -- Where the thumb's centre sits at the marker value: it travels the track less its own width.
        local tw = thumb:GetWidth() or 10
        if f.tick then f.tick:SetPoint("CENTER", s, "LEFT", tw / 2 + (w - tw) * (o.marker - o.min) / math.max(1e-6, o.max - o.min), 0) end
    end
    s:SetScript("OnSizeChanged", place)
    s:SetScript("OnValueChanged", function(self, v, user)
        local step = o.step or 1
        v = math.floor(v / step + 0.5) * step
        f.value:SetText(o.fmt and o.fmt(v) or tostring(v))
        place()
        if user ~= false and f.ready and o.onChange then o.onChange(v) end
    end)
    s:EnableMouseWheel(true)
    s:SetScript("OnMouseWheel", function(self, d)
        if not self:IsEnabled() then return end
        self:SetValue(self:GetValue() + d * (o.step or 1))
    end)
    function f:SetValue(v)
        self.ready = false
        s:SetValue(v)
        f.value:SetText(o.fmt and o.fmt(v) or tostring(v))
        place()
        self.ready = true
    end
    function f:SetLocked(locked)
        s:SetEnabled(not locked)
        W.Color(self.label, locked and W.DIM or W.INK)
        thumb:SetAlpha(locked and 0.4 or 1)
    end
    f.ready = true
    return f
end

-- Choice button: shows the current value; click opens a menu of { value, label } choices (the shared Encore one).
W.Choice = UI.Choice

function W.Button(parent, text, onClick, width)
    local b = _G.EncoreEssentials.UI.Button(parent)
    b:SetSize(width or 140, 22)
    b:SetText(text)
    b:SetScript("OnClick", function(self) if onClick then onClick(self) end end)
    function b:SetLocked(locked) self:SetEnabled(not locked) end
    return b
end
