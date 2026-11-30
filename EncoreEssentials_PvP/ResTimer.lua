-- Encore-QoL: resurrection timer. Every graveyard's spirit healer resurrects the dead waiting there in waves 30
-- seconds apart, and each graveyard keeps its own beat. Encore learns a graveyard's beat when you (or a group
-- member running Encore) wait at its spirit healer, and shares it with the group by graveyard name. You come back
-- at the nearest graveyard your side holds, so that one leads: as one medallion (the resurrection icon lighting up
-- as the wave comes) with the graveyard's name, or with a list of all your side's graveyards under it. In the last
-- 3 seconds it turns red and a "Die now" box shows underneath. Drawn with the shared Encore UI kit, so it follows
-- the Look setting. Idea from HighGround (MIT); no HighGround code is used.
local _, ns = ...
local Q = _G.EncoreQoL -- Encore-PvP plugs its features into Encore-QoL (same window, same saved settings)
local W = Q.W
local UI = _G.EncoreEssentials.UI
local BG = Q.BG

local WAVE = 30
local LATE = 3
local CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local RED = { 1, 0.29, 0.23 }
local RED_TEXT = { 1, 0.54, 0.48 }

local function inBattleground()
    local _, kind = IsInInstance()
    return kind == "pvp"
end

---------------------------------------------------------------------------
-- Graveyard clocks
---------------------------------------------------------------------------
-- Starting graveyards that aren't map nodes.
local START_GY = { AB = { A = "Trollbane Hall", H = "Defiler's Den" } }

local clocks = {}      -- lower-case name -> { name, at = GetTime() of a wave, firstHand, x, y }
local lastSent = {}
local area = { left = nil, seen = 0, name = nil }
local answeredAt = 0

local function keyOf(name) return name and name:lower() end

local function leftOf(c, now)
    if not (c and c.at) then return nil end
    local l = WAVE - ((now - c.at) % WAVE)
    if l > WAVE - 0.05 then l = 0 end
    return l
end

local function playerPos()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
    local map = C_Map.GetBestMapForUnit("player")
    local p = map and C_Map.GetPlayerMapPosition(map, "player")
    if type(p) == "table" and p.GetXY then
        local x, y = p:GetXY()
        if x and y and (x > 0 or y > 0) then return x, y end
    end
end

local function encode(c, now)
    return ("%s~%.1f~%.4f~%.4f"):format(c.name, leftOf(c, now) or 0, c.x or -1, c.y or -1)
end

-- Sends clocks as "g:name~left~x~y;..." in pieces that fit an addon message.
local function sendClocks(list, now)
    local buf = ""
    for _, c in ipairs(list) do
        local item = encode(c, now)
        if #buf + #item + 3 > 240 then BG:Send("g:" .. buf) buf = "" end
        buf = buf == "" and item or (buf .. ";" .. item)
    end
    if buf ~= "" then BG:Send("g:" .. buf) end
end

local function learn(name, secondsLeft, firstHand, x, y)
    local k = keyOf(name)
    if not k then return end
    local c = clocks[k]
    if not c then c = { name = name }; clocks[k] = c end
    if x and x >= 0 and not (c.x and c.firstHand and not firstHand) then c.x, c.y = x, y end
    if c.firstHand and not firstHand then return end -- our own spirit healer beats a relayed time
    local now = GetTime()
    c.at = now + secondsLeft
    c.firstHand = firstHand or c.firstHand
    if firstHand and now - (lastSent[k] or 0) > 10 then
        lastSent[k] = now
        sendClocks({ c }, now)
    end
end

BG.onMessage.g = function(rest)
    answeredAt = GetTime()
    for item in rest:gmatch("[^;]+") do
        local name, l, x, y = item:match("^(.-)~([%d%.]+)~([%-%d%.]+)~([%-%d%.]+)$")
        l, x, y = tonumber(l), tonumber(x), tonumber(y)
        if name and name ~= "" and l and l >= 0 and l <= WAVE then
            learn(name, l, false, (x and x >= 0) and x or nil, (y and y >= 0) and y or nil)
        end
    end
end

