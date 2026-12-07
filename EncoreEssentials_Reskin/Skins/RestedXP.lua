-- Encore-Reskin: RestedXP Guides.
-- RestedXP reads extra themes from the global table RXPGuides_Themes when it starts (its own theme system), so the
-- skin adds an "Encore" theme there before RestedXP loads (Encore-Reskin loads first: it does not list RXPGuides as
-- a dependency on purpose). The player then picks "Encore" in RestedXP's own theme list; Encore-Reskin never
-- changes RestedXP's saved settings. Colours, fonts and borders only: RestedXP's layout and logos stay its own.
local _, ns = ...
local R, UI = ns.R, ns.UI

local function rgb(c, a) return { c[1], c[2], c[3], a or 1 } end

local function theme()
    local soft = UI.IsSoft()
    local bg = UI.BG
    local textures = "Interface/AddOns/RXPGuides/Textures/"
    return {
        name = "Encore",
        displayName = soft and "Encore (Soft)" or "Encore",
        author = "Encore",
        applicable = true,
        background = rgb(bg, 0.95),
        bottomFrameBG = { bg[1] + 0.04, bg[2] + 0.035, bg[3] + 0.03, 1 },
        bottomFrameHighlight = rgb(UI.COPPER, soft and 0.55 or 1),
        borderColor = rgb(UI.COPPER, soft and 0.35 or 1),
        mapPins = rgb(UI.TEAL),
        tooltip = "|cffd9b078",
        texturePath = textures,
        headerTexture = "rxp-banner",
        font = soft and UI.FONT_MODERN or (GameFontNormal and GameFontNormal:GetFont()),
        textColor = rgb(UI.INK),
        bgTextures = { edge = "Interface/BUTTONS/WHITE8X8", bottom = "Interface/BUTTONS/WHITE8X8" },
    }
end

R.Register("restedxp", {
    name = "RestedXP Guides",
    addons = { "RXPGuides" },
    about = "Adds an \"Encore\" theme to RestedXP. After the reload, pick Encore in RestedXP's settings under Themes.",
    early = function()
        if type(_G.RXPGuides_Themes) ~= "table" then _G.RXPGuides_Themes = {} end
        table.insert(_G.RXPGuides_Themes, theme())
    end,
})
