-- Encore-Farm: the Gold per hour minimap button (Det, 2026-12-07). A classic round minimap button on the
-- minimap's edge; drag it around the ring. Left-click opens or closes the tracker, right-click gives a menu
-- (Start/Pause, Reset, How items are valued, hide the button). The tooltip shows the clock and both rates.
-- Like the Encore button (core Minimap.lua) it is parented to UIParent with no "Minimap" or LibDBIcon name, only
-- anchored to the minimap, so minimap button collectors leave it where it is. Its scale follows the minimap's.
-- Saved in EncoreFarmDB.settings.minimap: { angle, hidden }.
local _, ns = ...
local U = ns.UI
local G = ns.G
local UI = _G.EncoreEssentials.UI

local DEFAULT_ANGLE = 215 -- degrees, counter-clockwise from the right: lower left of the ring
local button

local function saved()
    local g = G.Settings()
    if type(g.minimap) ~= "table" then g.minimap = {} end
    return g.minimap
end

local function place()
    if not button then return end
    local mm = _G.Minimap
    if not mm then return end
    local scale = mm:GetEffectiveScale() / UIParent:GetEffectiveScale()
    if scale > 0 then button:SetScale(scale) end
    local a = math.rad(saved().angle or DEFAULT_ANGLE)
    local r = (mm:GetWidth() or 140) / 2 + 8
    button:ClearAllPoints()
    button:SetPoint("CENTER", mm, "CENTER", math.cos(a) * r, math.sin(a) * r)
    button:SetFrameStrata(mm:GetFrameStrata() or "MEDIUM")
    button:SetFrameLevel((mm:GetFrameLevel() or 1) + 8)
end

local function shownWanted()
    return not saved().hidden and _G.Minimap and _G.Minimap:IsShown()
end
local function refresh()
    if not button then return end
    button:SetShown(shownWanted() and true or false)
    place()
end

local function tooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
    GameTooltip:SetText("Gold per hour", UI.GOLD[1], UI.GOLD[2], UI.GOLD[3])
    local t = G.Totals()
    local secs = math.floor(G.Elapsed())
    local clock = ("%d:%02d:%02d"):format(math.floor(secs / 3600), math.floor(secs / 60) % 60, secs % 60)
    GameTooltip:AddDoubleLine("Session", clock .. (G.Running() and "" or " (paused)"), UI.INK[1], UI.INK[2], UI.INK[3], 1, 1, 1)
    GameTooltip:AddDoubleLine("Raw profit", UI.Coins(G.PerHour(t.vendor), true) .. " /h", UI.INK[1], UI.INK[2], UI.INK[3], 1, 1, 1)
    GameTooltip:AddDoubleLine("Potential profit", UI.Coins(G.PerHour(t.full), true) .. " /h", UI.INK[1], UI.INK[2], UI.INK[3],
        U.TEAL_SOFT[1], U.TEAL_SOFT[2], U.TEAL_SOFT[3])
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Left-click: open or close the tracker", UI.DIM[1], UI.DIM[2], UI.DIM[3])
    GameTooltip:AddLine("Right-click: menu   ·   Drag: move around the minimap", UI.DIM[1], UI.DIM[2], UI.DIM[3])
    UI.StyleTooltip()
    GameTooltip:Show()
end

local function menu(owner)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle("Gold per hour")
        root:CreateButton(G.Running() and "Pause" or (G.Empty() and "Start" or "Resume"), function() G.StartPause() end)
        root:CreateButton("Save and stop", function() G.SaveAndStop() end)
        root:CreateButton("Reset without saving", function() if G.Empty() then G.Reset() else StaticPopup_Show("ENCORE_FARM_RESET") end end)
        root:CreateButton("How items are valued", function() if G.ToggleValuation then G.ToggleValuation() end end)
        root:CreateButton("Open Farm history", function() G.ShowHistory() end)
        root:CreateDivider()
        root:CreateButton("Hide this button", function()
            G.SetMinimapButtonShown(false)
            print("|cffd9a066Encore-Farm|r: the Gold per hour button is hidden. Bring it back with /efarm button or in Options > AddOns > Encore Essentials > Encore-Farm.")
        end)
    end)
end

local function create()
    local b = CreateFrame("Button", "EncoreFarmButton", UIParent)
    b:SetSize(31, 31)
    b:SetClampedToScreen(true)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(20, 20)
    bg:SetPoint("TOPLEFT", 7, -5)
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("TOPLEFT", 7, -5)
    icon:SetTexture(U.TEX.market)
    -- Zoomed in on the bag and hourglass, past the ring (Det 2026-12-07), and cut round like the button.
    icon:SetTexCoord(0.2, 0.8, 0.255, 0.855)
    if b.CreateMaskTexture and icon.AddMaskTexture then
        local mask = b:CreateMaskTexture()
        mask:SetAllPoints(icon)
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        icon:AddMaskTexture(mask)
    end
    b.icon = icon
    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    b:SetScript("OnClick", function(self, which)
        if which == "RightButton" then menu(self) else G.Toggle() end
    end)
    b:SetScript("OnEnter", tooltip)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnDragStart", function(self)
        GameTooltip:Hide()
        self:SetScript("OnUpdate", function()
            local mm = _G.Minimap
            local mx, my = mm:GetCenter()
            if not mx then return end
            local cx, cy = GetCursorPosition()
            local sc = mm:GetEffectiveScale()
            saved().angle = math.deg(math.atan2(cy / sc - my, cx / sc - mx)) % 360
            place()
        end)
    end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    button = b

    -- Follow the minimap: shown and hidden with it, placed again when it is resized or rescaled.
    local mm = _G.Minimap
    if mm and mm.HookScript then
        mm:HookScript("OnShow", refresh)
        mm:HookScript("OnHide", refresh)
        mm:HookScript("OnSizeChanged", place)
    end
    refresh()
end

function G.SetMinimapButtonShown(on)
    saved().hidden = (not on) or nil
    if on and not button then create() end
    refresh()
end
function G.MinimapButtonShown() return not saved().hidden end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("UI_SCALE_CHANGED")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        if not saved().hidden then create() end
        -- The minimap can still be settling at login (other addons move or rescale it).
        C_Timer.After(2, place)
    else
        place()
    end
end)
