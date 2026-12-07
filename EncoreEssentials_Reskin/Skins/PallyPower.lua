-- Encore-Reskin: PallyPower redesigned as an Encore icon bar (Det 2026-12-07: "full redesign", "people dont use
-- seals, just keep aura and buffs").
--   [Aura] [Buff all]  [class][class][class] ...
-- Aura and Buff all are round medallions. Each class is a square tile: the class icon, its blessing as a badge in
-- the corner, a red dot counting the players who miss it, a thin bar draining as the blessing runs out and the time
-- under it. The tile's rim keeps PallyPower's own state colour (needs all / some / special / fine). Hovering a tile
-- pops its players out as slim chips above the bar (below it when the bar sits in the top half of the screen).
-- The seal and Righteous Fury button is hidden.
-- Everything is done from PallyPower's own update calls, so its secure click handling, assignments and saved
-- settings are untouched; turning the skin off (and reloading) gives PallyPower back exactly as it was.
local _, ns = ...
local R, UI = ns.R, ns.UI

local FLAT = "Interface\\Buttons\\WHITE8X8"
local DISC = UI.MEDIA .. "soft-corner" -- a white disc: kit art, used whole for round shapes and masks
local RING = UI.MEDIA .. "soft-ring"
local TILE, GAP, MED = 34, 6, 42
local CHIP_W, CHIP_H, CHIP_GAP = 130, 20, 2
local UNDER = 18 -- room under a tile for its timer bar and time

local TILE_BACKDROP = { bgFile = FLAT, edgeFile = FLAT, tile = false, tileSize = 8, edgeSize = 1,
    insets = { left = 1, right = 1, top = 1, bottom = 1 } }

local function edgeColour()
    if UI.IsSoft() then return 0.88, 0.79, 0.66, 0.35 end
    return UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 0.9
end

local function region(name) return _G[name] end

local function place(r, ...)
    if not r then return end
    r:ClearAllPoints()
    r:SetPoint(...)
end

local function smallFont(fs, size)
    if not (fs and fs.GetFont) then return end
    local path, _, flags = fs:GetFont()
    if path then fs:SetFont(path, size, flags or "OUTLINE") end
end

-- a round mask on an icon texture (the kit's disc), so the game's square icon edge never shows
local function roundIcon(owner, tex)
    tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if owner.CreateMaskTexture and tex.AddMaskTexture then
        local mask = owner:CreateMaskTexture()
        mask:SetTexture(DISC, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(tex)
        tex:AddMaskTexture(mask)
    end
end

-- the red count dot (players missing a blessing): a disc behind PallyPower's own count text
local function countDot(b, text, size)
    if not text then return end
    local dot = b:CreateTexture(nil, "OVERLAY", nil, 2)
    dot:SetTexture(DISC)
    dot:SetVertexColor(0.86, 0.22, 0.20, 1)
    dot:SetSize(size, size)
    dot:SetPoint("CENTER", b, "TOPRIGHT", -3, -3)
    text:SetDrawLayer("OVERLAY", 3)
    place(text, "CENTER", dot, "CENTER", 0, 0)
    text:SetWidth(size + 6); text:SetJustifyH("CENTER")
    smallFont(text, 10)
    text:SetTextColor(1, 1, 1)
    b.encoreDot = dot
    local function sync()
        local t = text:GetText()
        dot:SetShown(t ~= nil and t ~= "")
    end
    hooksecurefunc(text, "SetText", sync)
    sync()
end

---------------------------------------------------------------------------
-- Class tiles
---------------------------------------------------------------------------
local function dressTile(b)
    if b.encoreTile then return end
    b.encoreTile = true
    local base = b:GetName()
    local icon, buff = region(base .. "ClassIcon"), region(base .. "BuffIcon")
    local time, time2 = region(base .. "Time"), region(base .. "Time2")
    if icon then
        place(icon, "TOPLEFT", b, "TOPLEFT", 3, -3)
        icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -3, 3)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    if buff then
        local back = b:CreateTexture(nil, "OVERLAY", nil, 0)
        back:SetSize(18, 18)
        back:SetPoint("CENTER", b, "BOTTOMRIGHT", -2, 2)
        back:SetColorTexture(edgeColour())
        buff:SetDrawLayer("OVERLAY", 1)
        buff:SetSize(16, 16)
        place(buff, "CENTER", back, "CENTER", 0, 0)
        buff:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.encoreBadge = back
    end
    countDot(b, region(base .. "Text"), 14)
    -- the timer bar: a dark track under the tile and a fill that drains, coloured like PallyPower's time text
    local track = b:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 1, -3)
    track:SetPoint("TOPRIGHT", b, "BOTTOMRIGHT", -1, -3)
    track:SetHeight(3)
    track:SetColorTexture(0, 0, 0, 0.7)
    local fill = b:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", track, "TOPLEFT")
    fill:SetHeight(3)
    fill:SetColorTexture(1, 1, 1, 1)
    fill:Hide()
    b.encoreTrack, b.encoreFill = track, fill
    if time then
        place(time, "TOP", track, "BOTTOM", 0, -1)
        time:SetWidth(TILE + GAP); time:SetJustifyH("CENTER")
        smallFont(time, 9)
    end
    if time2 then R.Hush(time2) end
end

-- After PallyPower fills a class tile: the bar follows the blessing that is running (the class-wide one, or the
-- single blessings when no class-wide blessing is assigned); the time text shows that one too.
local function paintTile(b, ce, cd, se, sd)
    if not (b and b.encoreFill) then return end
    local base = b:GetName()
    local time, time2 = region(base .. "Time"), region(base .. "Time2")
    local left, full = ce, cd
    if (not ce or ce == 9999) and se and se ~= 9999 then
        left, full = se, sd
        if time and time2 then
            time:SetText(time2:GetText())
            time:SetTextColor(time2:GetTextColor())
        end
    end
    if left and left ~= 9999 and full and full > 0 then
        local ratio = math.max(0, math.min(1, left / full))
        local w = (TILE - 2) * ratio
        if w < 1 then b.encoreFill:Hide() else
            b.encoreFill:SetWidth(w)
            if time then b.encoreFill:SetVertexColor(time:GetTextColor()) end
            b.encoreFill:Show()
        end
    else
        b.encoreFill:Hide()
    end
end

---------------------------------------------------------------------------
-- Player chips (and the Oath of Light chip on Forever)
---------------------------------------------------------------------------
local function dressChip(b)
    if b.encoreChip then return end
    b.encoreChip = true
    local base = b:GetName()
    local buff, time = region(base .. "BuffIcon"), region(base .. "Time")
    local name, rng, dead, tank = region(base .. "Name"), region(base .. "Rng"), region(base .. "Dead"), region(base .. "TankIcon")
    if buff then
        buff:SetSize(14, 14)
        place(buff, "LEFT", b, "LEFT", 4, 0)
        buff:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    if time then
        place(time, "RIGHT", b, "RIGHT", -5, 0)
        time:SetWidth(34); time:SetJustifyH("RIGHT")
        smallFont(time, 10)
    end
    if rng then place(rng, "RIGHT", time or b, time and "LEFT" or "RIGHT", -2, 0); rng:SetWidth(8) end
    if dead then place(dead, "RIGHT", rng or time or b, (rng or time) and "LEFT" or "RIGHT", -1, 0); dead:SetWidth(8) end
    if tank and buff then
        tank:SetSize(10, 10)
        place(tank, "CENTER", buff, "TOPLEFT", 1, -1)
        tank:SetDrawLayer("OVERLAY", 2)
    end
    if name then
        place(name, "LEFT", buff or b, buff and "RIGHT" or "LEFT", 4, 0)
        name:SetPoint("RIGHT", dead or rng or time or b, (dead or rng or time) and "LEFT" or "RIGHT", -2, 0)
        name:SetHeight(14); name:SetJustifyH("LEFT")
        smallFont(name, 10)
    end
    -- the Oath of Light chip carries the class button's regions: no class icon, count left of the time
    local text = region(base .. "Text")
    if text then place(text, "RIGHT", time or b, time and "LEFT" or "RIGHT", -2, 0); text:SetJustifyH("RIGHT") end
    local time2 = region(base .. "Time2")
    if time2 then R.Hush(time2) end
end

---------------------------------------------------------------------------
-- Aura and Buff all medallions
---------------------------------------------------------------------------
local function dressMedallion(b)
    if not b or b.encoreRing then return end
    local base = b:GetName()
    local shadow = b:CreateTexture(nil, "BACKGROUND", nil, 0)
    shadow:SetTexture(DISC); shadow:SetVertexColor(0, 0, 0, 0.5)
    shadow:SetSize(MED + 6, MED + 6); shadow:SetPoint("CENTER", 0, -1)
    -- the state colour (PallyPower's own preset) shows as a ring round the icon
    local ring = b:CreateTexture(nil, "BACKGROUND", nil, 1)
    ring:SetTexture(DISC); ring:SetAllPoints()
    ring:SetVertexColor(0.3, 0.3, 0.3, 1)
    b.encoreRing = ring
    local icon = region(base .. "Icon")
    if icon then
        place(icon, "TOPLEFT", b, "TOPLEFT", 4, -4)
        icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -4, 4)
        roundIcon(b, icon)
    end
    local edge = b:CreateTexture(nil, "OVERLAY", nil, 0)
    edge:SetTexture(RING); edge:SetAllPoints()
    edge:SetVertexColor(edgeColour())
    -- Buff all: count dot, time under it
    countDot(b, region(base .. "Text"), 16)
    local time = region(base .. "Time")
    if time then
        place(time, "TOP", b, "BOTTOM", 0, -2)
        time:SetWidth(MED + 8); time:SetJustifyH("CENTER")
        smallFont(time, 10)
    end
    if region(base .. "Time2") then R.Hush(region(base .. "Time2")) end
    -- Aura: another paladin in the group on the same aura shows under it
    local p1 = region(base .. "Player1")
    if p1 then
        place(p1, "TOP", b, "BOTTOM", 0, -14)
        p1:SetWidth(MED + 30); p1:SetJustifyH("CENTER")
        smallFont(p1, 9)
    end
    if region(base .. "Player2") then R.Hush(region(base .. "Player2")) end
end

---------------------------------------------------------------------------
-- Layout: PallyPower places its buttons in UpdateLayout (out of combat only); the bar is placed right after it.
---------------------------------------------------------------------------
local function chipsUp(header)
    local _, y = header:GetCenter()
    local ui = UIParent
    if not (y and ui and ui.GetHeight) then return true end
    local mine = y * (header:GetEffectiveScale() or 1)
    local half = ui:GetHeight() * (ui:GetEffectiveScale() or 1) / 2
    return mine < half
end

local function chipTop(up, slot)
    -- slot 1 is the chip next to the tile; the tile's top is at y = 0
    if up then return CHIP_H + 6 + (slot - 1) * (CHIP_H + CHIP_GAP) end
    return -(TILE + UNDER + (slot - 1) * (CHIP_H + CHIP_GAP))
end

local function arrange(pp)
    local h = pp.Header
    if not h or InCombatLockdown() then return end
    local aura, auto, rf = pp.auraButton, pp.autoButton, pp.rfButton
    if rf then rf:Hide() end
    for _, m in ipairs({ aura, auto }) do
        if m then m:SetSize(MED, MED); dressMedallion(m) end
    end
    if aura then place(aura, "TOPLEFT", h, "CENTER", 0, 4) end
    if auto then place(auto, "TOPLEFT", h, "CENTER", MED + 6, 4) end
    local x0 = 2 * MED + 6 + 12
    local up = chipsUp(h)
    for i, c in ipairs(pp.classButtons or {}) do
        c:SetSize(TILE, TILE)
        dressTile(c)
        local x = x0 + (i - 1) * (TILE + GAP)
        place(c, "TOPLEFT", h, "CENTER", x, 0)
        local slot = 1
        local ob = pp.oathButtons and pp.oathButtons[i]
        if ob then
            dressChip(ob)
            if ob:GetAttribute("Display") == 1 then
                ob:SetSize(CHIP_W, CHIP_H)
                place(ob, "TOPLEFT", h, "CENTER", x, chipTop(up, slot))
                slot = slot + 1
            end
        end
        for _, p in ipairs((pp.playerButtons or {})[i] or {}) do
            dressChip(p)
            p:SetSize(CHIP_W, CHIP_H)
            place(p, "TOPLEFT", h, "CENTER", x, chipTop(up, slot))
            slot = slot + 1
        end
    end
end

-- The Oath of Light timer sits inside the aura button on Forever (PallyPower puts its icon at the old wide button's
-- middle): moved to a badge on the medallion.
local function placeOathTimer(pp)
    local ot, aura = pp.oathTimer, pp.auraButton
    if not (ot and aura and ot.icon) or ot:GetParent() ~= aura then return end
    ot.icon:SetSize(16, 16)
    place(ot.icon, "CENTER", aura, "BOTTOMRIGHT", -3, 3)
    if ot.time then
        place(ot.time, "BOTTOM", aura, "TOP", 0, 2)
        ot.time:SetJustifyH("CENTER")
        smallFont(ot.time, 9)
    end
end

-- PallyPower's own look pass (texture/border options): flat tiles and chips with a kit edge; the medallions draw
-- their own shapes, so their square backdrop goes.
local function dressAll()
    local pp = _G.PallyPower
    if not pp then return end
    local er, eg, eb, ea = edgeColour()
    local function flat(b)
        if not (b and b.SetBackdrop) then return end
        local r, g, bl, a
        if b.GetBackdropColor then r, g, bl, a = b:GetBackdropColor() end
        b:SetBackdrop(TILE_BACKDROP)
        if r then b:SetBackdropColor(r, g, bl, a) end
        if b.encoreTile then b:SetBackdropBorderColor(0, 0, 0, 0.9) else b:SetBackdropBorderColor(er, eg, eb, ea) end
    end
    for i, c in ipairs(pp.classButtons or {}) do
        flat(c)
        if pp.oathButtons and pp.oathButtons[i] then flat(pp.oathButtons[i]) end
        for _, p in ipairs((pp.playerButtons or {})[i] or {}) do flat(p) end
    end
    for _, m in ipairs({ pp.auraButton, pp.autoButton }) do
        if m and m.SetBackdrop then pcall(m.SetBackdrop, m, nil) end
    end
end

R.Register("pallypower", {
    name = "PallyPower",
    addons = { "PallyPower" },
    about = "Redesigns PallyPower's buff bar as an Encore icon bar: aura and Buff all medallions, one small tile per class with its blessing, missing count and timer, players on hover. The seal button is hidden.",
    apply = function()
        local pp = _G.PallyPower
        if type(pp) ~= "table" then return end
        -- medallions take PallyPower's state colour on their ring, tiles keep it as their fill (shown as a rim)
        if type(pp.ApplyBackdrop) == "function" then
            local own = pp.ApplyBackdrop
            pp.ApplyBackdrop = function(self, button, preset)
                if button and button.encoreRing and type(preset) == "table" then
                    button.encoreRing:SetVertexColor(preset.r or 0.3, preset.g or 0.3, preset.b or 0.3, 1)
                    return
                end
                return own(self, button, preset)
            end
        end
        if type(pp.UpdateButton) == "function" then
            local own = pp.UpdateButton
            pp.UpdateButton = function(self, button, baseName, classID)
                local ce, cd, se, sd, nhave, nneed, nspecial = own(self, button, baseName, classID)
                pcall(paintTile, _G[baseName], ce, cd, se, sd)
                return ce, cd, se, sd, nhave, nneed, nspecial
            end
        end
        if pp.ApplySkin then hooksecurefunc(pp, "ApplySkin", dressAll) end
        if pp.UpdateLayout then hooksecurefunc(pp, "UpdateLayout", function(self) arrange(self); placeOathTimer(self) end) end
        if pp.UpdateOathTimer then hooksecurefunc(pp, "UpdateOathTimer", placeOathTimer) end
        -- the bar flips its chips when it is dragged across the middle of the screen
        if pp.DragStop then hooksecurefunc(pp, "DragStop", function(self) if not InCombatLockdown() then arrange(self) end end) end
        -- PallyPower builds its buttons as the player logs in; dress and place them once that is done
        local function settle()
            if not pp.Header then return end
            R.OutOfCombat(function()
                arrange(pp)
                dressAll()
                placeOathTimer(pp)
                if pp.UpdateRoster then pp:UpdateRoster() end
            end)
        end
        if IsLoggedIn and IsLoggedIn() then C_Timer.After(0, settle) else
            local f = CreateFrame("Frame")
            f:RegisterEvent("PLAYER_ENTERING_WORLD")
            f:SetScript("OnEvent", function(self) self:UnregisterAllEvents(); C_Timer.After(0, settle) end)
        end
    end,
})
