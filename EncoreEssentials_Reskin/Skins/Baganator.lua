-- Encore-Reskin: Baganator (bags, bank, guild bank) and Syndicator (the data and search terms behind it; it has no
-- window of its own, its search builder shows inside Baganator's windows).
-- Uses Baganator's public skin API: Baganator.API.Skins.RegisterListener hands over every frame Baganator builds
-- with its kind (ButtonFrame, Button, SearchBox, TabButton, InsetFrame, ...) and GetAllFrames lists the ones built
-- before the listener. The skin dresses them only while Baganator's own skin is its default one (Blizzard), so it
-- never fights Baganator's Dark, ElvUI or GW2 skins.
local _, ns = ...
local R = ns.R

local DRESS = {
    ButtonFrame = function(f) R.Window(f) end,
    Button = R.Button,
    SearchBox = R.EditBox,
    EditBox = R.EditBox,
    TabButton = R.Tab,
    TopTabButton = R.Tab,
    InsetFrame = R.Inset,
}

local function onFrame(details)
    if type(details) ~= "table" or not details.region then return end
    local api = Baganator and Baganator.API and Baganator.API.Skins
    if api and api.GetCurrentSkin and api.GetCurrentSkin() ~= "blizzard" then return end
    local dress = DRESS[details.regionType]
    if dress then dress(details.region) end
end

R.Register("baganator", {
    name = "Baganator and Syndicator",
    addons = { "Baganator", "Syndicator" },
    about = "Bags, bank and guild bank windows: frame, buttons, tabs and search box. Only while Baganator's own skin is its default (Blizzard).",
    apply = function()
        local api = Baganator and Baganator.API and Baganator.API.Skins
        if not (api and api.RegisterListener) then return end
        api.RegisterListener(onFrame)
        if api.GetAllFrames then
            for _, details in ipairs(api.GetAllFrames() or {}) do onFrame(details) end
        end
    end,
})
