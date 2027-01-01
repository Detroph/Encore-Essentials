-- Encore-Farm: its page in the game's Options > AddOns > Encore Essentials (built by EncoreEssentials Options.lua).
local _, ns = ...
local Encore = _G.EncoreEssentials
local G = ns.G
if not (Encore and Encore.AddOptionsPage) then return end

local function refresh() if G.Refresh then G.Refresh() end end
local function s() return G.Settings() end

G.optionsCategory = Encore:AddOptionsPage("Encore-Farm", {
    { kind = "header", text = "Gold per hour" },
    { kind = "button", text = "Open Gold per hour", tooltip = "The gold per hour tracker (/efarm). The cog in its title bar sets which items count at auction price.",
        onClick = function()
            HideUIPanel(SettingsPanel)
            G.Show()
        end },
    { kind = "checkbox", key = "FarmButton", name = "Own minimap button", default = false,
        tooltip = "A round Gold per hour button on the minimap's edge, besides the Encore button's fan: click to open the tracker, right-click for Start/Pause, Save and stop and Farm history, drag to move it around the minimap.",
        get = function() return G.MinimapButtonShown() end,
        set = function(v) G.SetMinimapButtonShown(v) end },
    { kind = "dropdown", key = "FarmSide", name = "Item list", default = "bottom", varType = "string", options = G.SIDES,
        tooltip = "Where the loot list sits: below the gold per hour numbers, or beside them.",
        get = function() return s().side end,
        set = function(v) G.SetSide(v) end },
    { kind = "dropdown", key = "FarmScale", name = "Window size", default = 0.8, options = G.SCALES,
        tooltip = "How big the Gold per hour window is drawn. Drag its corner to change its shape.",
        get = function() return s().scale end,
        set = function(v) G.SetScale(v) end },
    { kind = "dropdown", key = "FarmSource", name = "Auction price", default = "avg7", varType = "string", options = G.SOURCES,
        tooltip = "The price used for items auctioned in Potential profit. When it has no price, the other source fills in, then the vendor price. The averages need Encore-Stonks.",
        get = function() return s().source end,
        set = function(v) s().source = v; refresh() end },
    { kind = "checkbox", key = "FarmAfk", name = "Pause the clock while away (AFK)", default = true,
        get = function() return s().afkPause end,
        set = function(v) s().afkPause = v end },
    { kind = "checkbox", key = "FarmResume", name = "Keep the clock running after logout", default = false,
        tooltip = "A clock that runs when you log out or reload goes on by itself when you log back in. Time offline isn't counted. When off, it comes back paused.",
        get = function() return s().resume == true end,
        set = function(v) s().resume = v end },
    { kind = "checkbox", key = "FarmQuest", name = "Count quest money", default = true,
        tooltip = "Money from turning in quests counts towards gold per hour. Looted money always counts.",
        get = function() return s().quest end,
        set = function(v) s().quest = v; refresh() end },
    { kind = "checkbox", key = "FarmCut", name = "Take off the 5% auction house cut", default = true,
        get = function() return s().cut end,
        set = function(v) s().cut = v; refresh() end },
    { kind = "header", text = "Farm history" },
    { kind = "button", text = "Open Farm history", tooltip = "Every session you kept with Save and stop (/efarm history).",
        onClick = function()
            HideUIPanel(SettingsPanel)
            G.ShowHistory()
        end },
})