-- "gr": someone just came in and asks for the clocks. One answer is enough, so wait a moment and stay quiet if
-- somebody else answers first.
BG.onMessage.gr = function()
    if not next(clocks) then return end
    local asked = GetTime()
    C_Timer.After(0.5 + math.random() * 2, function()
        if answeredAt >= asked then return end
        local list = {}
        for _, c in pairs(clocks) do if c.at then list[#list + 1] = c end end
        if #list > 0 then sendClocks(list, GetTime()) end
    end)
end

-- The graveyard you stand at: a map node whose name matches the subzone, or the subzone itself.
local function graveyardHere()
    local sub = GetSubZoneText and GetSubZoneText() or ""
    if sub == "" and GetMinimapZoneText then sub = GetMinimapZoneText() or "" end
    if sub == "" then return "Graveyard" end
    local low = sub:lower()
    for name in pairs(BG.nodes or {}) do
        local n = name:lower()
        if n == low or n:find(low, 1, true) or low:find(n, 1, true) then return name end
    end
    return sub
end

local function checkSpiritHealer()
    if not GetAreaSpiritHealerTime then return end
    local l = GetAreaSpiritHealerTime()
    if not (l and l > 0) then return end
    local now = GetTime()
    local name = graveyardHere()
    area.left, area.seen, area.name = l, now, name
    local c = clocks[keyOf(name)]
    local known = leftOf(c, now)
    if not (c and c.firstHand) or not known or math.abs(known - l) > 0.6 then
        local x, y = playerPos()
        learn(name, l, true, x, y)
    end
end

-- Your side's graveyards, the one you'd come back at first: nearest by map position, else soonest wave.
local function ourGraveyards(now)
    local me = BG:MySide()
    local list, seen = {}, {}
    local function add(name, x, y)
        local k = keyOf(name)
        if not k or seen[k] then return end
        seen[k] = true
        local c = clocks[k]
        list[#list + 1] = { name = name, left = leftOf(c, now), x = x or (c and c.x), y = y or (c and c.y) }
    end
    local start = START_GY[BG.kind or ""]
    if start then add(start[me]) end
    for name, n in pairs(BG.nodes or {}) do
        if (n.kind == "base" or n.kind == "gy") and n.owner == me and not n.contestedBy and not n.destroyed then
            add(name, n.pos and n.pos[1], n.pos and n.pos[2])
        end
    end
    -- Graveyards learned here that aren't map nodes (Warsong Gulch, starting graveyards, other battlegrounds).
    for k, c in pairs(clocks) do
        if not seen[k] and not (BG.nodes and BG.nodes[c.name]) then add(c.name) end
    end
    local px, py = playerPos()
    for _, g in ipairs(list) do g.d = (px and g.x) and ((g.x - px) ^ 2 + (g.y - py) ^ 2) or nil end
    table.sort(list, function(a, b)
        if a.d and b.d then return a.d < b.d end
        if a.d or b.d then return a.d ~= nil end
        if a.left and b.left then return a.left < b.left end
        if a.left or b.left then return a.left ~= nil end
        return a.name < b.name
    end)
    return list
end

local SAMPLE = {
    WSG = { { "Graveyard", 26 } },
    AB = { { "Lumber Mill", 4 }, { "Farm", 13 }, { "Gold Mine", nil }, { "Defiler's Den", 9 } },
    AV = { { "Iceblood Graveyard", 11 }, { "Frostwolf Graveyard", 22 }, { "Frostwolf Relief Hut", 6 }, { "Snowfall Graveyard", nil } },
}
local function sampleGraveyards(kind, now, start)
    local list = {}
    for _, s in ipairs(SAMPLE[kind] or SAMPLE.AB) do
        list[#list + 1] = { name = s[1], left = s[2] and (WAVE - ((now - start + WAVE - s[2]) % WAVE)) or nil }
    end
    return list
end

---------------------------------------------------------------------------
-- Frame
---------------------------------------------------------------------------
-- The medallion: the resurrection spell icon in a bevelled ring. A cooldown swipe darkens the part of the wave
-- still to wait, so the icon lights up clockwise as the wave comes, like a spell coming off cooldown. The look
-- follows the Encore Look setting (UI.look): copper ring and gem, a flat dark ring, or the game's grey metal ring.
local holder, f

local RES_ICON = "Interface\\Icons\\Spell_Holy_Resurrection"
local RIM = {
    encore = { light = { 0.98, 0.70, 0.34 }, dark = { 0.33, 0.19, 0.07 } },
    modern = { light = { 0.23, 0.19, 0.16 }, dark = { 0.23, 0.19, 0.16 } },
    blizz = { light = { 0.86, 0.81, 0.69 }, dark = { 0.29, 0.27, 0.24 } },
}
local RIM_LATE = { light = { 1, 0.42, 0.32 }, dark = { 0.36, 0.05, 0.03 } }

local function rim() return RIM[UI.look] or RIM.encore end
local function numColour() return UI.look == "modern" and UI.INK or UI.GOLD end

-- Numbers and names in the look's own font: Marcellus SC (Encore), Barlow (Modern), the game font (Blizzlike).
local function font(fs, size, title)
    local file = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    if title and UI.look == "modern" then file = UI.FONT_MODERN
    elseif title and UI.look ~= "blizz" then file = UI.FONT_TITLE end
    if not fs:SetFont(file, size, "OUTLINE") then fs:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, "OUTLINE") end
end

local function circle(parent, layer, size, sub)
    local t = parent:CreateTexture(nil, layer, nil, sub or 0)
    t:SetTexture(CIRCLE)
    t:SetSize(size, size)
    t:SetPoint("CENTER")
    return t
end

-- Light on top and dark below reads as a raised edge; the other way round as a sunken one.
local function shade(t, top, bottom)
    t:SetVertexColor(1, 1, 1, 1)
    if t.SetGradient and CreateColor then
        t:SetGradient("VERTICAL", CreateColor(bottom[1], bottom[2], bottom[3], 1), CreateColor(top[1], top[2], top[3], 1))
    else
        t:SetVertexColor((top[1] + bottom[1]) / 2, (top[2] + bottom[2]) / 2, (top[3] + bottom[3]) / 2, 1)
    end
end

local function roundIcon(parent, size)
    local icon = parent:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(RES_ICON)
    icon:SetSize(size, size)
    icon:SetPoint("CENTER")
    if parent.CreateMaskTexture and icon.AddMaskTexture then
        icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        local mask = parent:CreateMaskTexture()
        mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(icon)
        icon:AddMaskTexture(mask)
    else
        icon:SetTexCoord(0.15, 0.85, 0.15, 0.85)
    end
    return icon
end

local function swipe(parent, size)
    local cd = CreateFrame("Cooldown", nil, parent, "CooldownFrameTemplate")
    cd:ClearAllPoints() -- the template fills its whole parent; keep the swipe on the icon
    cd:SetSize(size, size)
    cd:SetPoint("CENTER")
    if cd.SetSwipeTexture then cd:SetSwipeTexture(CIRCLE) end
    if cd.SetSwipeColor then cd:SetSwipeColor(0, 0, 0, 0.74) end
    if cd.SetDrawEdge then cd:SetDrawEdge(size >= 40) end
    if cd.SetDrawBling then cd:SetDrawBling(false) end
    if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(true) end
    cd.noCooldownCount = true -- keep OmniCC and the like from adding their own numbers
    if cd.EnableMouse then cd:EnableMouse(false) end
    return cd
end

-- size: the ring's outer size. Big medallions get a bevelled ring, a glow for the last seconds and a number on the
-- icon; small ones (list rows) just a thin ring.
local function medallion(parent, size, withNumber)
    local m = CreateFrame("Frame", nil, parent)
    m:SetSize(size, size)
    local small = size < 40
    local glow = circle(m, "BACKGROUND", size * 1.3, 0)
    glow:SetVertexColor(1, 0.16, 0.08, 1)
    if glow.SetBlendMode then glow:SetBlendMode("ADD") end
    glow:Hide()
    local outer = circle(m, "BORDER", size, 0)
    local inner = not small and circle(m, "BORDER", math.floor(size * 0.92 + 0.5), 1)
    local hole = circle(m, "BORDER", small and size - 2 or math.floor(size * 0.86 + 0.5), 2)
    hole:SetVertexColor(0, 0, 0, 1)
    local iconSize = small and size - 4 or math.floor(size * 0.8 + 0.5)
    m.icon = roundIcon(m, iconSize)
    -- Graveyards nobody has timed yet: the icon stays dark.
    m.unknown = circle(m, "ARTWORK", iconSize, 2)
    m.unknown:SetVertexColor(0, 0, 0, 0.74)
    local over = CreateFrame("Frame", nil, m)
    over:SetAllPoints()
    over:SetFrameLevel(m:GetFrameLevel() + 1)
    m.cd = swipe(over, iconSize)
    m.cd:SetFrameLevel(over:GetFrameLevel())
    if withNumber then
        local top = CreateFrame("Frame", nil, m)
        top:SetAllPoints()
        top:SetFrameLevel(over:GetFrameLevel() + 3)
        m.num = top:CreateFontString(nil, "OVERLAY")
        font(m.num, math.floor(size * (UI.look == "modern" and 0.36 or 0.33) + 0.5), true)
        m.num:SetPoint("CENTER", 0, -1)
        m.num:SetShadowOffset(1, -1)
        m.num:SetShadowColor(0, 0, 0, 1)
        if not small and UI.Gem then m.gem = UI.Gem(top, "TOP", 0, -1) end
    end

    function m:Paint(late)
        if self.paintedLate == late then return end
        self.paintedLate = late
        local r = late and RIM_LATE or rim()
        shade(outer, r.light, r.dark)
        if inner then shade(inner, r.dark, r.light) end
        if self.num then UI.Color(self.num, late and RED_TEXT or numColour()) end
    end

    function m:Draw(l, late)
        late = late and true or false
        self:Paint(late)
        if l then
            local waveStart = GetTime() + l - WAVE
            if not self.start or math.abs(self.start - waveStart) > 0.2 then
                self.start = waveStart
                self.cd:SetCooldown(waveStart, WAVE)
            end
            self.cd:Show()
            self.unknown:Hide()
            self.icon:SetDesaturated(false)
        else
            self.start = nil
            self.cd:Hide()
            self.unknown:Show()
            self.icon:SetDesaturated(true)
        end
        if self.num then self.num:SetText(l and math.ceil(l) or "?") end
        if late and not small then
            glow:SetAlpha(0.35 + 0.4 * math.abs(math.sin(GetTime() * 6)))
            glow:Show()
        else
            glow:Hide()
        end
    end
    return m
end

local function box(parent, w, h)
    local b = CreateFrame("Frame", nil, parent)
    b:SetSize(w, h)
    UI.Panel(b, 0.92)
    return b
end

-- One graveyard (Warsong Gulch): a big medallion with the graveyard's name on a plate under it.
local function buildSingle()
    local s = CreateFrame("Frame", nil, holder)
    s:SetSize(110, 128)
    s:SetPoint("TOP")
    s.med = medallion(s, 104, true)
    s.med:SetPoint("TOP", 0, -3)
    local plate = box(s, 100, 20)
    plate:SetPoint("TOP", s.med, "BOTTOM", 0, 8)
    plate:SetFrameLevel(s.med:GetFrameLevel() + 6)
    if UI.look == "modern" then
        local line = plate:CreateTexture(nil, "ARTWORK")
        line:SetColorTexture(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 1)
        line:SetPoint("BOTTOMLEFT", 1, 1)
        line:SetPoint("BOTTOMRIGHT", -1, 1)
        line:SetHeight(2)
    end
    plate.text = plate:CreateFontString(nil, "OVERLAY")
    font(plate.text, UI.look == "modern" and 11 or 12, UI.look ~= "blizz")
    plate.text:SetPoint("CENTER", 0, UI.look == "modern" and 1 or 0)
    plate.text:SetWordWrap(false)
    s.plate = plate
    function s:Draw(g, late)
        self.med:Draw(g.left, late)
        local name = UI.look == "modern" and g.name:upper() or g.name
        if self.plate.name ~= name then
            self.plate.name = name
            self.plate.text:SetText(name)
            self.plate:SetWidth(math.max(70, math.min(190, self.plate.text:GetStringWidth() + 26)))
        end
        UI.Color(self.plate.text, UI.look == "encore" and UI.INK or (UI.look == "blizz" and UI.GOLD or UI.INK))
        self:SetWidth(math.max(110, self.plate:GetWidth()))
    end
    function s:DrawList(list) self:Draw(list[1], list[1].left and list[1].left <= LATE) end
    return s
end

local MAX_LIST = 10
local ROW_H = 26
local LIST_W = 236
local HEAD_H = 80

-- Several graveyards: the one you'd come back at as a medallion with its name, the others as rows with a small
-- medallion of their own.
local function buildList()
    local b = box(holder, LIST_W, HEAD_H)
    b:SetPoint("TOP")
    UI.Gem(b, "TOPRIGHT", -1, -1)
    b.med = medallion(b, 64, true)
    b.med:SetPoint("TOPLEFT", 8, -8)
    local title = b:CreateFontString(nil, "OVERLAY")
    if UI.look == "modern" then
        font(title, 11, true)
        title:SetText("RESURRECTION")
        UI.Color(title, UI.COPPER)
    else
        UI.TitleFont(title, 13)
        title:SetText("Resurrection")
    end
    title:SetPoint("TOPLEFT", b.med, "TOPRIGHT", 10, -8)
    b.first = b:CreateFontString(nil, "OVERLAY")
    font(b.first, 14, UI.look ~= "blizz")
    b.first:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    b.first:SetWidth(LIST_W - 64 - 30)
    b.first:SetJustifyH("LEFT")
    b.first:SetWordWrap(false)
    b.hint = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    b.hint:SetPoint("TOPLEFT", b.first, "BOTTOMLEFT", 0, -3)
    b.hint:SetText("Nearest graveyard")
    UI.Color(b.hint, UI.DIM)
    b.sep = b:CreateTexture(nil, "ARTWORK")
    b.sep:SetPoint("TOPLEFT", 8, -HEAD_H + 4)
    b.sep:SetPoint("TOPRIGHT", -8, -HEAD_H + 4)
    b.sep:SetHeight(1)
    local sc = UI.look == "modern" and { 0.16, 0.14, 0.13 } or UI.COPPER
    if UI.look == "encore" and UI.Fade then
        UI.Fade(b.sep, "HORIZONTAL", sc[1], sc[2], sc[3], 0, sc[1], sc[2], sc[3], 0.7)
        -- Brightest in the middle: two halves fading out to the sides.
        b.sep:ClearAllPoints()
        b.sep:SetPoint("TOPLEFT", 8, -HEAD_H + 4)
        b.sep:SetPoint("TOPRIGHT", b, "TOP", 0, -HEAD_H + 4)
        b.sep2 = b:CreateTexture(nil, "ARTWORK")
        b.sep2:SetPoint("TOPLEFT", b.sep, "TOPRIGHT")
        b.sep2:SetPoint("TOPRIGHT", -8, -HEAD_H + 4)
        b.sep2:SetHeight(1)
        UI.Fade(b.sep2, "HORIZONTAL", sc[1], sc[2], sc[3], 0.7, sc[1], sc[2], sc[3], 0)
    else
        b.sep:SetColorTexture(sc[1], sc[2], sc[3], UI.look == "modern" and 1 or 0.5)
    end
    b.rows = {}
    for i = 1, MAX_LIST - 1 do
        local r = CreateFrame("Frame", nil, b)
        r:SetSize(LIST_W - 16, ROW_H)
        r:SetPoint("TOPLEFT", 8, -HEAD_H + 1 - (i - 1) * ROW_H)
        r.med = medallion(r, 22, false)
        r.med:SetPoint("LEFT", 2, 0)
        r.name = r:CreateFontString(nil, "OVERLAY")
        font(r.name, 12, false)
        r.name:SetPoint("LEFT", r.med, "RIGHT", 8, 0)
        r.name:SetWidth(LIST_W - 16 - 22 - 10 - 36)
        r.name:SetJustifyH("LEFT")
        r.name:SetWordWrap(false)
        r.time = r:CreateFontString(nil, "OVERLAY")
        font(r.time, 15, true)
        r.time:SetPoint("RIGHT", -2, 0)
        r.time:SetWidth(32)
        r.time:SetJustifyH("RIGHT")
        r:Hide()
        b.rows[i] = r
    end
    function b:DrawList(list)
        local g1 = list[1]
        local late1 = g1.left and g1.left <= LATE
        self.med:Draw(g1.left, late1)
        self.first:SetText(g1.name)
        UI.Color(self.first, late1 and RED_TEXT or (UI.look == "modern" and UI.INK or UI.GOLD))
        local n = math.min(#list, MAX_LIST)
        for i = 1, MAX_LIST - 1 do
            local r, g = self.rows[i], list[i + 1]
            if g and i + 1 <= n then
                local l = g.left
                local late = l and l <= LATE
                r.med:Draw(l, late)
                r.name:SetText(g.name)
                UI.Color(r.name, l and UI.INK or UI.DIM)
                r.time:SetText(l and math.ceil(l) or "?")
                UI.Color(r.time, (late and RED_TEXT) or (l and numColour()) or UI.DIM)
                r:Show()
            else
                r:Hide()
            end
        end
        local more = n > 1
        self.sep:SetShown(more)
        if self.sep2 then self.sep2:SetShown(more) end
        self:SetHeight(HEAD_H + (more and ((n - 1) * ROW_H + 4) or -6))
    end
    return b
end

---------------------------------------------------------------------------
-- Shared bits for the cast bar and dial styles
---------------------------------------------------------------------------
local MODERN_EDGE = { 0.23, 0.19, 0.16 }
-- The look's edge for small parts: copper (Encore), the quiet dark edge (Modern), grey (Blizzlike).
local function edgeColour() return UI.look == "modern" and MODERN_EDGE or UI.COPPER end
-- The other graveyards' fill, quieter than the leading one.
local OTHER = { encore = { 0.69, 0.54, 0.29 }, modern = { 0.44, 0.39, 0.35 }, blizz = { 0.62, 0.55, 0.36 } }
local function otherColour() return OTHER[UI.look] or OTHER.encore end
local function pulse() return 0.55 + 0.45 * math.abs(math.sin(GetTime() * 6)) end

-- "Resurrection" over a list: the look's title font, copper capitals in Modern.
local function listTitle(parent)
    local title = parent:CreateFontString(nil, "OVERLAY")
    if UI.look == "modern" then
        font(title, 11, true)
        title:SetText("RESURRECTION")
        UI.Color(title, UI.COPPER)
    else
        UI.TitleFont(title, 13)
        title:SetText("Resurrection")
    end
    return title
end

local function pane(w, h)
    local b = box(holder, w, h)
    b:SetPoint("TOP")
    UI.Gem(b, "TOPRIGHT", -1, -1)
    return b
end

---------------------------------------------------------------------------
-- Cast bars: each graveyard is a bar that fills up toward its next wave, like the game's cast bar, with a spark
-- at the edge and a tick every 10 seconds. The graveyard you'd come back at gets the big bar.
---------------------------------------------------------------------------
local BAR_TEX = "Interface\\TargetingFrame\\UI-StatusBar"
local SPARK_TEX = "Interface\\CastingBar\\UI-CastingBar-Spark"
local BARS_W = 250
local BIG_H, SMALL_H = 24, 16

local function castBar(parent, h, big)
    local r = CreateFrame("Frame", nil, parent)
    r:SetSize(BARS_W - 16, h)
    local icon = r:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(RES_ICON)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetSize(h - 2, h - 2)
    r.icon = icon
    r.iconEdge = CreateFrame("Frame", nil, r)
    r.iconEdge:SetPoint("TOPLEFT")
    r.iconEdge:SetSize(h, h)
    UI.Border(r.iconEdge, edgeColour(), 1)
    local track = CreateFrame("Frame", nil, r)
    track:SetPoint("TOPLEFT", h - 1, 0)
    track:SetPoint("BOTTOMRIGHT")
    local bg = track:CreateTexture(nil, "BACKGROUND")
    bg:SetPoint("TOPLEFT", 1, -1)
    bg:SetPoint("BOTTOMRIGHT", -1, 1)
    if UI.look == "modern" then bg:SetColorTexture(0.055, 0.047, 0.05, 0.95)
    else UI.Fade(bg, "VERTICAL", 0.10, 0.08, 0.06, 0.95, 0, 0, 0, 0.95) end
    UI.Border(track, edgeColour(), 1)
    r.track = track
    r.trackW = BARS_W - 16 - h - 1 - 2
    local fill = track:CreateTexture(nil, "ARTWORK")
    if UI.look == "modern" then fill:SetColorTexture(1, 1, 1, 1) else fill:SetTexture(BAR_TEX) end
    fill:SetPoint("TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMLEFT", 1, 1)
    r.fill = fill
    for i = 1, 2 do
        local t = track:CreateTexture(nil, "ARTWORK", nil, 2)
        t:SetColorTexture(0, 0, 0, 0.55)
        t:SetSize(1, h - 2)
        t:SetPoint("LEFT", 1 + math.floor(r.trackW * i / 3 + 0.5), 0)
    end
    if big then
        local spark = track:CreateTexture(nil, "OVERLAY")
        if UI.look == "modern" then
            spark:SetColorTexture(1, 1, 1, 0.95)
            spark:SetSize(2, h - 2)
        else
            spark:SetTexture(SPARK_TEX)
            if spark.SetBlendMode then spark:SetBlendMode("ADD") end
            spark:SetSize(16, h * 2.2)
        end
        r.spark = spark
    end
    r.name = track:CreateFontString(nil, "OVERLAY")
    font(r.name, big and (UI.look == "modern" and 12 or 13) or 11, big and UI.look ~= "blizz")
    r.name:SetPoint("LEFT", 6, 0)
    r.name:SetWidth(r.trackW - 40)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.time = track:CreateFontString(nil, "OVERLAY")
    font(r.time, big and 17 or 13, true)
    r.time:SetPoint("RIGHT", -5, 0)
    r.time:SetJustifyH("RIGHT")

    function r:Draw(g)
        local l = g.left
        local late = l and l <= LATE
        local p = l and (1 - l / WAVE) or 0
        local c = late and RED or (big and (UI.look == "modern" and UI.COPPER or UI.GOLD) or otherColour())
        self.fill:SetVertexColor(c[1], c[2], c[3], 1)
        self.fill:SetWidth(math.max(0.01, self.trackW * p))
        self.fill:SetShown(l ~= nil and p > 0.005)
        if self.spark then
            self.spark:SetShown(l ~= nil)
            self.spark:ClearAllPoints()
            self.spark:SetPoint("CENTER", self.track, "LEFT", 1 + self.trackW * p, 0)
            self.spark:SetAlpha(late and pulse() or 1)
        end
        local edge = late and RED or edgeColour()
        if self.track.SetBorderColor then self.track:SetBorderColor(edge, 1) end
        if self.iconEdge.SetBorderColor then self.iconEdge:SetBorderColor(edge, 1) end
        self.icon:SetDesaturated(l == nil)
        self.icon:SetAlpha(l and 1 or 0.5)
        self.name:SetText(UI.look == "modern" and g.name:upper() or g.name)
        UI.Color(self.name, l and { 1, 1, 1 } or UI.DIM)
        self.time:SetText(l and math.ceil(l) or "?")
        UI.Color(self.time, (late and RED_TEXT) or (l and { 1, 1, 1 }) or UI.DIM)
    end
    return r
end

local function buildBars()
    local b = pane(BARS_W, 60)
    local title = listTitle(b)
    title:SetPoint("TOPLEFT", 9, -7)
    b.hint = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    b.hint:SetPoint("TOPRIGHT", -12, -8)
    b.hint:SetText("Nearest first")
    UI.Color(b.hint, UI.DIM)
    b.big = castBar(b, BIG_H, true)
    b.big:SetPoint("TOPLEFT", 8, -24)
    b.rows = {}
    for i = 1, MAX_LIST - 1 do
        local r = castBar(b, SMALL_H, false)
        r:SetPoint("TOPLEFT", 8, -24 - BIG_H - 5 - (i - 1) * (SMALL_H + 4))
        r:Hide()
        b.rows[i] = r
    end
    function b:DrawList(list)
        self.big:Draw(list[1])
        local n = math.min(#list, MAX_LIST)
        for i = 1, MAX_LIST - 1 do
            local g = list[i + 1]
            if g and i + 1 <= n then self.rows[i]:Draw(g); self.rows[i]:Show() else self.rows[i]:Hide() end
        end
        self.hint:SetShown(n > 1)
        self:SetHeight(24 + BIG_H + 8 + (n - 1) * (SMALL_H + 4))
    end
    return b
end

---------------------------------------------------------------------------
-- Dial: thirty marks around a dark dial, one per second, going out as the wave comes; the last three turn red.
---------------------------------------------------------------------------
local PIP_OFF = { encore = { 0.35, 0.23, 0.11, 0.75 }, modern = { 1, 1, 1, 0.08 }, blizz = { 1, 1, 1, 0.13 } }

local function dial(parent, size, withSec)
    local d = CreateFrame("Frame", nil, parent)
    d:SetSize(size + 8, size + 8)
    local look = UI.look
    if look == "modern" then
        local edge = circle(d, "BACKGROUND", size + 2, 0)
        edge:SetVertexColor(MODERN_EDGE[1], MODERN_EDGE[2], MODERN_EDGE[3], 1)
    else
        local r = RIM[look] or RIM.encore
        local outer = circle(d, "BACKGROUND", size + 6, 0)
        shade(outer, r.light, r.dark)
        local black = circle(d, "BACKGROUND", size + 2, 1)
        black:SetVertexColor(0, 0, 0, 1)
    end
    local disc = circle(d, "BORDER", size, 0)
    if look == "modern" then disc:SetVertexColor(0.07, 0.063, 0.066, 0.96)
    elseif look == "blizz" then shade(disc, { 0.17, 0.17, 0.17 }, { 0.02, 0.02, 0.02 })
    else shade(disc, { 0.17, 0.12, 0.08 }, { 0.03, 0.02, 0.015 }) end
    d.pips = {}
    local radius = size / 2 - (size >= 100 and 9 or 7)
    local len = size >= 100 and 11 or 8
    local wid = look == "modern" and 2 or 3
    for i = 1, WAVE do
        local a = (i - 1) * 2 * math.pi / WAVE
        local t = d:CreateTexture(nil, "ARTWORK")
        t:SetColorTexture(1, 1, 1, 1)
        t:SetSize(wid, len)
        t:SetPoint("CENTER", d, "CENTER", radius * math.sin(a), radius * math.cos(a))
        if t.SetRotation then t:SetRotation(-a) end
        d.pips[i] = t
    end
    d.num = d:CreateFontString(nil, "OVERLAY")
    font(d.num, math.floor(size * (look == "modern" and 0.36 or 0.31) + 0.5), true)
    d.num:SetPoint("CENTER", 0, withSec and 4 or 0)
    d.num:SetShadowOffset(1, -1)
    d.num:SetShadowColor(0, 0, 0, 1)
    if withSec then
        d.sec = d:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        d.sec:SetPoint("TOP", d.num, "BOTTOM", 0, -2)
        d.sec:SetText(look == "modern" and "SEC" or "sec")
        UI.Color(d.sec, UI.DIM)
        d.gem = UI.Gem(d, "BOTTOM", 0, 5)
    end
    function d:Draw(l)
        local late = l and l <= LATE
        local on = l and math.ceil(l) or 0
        local lit = late and RED or (UI.look == "modern" and UI.COPPER or UI.GOLD)
        local off = PIP_OFF[UI.look] or PIP_OFF.encore
        local a = late and pulse() or 1
        for i, t in ipairs(self.pips) do
            if i <= on then t:SetVertexColor(lit[1], lit[2], lit[3], a) else t:SetVertexColor(off[1], off[2], off[3], off[4]) end
        end
        self.num:SetText(l and math.ceil(l) or "?")
        UI.Color(self.num, (late and RED_TEXT) or (l and numColour()) or UI.DIM)
    end
    return d
end

-- One graveyard: a big dial with the graveyard's name under it.
local function buildDialSingle()
    local s = CreateFrame("Frame", nil, holder)
    s:SetSize(126, 146)
    s:SetPoint("TOP")
    s.dial = dial(s, 118, true)
    s.dial:SetPoint("TOP")
    s.name = s:CreateFontString(nil, "OVERLAY")
    font(s.name, UI.look == "modern" and 12 or 13, UI.look ~= "blizz")
    s.name:SetPoint("TOP", s.dial, "BOTTOM", 0, 0)
    s.name:SetWordWrap(false)
    function s:DrawList(list)
        local g = list[1]
        self.dial:Draw(g.left)
        self.name:SetText(UI.look == "modern" and g.name:upper() or g.name)
        UI.Color(self.name, UI.look == "blizz" and UI.INK or (UI.look == "modern" and UI.INK or UI.GOLD))
        self:SetWidth(math.max(126, self.name:GetStringWidth() + 8))
    end
    return s
end

-- Several graveyards: a smaller dial for yours beside a short list; each other graveyard gets a six-step bar
-- (five seconds a step).
local DIAL_W = 300
local CHIP_H = 18
local function buildDialList()
    local b = pane(DIAL_W, 104)
    b.dial = dial(b, 88, false)
    b.dial:SetPoint("TOPLEFT", 6, -6)
    local side = DIAL_W - 88 - 8 - 6 - 18
    local title = listTitle(b)
    title:SetPoint("TOPLEFT", b.dial, "TOPRIGHT", 8, -6)
    b.first = b:CreateFontString(nil, "OVERLAY")
    font(b.first, UI.look == "modern" and 12 or 13, UI.look ~= "blizz")
    b.first:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
    b.first:SetWidth(side)
    b.first:SetJustifyH("LEFT")
    b.first:SetWordWrap(false)
    b.sep = b:CreateTexture(nil, "ARTWORK")
    local sc = UI.look == "modern" and { 0.16, 0.14, 0.13 } or UI.COPPER
    b.sep:SetColorTexture(sc[1], sc[2], sc[3], UI.look == "modern" and 1 or 0.45)
    b.sep:SetPoint("TOPLEFT", b.first, "BOTTOMLEFT", 0, -5)
    b.sep:SetSize(side, 1)
    b.rows = {}
    for i = 1, MAX_LIST - 1 do
        local r = CreateFrame("Frame", nil, b)
        r:SetSize(side, CHIP_H)
        r:SetPoint("TOPLEFT", b.sep, "BOTTOMLEFT", 0, -3 - (i - 1) * CHIP_H)
        r.time = r:CreateFontString(nil, "OVERLAY")
        font(r.time, 14, true)
        r.time:SetPoint("RIGHT")
        r.time:SetWidth(24)
        r.time:SetJustifyH("RIGHT")
        r.segs = {}
        for k = 6, 1, -1 do
            local t = r:CreateTexture(nil, "ARTWORK")
            t:SetSize(5, 6)
            t:SetPoint("RIGHT", -28 - (6 - k) * 6, 0)
            r.segs[k] = t
        end
        r.name = r:CreateFontString(nil, "OVERLAY")
        font(r.name, 12, false)
        r.name:SetPoint("LEFT")
        r.name:SetWidth(side - 28 - 36 - 4)
        r.name:SetJustifyH("LEFT")
        r.name:SetWordWrap(false)
        r:Hide()
        b.rows[i] = r
    end
    function b:DrawList(list)
        local g1 = list[1]
        self.dial:Draw(g1.left)
        self.first:SetText(UI.look == "modern" and g1.name:upper() or g1.name)
        local late1 = g1.left and g1.left <= LATE
        UI.Color(self.first, late1 and RED_TEXT or (UI.look == "modern" and UI.INK or UI.GOLD))
        local n = math.min(#list, MAX_LIST)
        local oc, off = otherColour(), PIP_OFF[UI.look] or PIP_OFF.encore
        for i = 1, MAX_LIST - 1 do
            local r, g = self.rows[i], list[i + 1]
            if g and i + 1 <= n then
                local l = g.left
                local late = l and l <= LATE
                local steps = l and math.ceil(l / 5) or 0
                for k, t in ipairs(r.segs) do
                    if k <= steps then
                        local c = late and RED or oc
                        t:SetColorTexture(c[1], c[2], c[3], 1)
                    else
                        t:SetColorTexture(off[1], off[2], off[3], off[4])
                    end
                end
                r.name:SetText(g.name)
                UI.Color(r.name, l and UI.INK or UI.DIM)
                r.time:SetText(l and math.ceil(l) or "?")
                UI.Color(r.time, (late and RED_TEXT) or (l and numColour()) or UI.DIM)
                r:Show()
            else
                r:Hide()
            end
        end
        self.sep:SetShown(n > 1)
        local rowsH = 6 + 13 + 3 + 16 + 6 + (n - 1) * CHIP_H + 6
        self:SetHeight(math.max(104, rowsH))
    end
    return b
end

-- Every style answers DrawList(list); the "Single" ones show only the first graveyard.
local BUILD = {
    medallionSingle = buildSingle, medallionList = buildList,
    barsSingle = buildBars, barsList = buildBars,
    dialSingle = buildDialSingle, dialList = buildDialList,
}

local function savedPos()
    local t = Q.db.frames.resTimer
    if type(t) ~= "table" then t = {}; Q.db.frames.resTimer = t end
    return t
end

local function placeHolder()
    holder:ClearAllPoints()
    local p = savedPos().point
    if type(p) == "table" and p[1] then holder:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else holder:SetPoint("CENTER", UIParent, "CENTER", 0, 160) end
end

local function makeHolder()
    holder = CreateFrame("Frame", "EncoreQoLResTimer", UIParent)
    holder:SetSize(80, 80)
    holder:SetFrameStrata("MEDIUM")
    holder:SetClampedToScreen(true)
    holder:SetMovable(true)
    holder:EnableMouse(true)
    holder:RegisterForDrag("LeftButton")
    holder:Hide()
    holder.styles = {}
    holder:SetScript("OnDragStart", function(self) if not f:Get("locked") then self:StartMoving() end end)
    holder:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint(1)
        savedPos().point = { p, rp, x, y }
    end)
    -- Right-click locks or unlocks.
    holder:SetScript("OnMouseUp", function(_, button)
        if button ~= "RightButton" then return end
        local lock = not f:Get("locked")
        f:Set("locked", lock)
        Q:Print(lock and "Resurrection timer locked. Right-click it again to move it." or "Resurrection timer unlocked: drag it to move it, right-click to lock.")
    end)

    -- Dashed-look outline and a label while unlocked.
    holder.mover = CreateFrame("Frame", nil, holder)
    holder.mover:SetPoint("TOPLEFT", -4, 4)
    holder.mover:SetPoint("BOTTOMRIGHT", 4, -4)
    holder.mover:SetFrameLevel(holder:GetFrameLevel() + 20)
    W.Border(holder.mover, W.GOLD, 0.9, "OVERLAY")
    local tag = holder.mover:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    tag:SetPoint("BOTTOM", holder.mover, "TOP", 0, 3)
    tag:SetText("Drag to move · right-click to lock")

    -- Red-edged in Encore and Blizzlike; Modern fills it red with white capitals.
    holder.die = box(holder, 100, 24)
    holder.die:SetPoint("TOP", holder, "BOTTOM", 0, -6)
    if holder.die.SetBorderColor then holder.die:SetBorderColor(RED, 1) end
    local dt = holder.die:CreateFontString(nil, "OVERLAY")
    font(dt, UI.look == "modern" and 12 or 14, true)
    dt:SetPoint("CENTER")
    if UI.look == "modern" then
        local fill = holder.die:CreateTexture(nil, "BACKGROUND", nil, 1)
        fill:SetPoint("TOPLEFT", 1, -1)
        fill:SetPoint("BOTTOMRIGHT", -1, 1)
        fill:SetColorTexture(0.78, 0.15, 0.11, 1)
        dt:SetText("DIE NOW")
        UI.Color(dt, { 1, 1, 1 })
    else
        dt:SetText("Die now")
        UI.Color(dt, RED)
    end
    holder.die:Hide()

    holder:SetScript("OnUpdate", function(self, elapsed)
        self.acc = (self.acc or 0) + elapsed
        if self.acc < 0.05 then return end
        self.acc = 0
        if f then f:Draw() end
    end)
    placeHolder()
end

---------------------------------------------------------------------------
-- Feature
---------------------------------------------------------------------------
local previewAt

f = Q.PvPScoped({
    id = "resTimer", tab = "pvp", section = "Battleground timers", name = "Resurrection timer",
    desc = "Each graveyard's spirit healer brings the dead back every 30 seconds on its own clock. The graveyard you'd come back at (the nearest) leads, dead or alive, with your side's other graveyards listed under it. Three styles: a medallion (the resurrection icon lights up clockwise as the wave comes), cast bars (each graveyard's bar fills up toward its wave) or a dial (one mark per second goes out). Red in the last 3 seconds with a \"Die now\" box underneath. Clocks are learned at the spirit healer and shared with your battleground group; a graveyard nobody has waited at yet stays dark and shows \"?\". Follows the Look setting (Encore, Modern or Blizzlike).",
    defaults = { style = "medallion", scale = 100, dieNow = true, onlyDead = false, wsgRing = true, locked = false },
    detect = { { addon = "HighGround" } },
    options = {
        { kind = "group", text = "Look" },
        { kind = "choice", key = "style", name = "Style", choices = { { "medallion", "Medallion" }, { "bars", "Cast bars" }, { "dial", "Dial" } },
          tip = "Medallion: the resurrection icon lights up as the wave comes. Cast bars: each graveyard's bar fills up toward its wave. Dial: one mark per second goes out as the wave comes. All follow the Look setting." },
        { kind = "slider", key = "scale", name = "Size", min = 50, max = 200, step = 5, fmt = function(v) return v .. "%" end },
        { kind = "check", key = "dieNow", name = "\"Die now\" box in the last 3 seconds" },
        { kind = "check", key = "onlyDead", name = "Show only while I'm dead" },
        { kind = "group", text = "Warsong Gulch" },
        { kind = "check", key = "wsgRing", name = "Just the timer, without the panel" },
        { kind = "group", text = "Position" },
        { kind = "check", key = "locked", name = "Lock position" },
        { kind = "button", name = "Preview", always = true, onClick = function(self) self:Preview(not self.previewing) end },
        { kind = "button", name = "Reset position", always = true, onClick = function() savedPos().point = nil if holder then placeHolder() end end },
        { kind = "note", text = "Unlocked, drag the timer to move it. Right-click the timer to lock or unlock it. Preview shows the battleground picked above under Customize for each battleground (Warsong Gulch when that's off)." },
    },
}, { "style", "scale", "dieNow", "onlyDead" })

local function show(name)
    for k, s in pairs(holder.styles) do if k ~= name then s:Hide() end end
    local s = holder.styles[name]
    if not s then
        s = BUILD[name]()
        holder.styles[name] = s
    end
    s:Show()
    return s
end

function f:Draw()
    if not holder then return end
    local now = GetTime()
    local live = self.active and inBattleground()
    local dead = UnitIsDeadOrGhost("player")
    local kind, list
    if live then
        if not dead and self:Live("onlyDead") then holder:Hide() return end
        kind = BG.kind
        list = ourGraveyards(now)
        if #list == 0 then holder:Hide() return end
    elseif self.previewing then
        kind = self:Saved().perBG and (self:Saved().editBG or "WSG") or "WSG"
        previewAt = previewAt or now
        list = sampleGraveyards(kind, now, previewAt)
        dead = false
    else
        holder:Hide()
        return
    end

    local first = list[1]
    local single = kind == "WSG" and self:Get("wsgRing")
    local style = self:Live("style")
    if not BUILD[(style or "") .. "List"] then style = "medallion" end
    if single and not first.left then holder:Hide() return end
    local s = show(style .. (single and "Single" or "List"))
    s:DrawList(list)
    holder:SetSize(s:GetWidth(), s:GetHeight())
    local scale = (tonumber(self:Live("scale")) or 100) / 100
    if math.abs(holder:GetScale() - scale) > 0.001 then holder:SetScale(scale) end
    local late = first.left and first.left <= LATE
    holder.die:SetShown(late and not dead and self:Live("dieNow") and true or false)
    holder.mover:SetShown(not self:Get("locked"))
    holder:Show()
end

function f:Preview(on)
    if not holder then makeHolder() end
    self.previewing = on
    previewAt = nil
    self:Draw()
end

local lastInBG
local function zone()
    local inside = inBattleground()
    local here = inside and (select(8, GetInstanceInfo()) or 0) or false
    if here ~= lastInBG then
        lastInBG = here
        wipe(clocks)
        wipe(lastSent)
        if inside then C_Timer.After(4, function() if inBattleground() and not next(clocks) then BG:Send("gr") end end) end
    end
end

function f:Enable()
    if not holder then makeHolder() end
    BG:Use()
    lastInBG = nil
    zone()
    self:On("PLAYER_ENTERING_WORLD", zone)
    self:On("ZONE_CHANGED_NEW_AREA", zone)
    -- Coming back to life at a spirit healer means that graveyard's wave just happened.
    local function alive()
        if inBattleground() and area.left and GetTime() - area.seen < 2 and area.left < 2 then learn(area.name, 0, true, playerPos()) end
        area.left = nil
    end
    self:On("PLAYER_ALIVE", alive)
    self:On("PLAYER_UNGHOST", alive)
    self:On("AREA_SPIRIT_HEALER_IN_RANGE", checkSpiritHealer)
    self:Ticker(0.25, function()
        if inBattleground() and UnitIsDeadOrGhost("player") then checkSpiritHealer() end
        self:Draw()
    end)
    self:Draw()
end

function f:OnOption() self:Draw() end

function f:Disable()
    BG:Release()
    if holder and not self.previewing then holder:Hide() end
end

Q:Feature(f)

-- For tests.
Q.ResClocks = clocks
Q.ResLearn = learn
Q.ResGraveyards = ourGraveyards
