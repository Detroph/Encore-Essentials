-- Encore Essentials: the minimap fan (Det 2026-12-18). A left-click on the Encore minimap button fans the module
-- medallions out around the minimap, with a gear at the end that opens the Encore window (Options, What's new, Setup,
-- turning modules on or off). Point at a medallion for a small card in the module's colour with what it is doing and
-- its buttons; click the medallion to open the module. A click anywhere else, Escape or the button folds it back.
-- When the button is detached from the minimap, the fan opens round the button, towards the middle of the screen.
-- Options can make the left-click open the Encore window instead (settings.minimapClick = "window").
local _, ns = ...
local L = ns.L
local Encore = ns.Encore

local SIZE, HOVER, GEAR = 46, 54, 36 -- medallion sizes
local OUT = 58                       -- from the minimap's edge to the middle of the medallions
local CARD_W = 250
local OPEN_TIME, CLOSE_TIME = 0.16, 0.10

local fan                -- the holder: covers the screen, takes no clicks itself
local items = {}         -- the medallions, modules first, the gear last
local cards = {}         -- a card per module, made on first use
local owner              -- the button the fan opened from
local hovered            -- the medallion under the mouse

local function H() return Encore.Hub end

-- The fan grows with the button: the size slider, and the square button's own size (40 is its normal size).
local function fanScale()
    local m = Encore.db.settings.minimap
    local k = tonumber(m.scale) or 1
    if m.detached and m.square then k = k * (tonumber(m.size) or 40) / 40 end
    return math.max(1, math.min(3, k))
end

-- a frame's centre in UIParent units
local function centreOf(f)
    local x, y = f:GetCenter()
    if not x then return nil end
    local s = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return x * s, y * s
end

local function mainButton(module)
    return not module.switch and module.buttons and module.buttons[1] or nil
end

-- running now and staying on
local function isOn(module)
    return H().isInstalled(module) and H().isRunning(module) and H().isWanted(module)
end

---------------------------------------------------------------------------
-- The card beside a medallion
---------------------------------------------------------------------------
local function fold() if fan and fan:IsShown() then fan.closing = true end end

local function cardButton(card, text, onClick, style)
    local b = Encore.UI.Button(card, text, onClick, 74, style)
    b:SetHeight(22)
    return b
end

local function makeCard(module)
    local UI = Encore.UI
    local c = CreateFrame("Frame", nil, fan)
    c:SetWidth(CARD_W)
    c:SetFrameStrata("DIALOG")
    c:SetFrameLevel(fan:GetFrameLevel() + 20)
    c:SetClampedToScreen(true)
    c:EnableMouse(true)
    UI.Panel(c, 0.96)
    c.name = UI.Text(c, "GameFontNormalLarge", module.name)
    c.name:SetPoint("TOPLEFT", 12, -11)
    c.dot = UI.Dot(c)
    c.dot:SetPoint("TOPLEFT", 13, -39)
    c.status = UI.Text(c, "GameFontHighlightSmall")
    c.status:SetPoint("TOPLEFT", 26, -36)
    c.status:SetWidth(CARD_W - 38)
    c.status:SetWordWrap(false)
    c.short = UI.Text(c, "GameFontHighlightSmall", module.short or "")
    c.short:SetPoint("TOPLEFT", 12, -54)
    c.short:SetWidth(CARD_W - 24)
    c.short:SetWordWrap(true)

    c.buttons = {}
    local x = 12
    if module.switch then
        local sw = module.switch
        c.switch = UI.Switch(c, function()
            sw.set()
            Encore:RefreshFan()
        end)
        c.switch:SetPoint("BOTTOMLEFT", x, 13)
        UI.Tooltip(c.switch, sw.label, sw.tip)
        c.switchLabel = UI.Text(c, "GameFontHighlightSmall", sw.label)
        c.switchLabel:SetPoint("LEFT", c.switch, "RIGHT", 6, 0)
        x = x + 38 + 6 + (c.switchLabel:GetStringWidth() or 30) + 10
    end
    for k, b in ipairs(module.buttons or {}) do
        local button = cardButton(c, b[1], function()
            fold()
            b[2]()
        end, (k == 1 and not module.switch) and "on" or nil)
        button:SetPoint("BOTTOMLEFT", x, 10)
        if b[3] then UI.Tooltip(button, b[1], b[3]) end
        c.buttons[k] = button
        x = x + 74 + 6
    end
    -- off: Turn on; turned on but not loaded yet: Reload now
    c.turnOn = cardButton(c, L.HUB_TURN_ON, function() H().setWanted(module, true) end, "on")
    c.turnOn:SetWidth(96)
    c.turnOn:SetPoint("BOTTOMLEFT", 12, 10)

    if module.options then
        c.cog = CreateFrame("Button", nil, c)
        c.cog:SetSize(16, 16)
        c.cog:SetPoint("TOPRIGHT", -10, -10)
        c.cog:SetNormalTexture(UI.MEDIA .. "cogwheel")
        c.cog:SetHighlightTexture(UI.MEDIA .. "cogwheel", "ADD")
        c.cog:SetAlpha(0.8)
        c.cog:SetScript("OnClick", function()
            local category = module.options()
            if not category then return end
            fold()
            Encore:OpenOptions(category)
        end)
        UI.Tooltip(c.cog, L.HUB_MODULE_OPTIONS:format(module.name))
    end
    c.module = module
    return c
