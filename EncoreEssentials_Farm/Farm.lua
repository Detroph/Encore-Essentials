-- Encore-Farm: the module (Det, 2026-12-07: the gold per hour tracker became its own module, out of Encore-Stonks).
-- Holds the saved data (EncoreFarmDB), the shared colours, the hub tile's hooks and /efarm. Counting is in
-- Counter.lua, the tracker window in Tracker.lua, the Farm history window in History.lua, the minimap button in
-- Button.lua, the Options page in Options.lua. Auction prices come from Auctionator and, when it is on, Encore-Stonks.
local addonName, ns = ...
local Encore = _G.EncoreEssentials
local UI = Encore.UI

local G = Encore:RegisterModule("Farm", {})
ns.G = G
G.ICON = UI.MEDIA .. "encore-farm-icon"

local tocVersion = C_AddOns.GetAddOnMetadata(addonName, "Version")
G.version = (tocVersion and not tocVersion:find("@", 1, true)) and tocVersion or "dev"

-- Shared look for the module's files.
ns.UI = {
    TEAL_SOFT = { 0.48, 0.82, 0.80 },
    DIM = UI.DIM,
    setColor = UI.Color,
    well = UI.Well,
    TEX = { market = G.ICON, cog = "Interface\\AddOns\\EncoreEssentials\\Media\\cogwheel" },
}

-- EncoreFarmDB = { settings = {...}, sessions = { [GUID] = session }, history = { saved sessions, newest first } }
function G.DB()
    -- A new install starts without the Farm minimap button: the Encore button's fan already has Encore-Farm.
    if type(_G.EncoreFarmDB) ~= "table" then _G.EncoreFarmDB = { settings = { minimap = { hidden = true } } } end
    local d = _G.EncoreFarmDB
    if type(d.settings) ~= "table" then d.settings = {} end
    if type(d.sessions) ~= "table" then d.sessions = {} end
    if type(d.history) ~= "table" then d.history = {} end
    return d
end

function G:Print(text) print("|cffd9a066Encore-Farm|r: " .. text) end

SLASH_ENCOREFARM1 = "/efarm"
SLASH_ENCOREFARM2 = "/encorefarm"
SlashCmdList.ENCOREFARM = function(input)
    local cmd = strtrim((input or ""):lower())
    if cmd == "history" or cmd == "farm" then G.ToggleHistory()
    elseif cmd == "button" then G.SetMinimapButtonShown(not G.MinimapButtonShown())
    elseif cmd == "start" or cmd == "pause" then G.StartPause()
    elseif cmd == "save" then if not G.SaveAndStop() then G:Print("the session is empty, nothing to save.") end
    elseif cmd == "options" then Encore:OpenOptions(G.optionsCategory)
    elseif cmd == "help" then
        G:Print("/efarm opens the tracker; /efarm history, start, save (save and stop), button (minimap button), options.")
    else G.Toggle() end
end
