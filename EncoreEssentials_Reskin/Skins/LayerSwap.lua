-- Encore-Reskin: Layer-Swap redesigned in the Encore look (Det 2026-12-07: "do the other addons", after the PallyPower
-- redesign). Its panel gets an Encore title bar with Layer-Swap's logo in a round medallion over the corner, the
-- layer it reads as the big line under a small caps heading, Swap layer as the main (red) button and Host beside it,
-- copper headings for the lists and a highlight on the rows; the mini bar gets its logo in a ring. The menus, the
-- "moved back" box and the options page get the Encore panel and buttons.
-- Layer-Swap keeps placing and sizing everything itself (its panel grows for long lines), so only looks, fonts and
-- the parts it places once are changed: every click, list, timer and setting is Layer-Swap's own. Its background
-- see-through amount is kept.
local _, ns = ...
local R, UI = ns.R, ns.UI

local LOGO = "Interface\\AddOns\\LayerSwap\\Media\\logo"
local DISC = UI.MEDIA .. "soft-corner"
local RING = UI.MEDIA .. "soft-ring"
local TEAL = UI.TEAL or { 0.40, 0.72, 0.72 }

-- The frame's own background: its .bg, or else its first texture on the background layer.
local function background(f)
    if f.bg then return f.bg end
    for _, region in ipairs({ f:GetRegions() }) do
        if region:GetObjectType() == "Texture" and region:GetDrawLayer() == "BACKGROUND" then return region end
    end
end

local function plate(f)
    R.Plate(f, background(f), f.edges)
    R.Walk(f)
    f:HookScript("OnShow", function(self) R.Walk(self) end)
end

-- a round medallion (shadow, disc, icon cut round, kit ring) of the given size on parent
local function medallion(parent, size, icon)
    local m = CreateFrame("Frame", nil, parent)
    m:SetSize(size, size)
    m:SetFrameLevel((parent:GetFrameLevel() or 1) + 10)
    local shadow = m:CreateTexture(nil, "BACKGROUND", nil, 0)
    shadow:SetTexture(DISC); shadow:SetVertexColor(0, 0, 0, 0.55)
    shadow:SetSize(size + 6, size + 6); shadow:SetPoint("CENTER", 0, -1)
    local disc = m:CreateTexture(nil, "BACKGROUND", nil, 1)
    disc:SetTexture(DISC); disc:SetAllPoints(); disc:SetVertexColor(0.12, 0.09, 0.07, 1)
    local t = m:CreateTexture(nil, "ARTWORK")
    t:SetPoint("TOPLEFT", 4, -4); t:SetPoint("BOTTOMRIGHT", -4, 4)
    t:SetTexture(icon)
    if m.CreateMaskTexture and t.AddMaskTexture then
        local mask = m:CreateMaskTexture()
        mask:SetTexture(DISC, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(t)
        t:AddMaskTexture(mask)
    end
    local ring = m:CreateTexture(nil, "OVERLAY")
    ring:SetTexture(RING); ring:SetAllPoints()
    if UI.IsSoft() then ring:SetVertexColor(0.88, 0.79, 0.66, 0.5) else ring:SetVertexColor(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 1) end
    m.icon = t
    return m
end

local function heading(fs)
    if not fs then return end
    UI.Color(fs, UI.COPPER)
end

local function panel(p)
    plate(p)
    -- title bar: a faint warm strip and a hairline under it, the title in the kit's title font beside the medallion
    local bar = p:CreateTexture(nil, "BORDER", nil, 1)
    bar:SetPoint("TOPLEFT", 1, -1); bar:SetPoint("TOPRIGHT", -1, -1)
    bar:SetHeight(28)
    bar:SetColorTexture(0.88, 0.79, 0.66, 0.05)
    local line = p:CreateTexture(nil, "BORDER", nil, 2)
    line:SetPoint("TOPLEFT", bar, "BOTTOMLEFT"); line:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT")
    line:SetHeight(1)
    line:SetColorTexture(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 0.35)
    local m = medallion(p, 40, LOGO)
    m:SetPoint("TOPLEFT", p, "TOPLEFT", -12, 12)
    p.encoreMedallion = m
    if p.title then
        UI.TitleFont(p.title, 15)
        local _, _, _, _, y = p.title:GetPoint(1)
        p.title:ClearAllPoints()
        p.title:SetPoint("TOPLEFT", p, "TOPLEFT", 36, y or -10)
        p.title:SetPoint("TOPRIGHT", p, "TOPRIGHT", -(30 + 92 + 4), y or -10)
    end
    -- the layer: a small copper heading over it, the layer itself in the teal of Encore's marks
    heading(p.h1)
    heading(p.h2)
    if p.layer then
        local path, size, flags = p.layer:GetFont()
        if path then p.layer:SetFont(path, (size or 16) + 2, flags) end
        local busy = false
        local function teal(self)
            if busy then return end
            busy = true
            self:SetTextColor(TEAL[1] + 0.2, TEAL[2] + 0.15, TEAL[3] + 0.15)
            busy = false
        end
        teal(p.layer)
        hooksecurefunc(p.layer, "SetTextColor", teal)
    end
    if p.evict then p.evict:SetTextColor(0.91, 0.72, 0.29) end
    -- Swap layer is the main button; Host, the mini bar switch and the rest are the dark kit button
    R.Button(p.swapButton, true)
    R.Button(p.hostButton)
    R.Button(p.lineButton)
    R.Walk(p)
    -- rows: the copper hover tint instead of the white one
    for _, row in ipairs(p.rows or {}) do
        local hit = row.hit
        if hit then
            for _, r in ipairs({ hit:GetRegions() }) do
                if r.GetDrawLayer and r:GetDrawLayer() == "HIGHLIGHT" and r.SetColorTexture then
                    r:SetColorTexture(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 0.12)
                end
            end
        end
        if row.right then UI.Color(row.right, UI.DIM) end
    end
    if p.guildButton and p.guildButton.GetFontString then
        local fs = p.guildButton:GetFontString()
        if fs then UI.Color(fs, UI.GOLD) end
    end
end

local function miniBar(m)
    plate(m)
    if m.logo and not m.encoreRing then
        local ring = m.logo:CreateTexture(nil, "OVERLAY")
        ring:SetTexture(RING)
        ring:SetPoint("TOPLEFT", -2, 2); ring:SetPoint("BOTTOMRIGHT", 2, -2)
        ring:SetVertexColor(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 0.9)
        m.encoreRing = ring
    end
end

-- The "moved back" box uses the game's dialog art (a backdrop): replaced by the kit panel.
local function box(f)
    if f.SetBackdrop then f:SetBackdrop(nil) end
    UI.Panel(f, 0.96)
    if f.title then UI.TitleFont(f.title, 14) end
    R.Walk(f)
end

R.Register("layerswap", {
    name = "Layer-Swap",
    addons = { "LayerSwap" },
    about = "Redesigns Layer-Swap's panel in the Encore look (title bar with its logo, the layer in large type, Swap layer as the main button) plus its mini bar, menus and pop-up box. Keeps the background see-through amount you set in Layer-Swap.",
    apply = function()
        R.WhenGlobal("LayerSwapPanel", panel)
        R.WhenGlobal("LayerSwapMini", miniBar)
        for _, name in ipairs({ "LayerSwapMenu", "LayerSwapSettingsMenu" }) do R.WhenGlobal(name, plate) end
        R.WhenGlobal("LayerSwapBackBox", box)
        R.WhenGlobal("LayerSwapOptions", function(f)
            R.Walk(f)
            f:HookScript("OnShow", function(self) R.Walk(self) end)
        end)
    end,
})
