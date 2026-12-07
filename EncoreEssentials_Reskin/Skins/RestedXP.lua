-- Encore-Reskin: RestedXP Guides.
-- RestedXP reads extra themes from the global table RXPGuides_Themes when it starts (its own theme system), so the
-- skin adds an "Encore" theme there before RestedXP loads (Encore-Reskin loads first: it does not list RXPGuides as
-- a dependency on purpose). The player then picks "Encore" in RestedXP's own theme list; Encore-Reskin never
-- changes RestedXP's saved settings.
-- RestedXP's newer guide window (its "v2" look) turns an old-style theme into its own format and keeps only a few of
-- its colours, the rest staying RestedXP blue. It uses a picked theme as it is when that theme already carries the
-- new format's fields (backgroundColors and the rest), so the Encore theme carries both: the old fields for the old
-- window and the conversion, and the full new set (every background, edge, title and tick colour, the window icons
-- and the header banner) for the new window. Art: Encore's own (the crest, an Encore cog and header banner in this
-- addon's Media folder); RestedXP's art is never copied.
local _, ns = ...
local R, UI = ns.R, ns.UI

local MEDIA = "Interface\\AddOns\\EncoreEssentials_Reskin\\Media\\"
local WHITE = "Interface/BUTTONS/WHITE8X8"

local function rgb(c, a) return { c[1], c[2], c[3], a or 1 } end
local function shade(c, k, a) return { c[1] * k, c[2] * k, c[3] * k, a or 1 } end

local function theme()
    local soft = UI.IsSoft()
    local bg, copper, ink = UI.BG, UI.COPPER, UI.INK
    local edge = soft and { 0.88, 0.79, 0.66, 0.45 } or rgb(copper)
    local red = { 0.66, 0.17, 0.26, 1 }
    local font = soft and UI.FONT_MODERN or (GameFontNormal and GameFontNormal:GetFont())
    -- the banner behind the guide name: a table for the new window ({path, texCoords}) that still joins onto a
    -- folder name the way the old format's file name does (RestedXP's conversion writes texturePath .. headerTexture)
    local banner = setmetatable({ path = MEDIA .. "rxp-header", texCoords = { 0, 1, 0, 1 } }, {
        __concat = function(a, b)
            if type(a) == "table" then return a.path .. tostring(b) end
            return "Interface\\AddOns\\EncoreEssentials_Reskin\\Media\\rxp-header"
        end,
        __tostring = function(t) return t.path end,
    })
    return {
        name = "Encore",
        displayName = soft and "Encore (Soft)" or "Encore",
        author = "Encore",
        applicable = true,
        version = 2,
        font = font,
        -- the old window's fields
        background = rgb(bg, 0.95),
        bottomFrameBG = { bg[1] + 0.04, bg[2] + 0.035, bg[3] + 0.03, 1 },
        bottomFrameHighlight = rgb(copper, soft and 0.55 or 1),
        borderColor = edge,
        mapPins = rgb(UI.TEAL),
        tooltip = "|cffd9b078",
        texturePath = "Interface/AddOns/RXPGuides/Textures/",
        headerTexture = banner,
        textColor = rgb(ink),
        bgTextures = { edge = WHITE, bottom = WHITE },
        -- the new window's fields
        guideWindow = {
            logo = UI.CREST,
            settingsIcon = MEDIA .. "rxp-cog",
            guideSelectIcon = UI.MEDIA .. "encore-icon",
        },
        navigationArrow = "Interface/AddOns/RXPGuides/Textures/rxp_navigation_arrow-1",
        backgroundColors = {
            common = rgb(bg, 0.95),
            guideName = { bg[1] + 0.05, bg[2] + 0.04, bg[3] + 0.03, 1 },
            guideWindow = rgb(bg, 0.92),
            scrollbar = shade(bg, 0.6, 1),
            guideSelector = { 0.20, 0.15, 0.11, 1 },
            inactivePartyTab = { bg[1] + 0.06, bg[2] + 0.05, bg[3] + 0.04, 1 },
            activeStepCheckbox = shade(bg, 0.7, 1),
            activeStepCheckboxChecked = red,
        },
        borderColors = {
            common = rgb(copper, soft and 0.30 or 0.55),
            commonEdge = edge,
            inactivePartyTab = rgb(copper, 0.35),
            activeStepCheckboxChecked = { 0.85, 0.30, 0.36, 1 },
        },
        edge = {
            edgeFile = WHITE,
            edgeSize = 1,
            texCoords = { top = { 0, 1, 0, 1 }, bottom = { 0, 1, 0, 1 }, left = { 0, 1, 0, 1 }, right = { 0, 1, 0, 1 } },
        },
    }
end

-- The two formats both use textColor: the old one as one colour, the new one as {common, title, inactivePartyTab}.
-- A colour table that also carries those three roles serves both.
local function withRoles(t)
    local ink, gold, dim = UI.INK, UI.GOLD, UI.DIM
    local c = t.textColor
    c.common = rgb(ink)
    c.title = rgb(gold)
    c.inactivePartyTab = rgb(dim)
    return t
end

R.Register("restedxp", {
    name = "RestedXP Guides",
    addons = { "RXPGuides" },
    about = "Adds an \"Encore\" theme to RestedXP for both its guide windows (backgrounds, edges, titles, tick boxes, icons and banner). After the reload, pick Encore in RestedXP's settings under Themes.",
    early = function()
        if type(_G.RXPGuides_Themes) ~= "table" then _G.RXPGuides_Themes = {} end
        table.insert(_G.RXPGuides_Themes, withRoles(theme()))
    end,
})