end

local function refreshCard(c)
    local UI = Encore.UI
    local module = c.module
    local col = module.color or UI.GOLD
    local on = isOn(module)
    local want = H().isWanted(module)
    if c.SetBorderColor then c:SetBorderColor(col, on and 0.85 or 0.35) end
    UI.Color(c.name, on and col or UI.DIM)
    local text, tone = H().statusOf(module)
    c.dot:SetTone(tone)
    c.dot:SetShown(text ~= nil)
    UI.Color(c.status, tone == "good" and UI.GREEN or tone == "bad" and UI.ToneColor("bad") or UI.DIM)
    c.status:SetText(text or "")
    UI.Color(c.short, on and UI.INK or UI.DIM)
    for _, b in ipairs(c.buttons) do b:SetShown(on) end
    if c.switch then
        c.switch:SetShown(on)
        c.switchLabel:SetShown(on)
        local ok, state = pcall(module.switch.get)
        c.switch:SetOn(ok and state)
    end
    if c.cog then c.cog:SetShown(on) end
    local waiting = want and not H().isRunning(module)
    c.turnOn:SetShown(not on and (waiting or not want))
    c.turnOn:SetText(waiting and L.HUB_RELOAD_NOW or L.HUB_TURN_ON)
    c.turnOn:SetScript("OnClick", function()
        if waiting then ReloadUI() else H().setWanted(module, true) end
    end)
    c:SetHeight(54 + (c.short:GetStringHeight() or 12) + 10 + 22 + 10)
end

local function showCard(item)
    for _, c in pairs(cards) do c:Hide() end
    local module = item.module
    if not module then return end
    local c = cards[module]
    if not c then
        c = makeCard(module)
        cards[module] = c
    end
    refreshCard(c)
    -- beside the medallion, on the side towards the middle of the screen
    c:ClearAllPoints()
    local x, y = item.x, item.y
    local half = HOVER * fan.k / 2 + 8
    local vertical = y > UIParent:GetHeight() / 2 and "TOP" or "BOTTOM"
    local dy = vertical == "TOP" and half or -half
    if x > UIParent:GetWidth() / 2 then
        c:SetPoint(vertical .. "RIGHT", fan, "BOTTOMLEFT", x - half, y + dy)
    else
        c:SetPoint(vertical .. "LEFT", fan, "BOTTOMLEFT", x + half, y + dy)
    end
    c:Show()
    fan.card, fan.idle = c, 0
end

---------------------------------------------------------------------------
-- The medallions
---------------------------------------------------------------------------
local function setHover(item, on)
    local size = (item.gear and GEAR or (on and HOVER or SIZE)) * (fan.k or 1)
    item:SetSize(size, size)
    item.glow:SetSize(size * 1.7, size * 1.7)
    item.glow:SetAlpha(on and 0.75 or 0.3)
    if item.gear then
        item.icon:SetPoint("TOPLEFT", size * 0.2, -size * 0.2)
        item.icon:SetPoint("BOTTOMRIGHT", -size * 0.2, size * 0.2)
    end
