-- Encore-Professions: its page in Options > AddOns > Encore Essentials. The guide's own switches, then one-button
-- fishing and Train all, whose settings stay in the feature window (Professions tab).
local _, ns = ...
local Encore = _G.EncoreEssentials
local P = ns.P
if not (Encore and Encore.AddOptionsPage and P) then return end

local list = {
    { kind = "header", text = "Levelling guide" },
    { kind = "checkbox", key = "ProfGuide", name = "Guide beside the profession window", default = true,
        tooltip = "Levelling routes, shopping list, where to farm and the selling guide, beside the profession window (/eprof).",
        get = function() return P:IsOn() == true end,
        set = function(v) P:SetOn(v) end },
    { kind = "checkbox", key = "ProfRows", name = "Chance and profit beside each recipe", default = true,
        tooltip = "In the profession window's own recipe list: the chance of a skill-up and the profit at the auction house.",
        get = function() return P:RowTextOn() end,
        set = function(v)
            P:DB().rowText = v
            if P.RefreshRecipeRows then P.RefreshRecipeRows() end
        end },
}
for _, row in ipairs(Encore.FeatureRows("professions")) do list[#list + 1] = row end
list[#list + 1] = { kind = "button", text = "Fishing and Train all settings", tooltip = "Fishing key, lures, fishing bar, catch log and Train all (/eprof fishing).",
    onClick = function() HideUIPanel(SettingsPanel); _G.EncoreQoL:ShowPage("professions") end }
P.optionsCategory = Encore:AddOptionsPage("Encore-Professions", list)
