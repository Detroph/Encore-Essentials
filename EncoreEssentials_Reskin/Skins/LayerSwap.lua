-- Encore-Reskin: Layer-Swap (its panel, the mini bar, its menus, the "moved back" box and its options page).
-- Layer-Swap draws its frames from flat colour; the skin recolours those backgrounds to Encore's and keeps the
-- see-through amount the player set in Layer-Swap, swaps its blue edges for the kit edge and dresses its buttons.
-- Its frames are built when first needed, so each one is dressed as soon as it exists.
local _, ns = ...
local R, UI = ns.R, ns.UI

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

-- The "moved back" box uses the game's dialog art (a backdrop): replaced by the kit panel.
local function box(f)
    if f.SetBackdrop then f:SetBackdrop(nil) end
    UI.Panel(f, 0.96)
    if f.title then UI.Color(f.title, UI.GOLD) end
    R.Walk(f)
end

R.Register("layerswap", {
    name = "Layer-Swap",
    addons = { "LayerSwap" },
    about = "Layer-Swap's panel, mini bar, menus and pop-up box. Keeps the background see-through amount you set in Layer-Swap.",
    apply = function()
        for _, name in ipairs({ "LayerSwapPanel", "LayerSwapMini", "LayerSwapMenu", "LayerSwapSettingsMenu" }) do
            R.WhenGlobal(name, plate)
        end
        R.WhenGlobal("LayerSwapBackBox", box)
        R.WhenGlobal("LayerSwapOptions", function(f)
            R.Walk(f)
            f:HookScript("OnShow", function(self) R.Walk(self) end)
        end)
    end,
})
