-- Encore-Reskin: PallyPower (the paladin buff bar).
-- Look: after PallyPower draws its buttons (PallyPower:ApplySkin, which it runs at start and whenever its texture
-- or border option changes) the buttons get a flat fill with a soft shade and a thin kit edge. PallyPower keeps
-- colouring the fill by blessing state, as before.
-- Layouts: the Encore layouts (PallyPowerLayouts.lua) are added to the layout list in PallyPower's own options.
-- PallyPower saves the name of the layout it uses, so a picked Encore layout is saved by Encore-Reskin instead
-- (EncoreReskinDB.pallyLayout) and PallyPower's own choice stays one of its own: while an Encore layout is picked,
-- it is lent to PallyPower under the name of PallyPower's current layout. Turning the skin off, or removing
-- Encore-Reskin, leaves PallyPower exactly on its own layout.
local _, ns = ...
local R, UI = ns.R, ns.UI

local FLAT = "Interface\\Buttons\\WHITE8X8"
local BACKDROP = { bgFile = FLAT, edgeFile = FLAT, tile = false, tileSize = 8, edgeSize = 1,
    insets = { left = 1, right = 1, top = 1, bottom = 1 } }

local function buttons(pp)
    local list = { _G.PallyPowerAura, _G.PallyPowerRF, _G.PallyPowerAuto }
    for _, group in ipairs({ pp.classButtons or {}, pp.oathButtons or {} }) do
        for _, b in pairs(group) do list[#list + 1] = b end
    end
    for _, set in pairs(pp.playerButtons or {}) do
        for _, b in pairs(set) do list[#list + 1] = b end
    end
    return list
end

local function dress(b)
    if not (b and b.SetBackdrop) then return end
    -- keep the colour PallyPower gave the fill (it shows the blessing state)
    local r, g, bl, a
    if b.GetBackdropColor then r, g, bl, a = b:GetBackdropColor() end
    b:SetBackdrop(BACKDROP)
    if r then b:SetBackdropColor(r, g, bl, a) end
    if UI.IsSoft() then
        b:SetBackdropBorderColor(0.88, 0.79, 0.66, 0.30)
    else
        b:SetBackdropBorderColor(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 0.9)
    end
    if not b.encoreShade then
        local shade = b:CreateTexture(nil, "BACKGROUND", nil, 7)
        shade:SetPoint("TOPLEFT", 1, -1); shade:SetPoint("BOTTOMRIGHT", -1, 1)
        UI.Fade(shade, "VERTICAL", 0, 0, 0, 0.35, 1, 1, 1, 0.06)
        b.encoreShade = shade
    end
end

local function dressAll()
    local pp = _G.PallyPower
    if not pp then return end
    for _, b in ipairs(buttons(pp)) do pcall(dress, b) end
end

---------------------------------------------------------------------------
-- Layouts
---------------------------------------------------------------------------
local lent = {} -- PallyPower layout name -> its own table, while an Encore layout stands in for it
local built = {}

local function encoreLayout(key)
    if not key then return nil end
    if built[key] then return built[key] end
    for _, l in ipairs(R.PALLY_LAYOUTS) do
        if l.key == key then built[key] = l.build() return built[key] end
    end
end

local function relayout(pp)
    R.OutOfCombat(function()
        if pp.UpdateLayout then pp:UpdateLayout() end
        if pp.UpdateRoster then pp:UpdateRoster() end
    end)
end

-- Puts PallyPower's own layouts back, then lends the picked Encore layout under PallyPower's current layout name.
local function lend(pp)
    for name, own in pairs(lent) do pp.Layouts[name] = own end
    wipe(lent)
    local mine = encoreLayout(R.DB().pallyLayout)
    local current = pp.opt and pp.opt.layout
    if mine and current and pp.Layouts[current] then
        lent[current] = pp.Layouts[current]
        pp.Layouts[current] = mine
    end
end

-- The layout list in PallyPower's options (an AceConfig "select" whose values include "Layout 1").
local function findLayoutOption(node, depth)
    if type(node) ~= "table" or (depth or 0) > 8 then return nil end
    if node.type == "select" and type(node.values) == "table" and node.values["Layout 1"] then return node end
    if type(node.args) == "table" then
        for _, child in pairs(node.args) do
            local found = findLayoutOption(child, (depth or 0) + 1)
            if found then return found end
        end
    end
end

local function hookOptions(pp)
    local opt = findLayoutOption(pp.options)
    if not opt or opt.encoreAdded then return end
    opt.encoreAdded = true
    for _, l in ipairs(R.PALLY_LAYOUTS) do opt.values[l.key] = l.label end
    local ownGet, ownSet = opt.get, opt.set
    opt.get = function(info)
        local mine = R.DB().pallyLayout
        if encoreLayout(mine) then return mine end
        if type(ownGet) == "function" then return ownGet(info) end
        return pp.opt and pp.opt.layout
    end
    opt.set = function(info, val)
        if encoreLayout(val) then
            R.DB().pallyLayout = val
            lend(pp)
            relayout(pp)
        else
            R.DB().pallyLayout = nil
            lend(pp)
            if type(ownSet) == "function" then ownSet(info, val) else pp.opt.layout = val; relayout(pp) end
        end
    end
    local registry = LibStub and LibStub("AceConfigRegistry-3.0", true)
    if registry then registry:NotifyChange("PallyPower") end
end

R.Register("pallypower", {
    name = "PallyPower",
    addons = { "PallyPower" },
    about = "Encore buttons for PallyPower's buff bar, plus five Encore layouts in PallyPower's own layout list (PallyPower options > Settings > layout).",
    apply = function()
        local pp = _G.PallyPower
        if type(pp) ~= "table" then return end
        if pp.ApplySkin then hooksecurefunc(pp, "ApplySkin", dressAll) end
        if type(pp.Layouts) == "table" then
            -- PallyPower can switch layout from elsewhere too (a profile change): lend again and redo it once
            if pp.UpdateLayout then
                local busy = false
                hooksecurefunc(pp, "UpdateLayout", function(self)
                    if busy or not encoreLayout(R.DB().pallyLayout) then return end
                    local current = self.opt and self.opt.layout
                    if current and not lent[current] then
                        busy = true
                        lend(self)
                        if not InCombatLockdown() then self:UpdateLayout() end
                        busy = false
                    end
                end)
            end
            hookOptions(pp)
        end
        -- PallyPower builds its buttons and options as the player logs in; dress and lend once that is done
        local function settle()
            dressAll()
            if pp.opt and type(pp.Layouts) == "table" then
                hookOptions(pp)
                if encoreLayout(R.DB().pallyLayout) then lend(pp); relayout(pp) end
            end
        end
        if IsLoggedIn and IsLoggedIn() then C_Timer.After(0, settle) else
            local f = CreateFrame("Frame")
            f:RegisterEvent("PLAYER_ENTERING_WORLD")
            f:SetScript("OnEvent", function(self) self:UnregisterAllEvents(); C_Timer.After(0, settle) end)
        end
    end,
})