end

local function makeItem(module)
    local UI = Encore.UI
    local b = CreateFrame("Button", nil, fan)
    b:SetFrameStrata("DIALOG")
    b:SetFrameLevel(fan:GetFrameLevel() + 10)
    b:RegisterForClicks("LeftButtonUp")
    b.glow = b:CreateTexture(nil, "BACKGROUND")
    b.glow:SetTexture(UI.GLOW)
    b.glow:SetPoint("CENTER")
    b.glow:SetBlendMode("ADD")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    if module then
        local col = module.color or UI.GOLD
        b.glow:SetVertexColor(col[1], col[2], col[3], 1)
        b.icon:SetTexture(module.icon)
        b.module = module
    else
        -- the gear: the Encore window
        b.gear = true
        local col = UI.GOLD
        b.glow:SetVertexColor(col[1], col[2], col[3], 1)
        local disc = UI.Dot(b) -- the kit's round disc, stretched to the gear's size
        disc:SetDrawLayer("BORDER", 0)
        disc:SetAllPoints()
        disc:SetVertexColor(0.08, 0.06, 0.05, 0.95)
        b.ring = b:CreateTexture(nil, "BORDER", nil, 1)
        b.ring:SetTexture(UI.MEDIA .. "soft-ring")
        b.ring:SetPoint("TOPLEFT", -2, 2)
        b.ring:SetPoint("BOTTOMRIGHT", 2, -2)
        b.ring:SetVertexColor(col[1], col[2], col[3], 0.85)
        b.icon:SetTexture(UI.MEDIA .. "cogwheel")
        UI.Tooltip(b, "Encore Essentials", L.FAN_GEAR_TIP)
    end
    b:SetScript("OnEnter", function(self)
        hovered = self
        setHover(self, true)
        if self.module then showCard(self) else
            for _, c in pairs(cards) do c:Hide() end
        end
    end)
    b:SetScript("OnLeave", function(self)
        if hovered == self then hovered = nil end
        setHover(self, false)
    end)
    b:SetScript("OnClick", function(self)
        if self.gear then
            fold()
            Encore:ToggleHub()
            return
        end
        local main = mainButton(self.module)
        if main and isOn(self.module) then
            PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
            fold()
            main[2]()
        else
            showCard(self) -- the guide switch, Turn on: the card holds what to do
        end
    end)
    setHover(b, false)
    return b
end

-- Where the medallions go: on an arc round the minimap, centred on the button's side of it; round the button when
-- it is detached (or the minimap is hidden). If the arc would leave the screen, it turns towards the middle.
local function place()
    local bx, by = centreOf(owner)
    if not bx then return false end
    local W, Ht = UIParent:GetWidth(), UIParent:GetHeight()
    local cx, cy, R
    local settings = Encore.db.settings.minimap
    local mx, my
    if Minimap and Minimap:IsVisible() then mx, my = centreOf(Minimap) end
    if mx and not settings.detached then
        local mr = Minimap:GetWidth() * Minimap:GetEffectiveScale() / UIParent:GetEffectiveScale() / 2
        local d = math.sqrt((bx - mx) ^ 2 + (by - my) ^ 2)
        cx, cy, R = mx, my, math.max(d, mr) + OUT * fan.k
    else
        local half = (owner:GetWidth() or 32) * owner:GetEffectiveScale() / UIParent:GetEffectiveScale() / 2
        cx, cy, R = bx, by, half + (OUT + 6) * fan.k -- a big (square) button gets a wider arc
    end
    local n = #items
    local step = 2 * math.asin(math.min(1, (SIZE + 14) * fan.k / (2 * R)))
    local function arc(a0)
        local fits = true
        for k, item in ipairs(items) do
            local a = a0 - ((n + 1) / 2 - k) * step -- the first module on one end, the gear on the other
            item.x, item.y = cx + R * math.cos(a), cy + R * math.sin(a)
            if item.x < 30 or item.x > W - 30 or item.y < 30 or item.y > Ht - 30 then fits = false end
        end
        return fits
    end
    local toward = math.atan2(Ht / 2 - cy, W / 2 - cx)
    if (cx == bx and cy == by) or not arc(math.atan2(by - cy, bx - cx)) then arc(toward) end
    fan.fromX, fan.fromY = bx, by
    return true
