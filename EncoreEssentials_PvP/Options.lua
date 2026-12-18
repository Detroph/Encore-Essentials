-- Encore-PvP: its page in Options > AddOns > Encore Essentials. A switch per feature; their settings stay in the
-- feature window (PvP tab), opened by the button at the bottom.
local Encore = _G.EncoreEssentials
local Q = _G.EncoreQoL
local P = Encore and Encore.modules.PvP
if not (Encore and Encore.AddOptionsPage and Q and P) then return end

local list = Encore.FeatureRows("pvp")
list[#list + 1] = { kind = "header", text = "Windows" }
list[#list + 1] = { kind = "button", text = "PvP settings", tooltip = "Every feature's settings, with a preview (/epvp).",
    onClick = function() HideUIPanel(SettingsPanel); P:Toggle() end }
list[#list + 1] = { kind = "button", text = "Battleground history", tooltip = "Every battleground you finished (/epvp history).",
    onClick = function() HideUIPanel(SettingsPanel); P:ShowHistory() end }
P.optionsCategory = Encore:AddOptionsPage("Encore-PvP", list)
