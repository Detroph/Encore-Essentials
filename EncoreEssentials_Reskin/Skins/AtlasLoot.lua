-- Encore-Reskin: AtlasLoot Continued.
-- AtlasLoot's Atlas Nav window has its own theme system: a theme is a table of colours and a few switches handed to
-- AtlasLoot.GUI.NavTheme.Register(key, definition), and the player picks one in AtlasLoot's settings, its theme
-- choice window (/al themes) or with /al theme <key>. This skin adds one more theme there, "Encore Soft", built from
-- the Soft look's colours in the Encore UI kit (UI.SoftPalette). It never changes AtlasLoot's files or which theme
-- the player has picked; AtlasLoot's own themes stay as they are. AtlasLoot is GPL v2 only, so nothing of its code
-- is copied: only its public register call and the field names its theme file documents are used.
--
-- Load order: AtlasLoot builds its window, and fixes the theme of the session, inside its own ADDON_LOADED. Folder
-- names load in order, so AtlasLoot (A) would load before Encore-Reskin (E) and the theme would come too late. The
-- small !EncoreEssentials_Early addon ("!" sorts first, and it depends on Encore-Reskin) makes the game load
-- Encore-Reskin before AtlasLoot. The skin then waits for AtlasLoot's ADDON_LOADED and registers the theme in its
-- own handler, which runs first because it was registered first.
local _, ns = ...
local R, UI = ns.R, ns.UI

local ATLASLOOT = "AtlasLootContinued"
local KEY = "encoresoft"
-- the picture on the theme choice card (AtlasLoot looks for its own file of that name, which it does not have)
local PREVIEW = "Interface\\AddOns\\EncoreEssentials_Reskin\\Media\\atlasloot-preview-soft"

local function mix(a, b, t, alpha)
    return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, alpha or 1 }
end
local function rgb(c, alpha) return { c[1], c[2], c[3], alpha or 1 } end
local BLACK = { 0, 0, 0 }

local function definition()
    local P = UI.SoftPalette()
    local pane, sand = P.PANE, P.EDGE
    local edge = rgb(P.WIDGET_EDGE)
    return {
        name = "Encore Soft",
        description = "Encore's Soft look: warm dark panels, sand edges, gold titles and muted red for what is picked. From Encore-Reskin.",
        layout = "nav",
        chrome = "custom",
        font = "inter",
        accentLocked = true,
        accent = { r = P.COPPER[1], g = P.COPPER[2], b = P.COPPER[3] },
        maxRadius = 8,
        frame = { { 1, { 0, 0, 0, 0.5 } } },
        expander = "chevron",
        stripes = true,
        closeButton = "plain",
        selBar = true,
        pressedSelect = true,
        colors = {
            bg = rgb(pane),
            rail = mix(pane, BLACK, 0.25),
            panel = rgb(P.BG),
            line = mix(pane, sand, 0.10),
            field = mix(pane, BLACK, 0.30),
            guide = mix(pane, sand, 0.10),
            edge = edge,
            text = rgb(P.INK),
            muted = rgb(P.DIM),
            dim = mix(P.DIM, BLACK, 0.28),
            ink = { 0.12, 0.09, 0.07, 1 },
            title = rgb(P.GOLD),
            inst = rgb(P.DIM),
            instOpen = rgb(P.INK),
            plate = mix(pane, sand, 0.06),
            plateEdge = edge,
            slot = mix(pane, BLACK, 0.30),
            slotEdge = edge,
            stripe = rgb(sand, 0.03),
            hover = { 1, 0.95, 0.85, 0.06 },
            fieldHover = mix(pane, sand, 0.09),
            tip = mix(P.BG, BLACK, 0.10),
            closeFill = rgb(P.PICKED),
            closeEdge = rgb(P.RED),
            closeText = rgb(P.DIM),
            titlebar = mix(pane, sand, P.BAR[4]),
            btnDown = rgb(P.PICKED),
            selTop = mix(pane, sand, 0.12),
            selBottom = mix(pane, sand, 0.06),
        },
    }
end

local function theme()
    local al = _G.AtlasLoot
    return al and al.GUI and al.GUI.NavTheme
end

-- AtlasLoot's theme choice window draws each card's picture from its own folder; give ours Encore's picture.
local function hookChoice()
    local nav = _G.AtlasLoot.GUI.Nav
    local choice = nav and nav.ThemeChoice
    if not (choice and choice.Show) then return end
    hooksecurefunc(choice, "Show", function(self)
        for _, card in ipairs(self.cards or {}) do
            local pic = card.preview and card.preview.picture
            if card.key == KEY and pic then pic:SetTexture(PREVIEW) end
        end
    end)
end

local registered
local function register()
    if registered then return end
    local Theme = theme()
    if not (Theme and Theme.Register) then return end
    registered = true
    Theme.Register(KEY, definition())
    hookChoice()
    if R.AtlasLootJournal then R.AtlasLootJournal.Hook() end
    -- AtlasLoot drew its window before the theme existed (Encore-Reskin loaded after it): say why the pick shows
    -- AtlasLoot's default look this session
    local db = _G.AtlasLoot.db and _G.AtlasLoot.db.GUI
    local picked = db and db.nav and db.nav.theme
    if Theme.active and Theme.active.key ~= KEY and picked == KEY then
        print("|cffeb9339Encore-Reskin|r: AtlasLoot loaded before Encore-Reskin, so it shows its default look. Turn on the addon \"Encore-Reskin (early load)\" (folder !EncoreEssentials_Early) and reload.")
    end
end

R.Register("atlasloot", {
    name = "AtlasLoot",
    addons = { ATLASLOOT },
    lookNote = "It is always the Soft look, whichever look Encore uses",
    about = "Adds an Encore Soft theme to AtlasLoot's own theme list. Pick it in AtlasLoot's settings or with /al themes.",
    early = function()
        if C_AddOns.IsAddOnLoaded(ATLASLOOT) then register() return end
        local f = CreateFrame("Frame")
        f:RegisterEvent("ADDON_LOADED")
        f:SetScript("OnEvent", function(self, _, name)
            if name ~= ATLASLOOT then return end
            self:UnregisterAllEvents()
            register()
        end)
    end,
})