end

local function build()
    fan = CreateFrame("Frame", "EncoreEssentialsFan", UIParent)
    fan:SetAllPoints(UIParent)
    fan:SetFrameStrata("DIALOG")
    fan:EnableMouse(false) -- clicks between the medallions reach the game
    fan:Hide()
    tinsert(UISpecialFrames, "EncoreEssentialsFan") -- Escape folds it
    for _, module in ipairs(Encore.MODULE_LIST) do
        if H().isInstalled(module) then items[#items + 1] = makeItem(module) end
    end
    items[#items + 1] = makeItem(nil)

    -- opening and folding: the medallions slide out from the button and fade in
    fan:SetScript("OnUpdate", function(self, elapsed)
        if self.closing then
            self.t = math.max(0, (self.t or 0) - elapsed / CLOSE_TIME)
            if self.t <= 0 then self.closing = nil; self:Hide(); return end
        elseif (self.t or 0) < 1 then
            self.t = math.min(1, (self.t or 0) + elapsed / OPEN_TIME)
        end
        local t = self.t
        if t ~= self.drawn then -- only while sliding
            self.drawn = t
            local e = 1 - (1 - t) * (1 - t) -- ease out
            for _, item in ipairs(items) do
                item:ClearAllPoints()
                item:SetPoint("CENTER", self, "BOTTOMLEFT", self.fromX + (item.x - self.fromX) * e, self.fromY + (item.y - self.fromY) * e)
                item:SetAlpha(t)
            end
        end
        if self.closing and self.card then self.card:Hide() end
        -- the card goes once the mouse has left both it and the medallions for a moment
        local card = self.card
        if card and card:IsShown() and not self.closing then
            if MouseIsOver(card) or (hovered and hovered.module == card.module) then
                self.idle = 0
            else
                self.idle = (self.idle or 0) + elapsed
                if self.idle > 0.3 then card:Hide() end
            end
        end
    end)
    fan:SetScript("OnHide", function(self)
        self.t, self.drawn, self.closing, hovered = 0, nil, nil, nil
        for _, c in pairs(cards) do c:Hide() end
        for _, item in ipairs(items) do setHover(item, false) end
    end)
    -- a click anywhere else folds it (the button's own click toggles it)
    pcall(fan.RegisterEvent, fan, "GLOBAL_MOUSE_DOWN")
    fan:SetScript("OnEvent", function(self)
        if not self:IsShown() or self.closing then return end
        if owner and MouseIsOver(owner) then return end
        for _, item in ipairs(items) do if MouseIsOver(item) then return end end
        if self.card and self.card:IsShown() and MouseIsOver(self.card) then return end
        fold()
    end)
end

function Encore:RefreshFan()
    if not (fan and fan:IsShown()) then return end
    for _, item in ipairs(items) do
        if item.module then
            local on = isOn(item.module)
            item.icon:SetDesaturated(not on)
            local shade = on and 1 or 0.6
            item.icon:SetVertexColor(shade, shade, shade)
        end
    end
    if fan.card and fan.card:IsShown() then refreshCard(fan.card) end
end

-- Opens or folds the fan from a button (the minimap button).
function Encore:ToggleFan(from)
    if not fan then build() end
    if fan:IsShown() and not fan.closing then
        fold()
        return
    end
    owner = from
    fan.k = fanScale()
    for _, item in ipairs(items) do setHover(item, false) end
    if not (owner and place()) then
        self:ToggleHub()
        return
    end
    GameTooltip:Hide()
    fan.closing = nil
    if not fan:IsShown() then fan.t = 0 end
    fan.drawn = nil
    fan:Show()
    self:RefreshFan()
    PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPEN or 850)
end
