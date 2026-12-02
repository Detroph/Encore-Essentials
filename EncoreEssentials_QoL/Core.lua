-- Encore-QoL: the module itself. The feature engine, the window and the conflict checks live in the core
-- (EncoreEssentials/Features) and are shared with Encore-PvP; this file adds /eqol, the hub entry and the
-- options page. The features are in Features/ and Professions/.
local _, ns = ...
local Q = _G.EncoreQoL
ns.QoL = Q

Q:On("PLAYER_LOGIN", function()
    local Encore = _G.EncoreEssentials
    if Encore and Encore.RegisterModule then Encore:RegisterModule("QoL", Q) end
end)

-- Options > AddOns > Encore Essentials > Encore-QoL: a short page that opens the window.
local Encore = _G.EncoreEssentials
if Encore and Encore.AddOptionsPage then
    Q.optionsCategory = Encore:AddOptionsPage("Encore-QoL", {
        { kind = "header", text = "Encore-QoL" },
        { kind = "button", text = "Open Encore-QoL", tooltip = "All Encore-QoL features are in their own window. /eqol opens it too.",
            onClick = function()
                HideUIPanel(SettingsPanel)
                Q:ToggleWindow()
            end },
    })
end

SLASH_ENCOREQOL1 = "/eqol"
SLASH_ENCOREQOL2 = "/encoreqol"
SlashCmdList.ENCOREQOL = function(input)
    local cmd = strtrim(input or ""):lower()
    if cmd == "check" then
        Q:Recheck()
        Q:Print("Checked all features against your other addons again.")
    elseif cmd == "rolls" and Q.RollDebug then
        Q:RollDebug()
    elseif cmd == "preview" and Q.TogglePreview then
        Q:TogglePreview()
    elseif cmd == "selftest" and Q.SelfTest then
        Q.SelfTest.Show(Q.SelfTest.Run())
    elseif cmd == "bgpoi" and Q.BG and Q.BG.DumpPOIs then
        Q.BG:DumpPOIs()
    else
        Q:Toggle()
    end
end
