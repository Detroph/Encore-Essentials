-- Encore Essentials: the Encore look for AtlasLoot (AtlasLoot Continued's Atlas Nav window).
--
-- AtlasLoot Continued has a public theme list (AtlasLoot.GUI.NavTheme.Register): a theme is a table of colours and
-- switches that its own window code reads. This file adds an "Encore" theme built from the Encore UI kit's colours,
-- and dresses the parts AtlasLoot makes from the game's frame templates (AtlasLoot.GUI.NavChrome: the window, the inner
-- panels, the side tabs) with the kit, the way every Encore window is drawn: UI.Skin for the window (portrait frame or
-- Soft medallion), UI.PaintWell for the panels, UI.DressSideTab for the module tabs, UI.StyleTooltip for tooltips.
-- Nothing of AtlasLoot's code is copied; only its theme API and the names of its frame builders are used.
--
-- Load order: AtlasLoot builds its window while it loads, so this has to be in place first. The tiny addon
-- !EncoreEssentials_Early ("!" sorts first, depends on EncoreEssentials) makes the game load Encore before AtlasLoot.
--
-- Optional: Options > Encore Essentials > "Encore look for AtlasLoot" (settings.skinAtlasLoot, on unless false).
-- While it is on, AtlasLoot shows the Encore theme whatever theme is picked in AtlasLoot's own settings; turned off,
-- AtlasLoot's own choice is back after a reload. AtlasLoot themes apply when its window is first built, so changes
-- take a reload. Without AtlasLoot Continued (or with a version without these parts) nothing happens. Every step is
-- guarded: a part that is missing or fails keeps AtlasLoot's own look.
local _, ns = ...
local Encore = ns.Encore
local UI = Encore.UI

local Skin = {}
Encore.AtlasLootSkin = Skin

local KEY = "encore"
local ICON = UI.MEDIA .. "encore-db-icon" -- the loot database's icon, as in the Encore hub

-- Is the skin wanted? On unless the player turned it off.
function Skin.Enabled()
    local s = Encore.db and Encore.db.settings
    return not (s and s.skinAtlasLoot == false)
end

-- AtlasLoot's AddOn folders (Continued for WoW Forever; Classic has no theme list and is left alone)
Skin.ADDONS = { "AtlasLootContinued", "AtlasLoot" }
function Skin.Present()
    for _, name in ipairs(Skin.ADDONS) do
        if C_AddOns and C_AddOns.DoesAddOnExist and C_AddOns.DoesAddOnExist(name) then return true end
    end
    return false
end

local function rgba(c, a) return { c[1], c[2], c[3], a or c[4] or 1 } end

-- The theme's colours, from the kit's look (UI.SetLook has run by the time this is called)
local function colours()
    local soft = UI.IsSoft()
    local ink, dim, gold, copper, red = UI.INK, UI.DIM, UI.GOLD, UI.COPPER, UI.RED
    if soft then
        local sand = { 0.88, 0.79, 0.66 }
        return {
            bg = { 0.125, 0.10, 0.084, 1 }, rail = { 0.10, 0.085, 0.075, 1 }, panel = { 0.105, 0.09, 0.08, 1 },
            line = rgba(sand, 0.12), field = { 0.075, 0.062, 0.058, 1 }, guide = rgba(sand, 0.14), edge = rgba(sand, 0.18),
            text = rgba(ink), muted = rgba(dim), dim = { 0.47, 0.44, 0.42, 1 }, ink = { 0.10, 0.08, 0.07, 1 },
            title = rgba(gold), inst = rgba(copper), instOpen = rgba(gold),
            plate = rgba(sand, 0.05), plateEdge = rgba(sand, 0.14), slot = { 0.13, 0.12, 0.125, 1 }, slotEdge = rgba(sand, 0.20),
            stripe = rgba(sand, 0.03), titlebar = { 0.14, 0.115, 0.098, 1 }, hover = { 1, 0.95, 0.85, 0.06 },
            fieldHover = { 0.16, 0.13, 0.11, 1 }, tip = { 0.125, 0.10, 0.082, 0.97 },
            closeFill = { 0.52, 0.19, 0.26, 1 }, closeEdge = rgba(sand, 0.3), closeText = rgba(ink),
            btnDown = { 0.52, 0.19, 0.26, 1 }, selTop = { 0.52, 0.19, 0.26, 1 }, selBottom = { 0.36, 0.13, 0.18, 1 },
        }
    end
    return {
        bg = rgba(UI.BG), rail = { 0.055, 0.045, 0.05, 1 }, panel = { 0.045, 0.038, 0.04, 1 },
        line = { 0.29, 0.22, 0.16, 1 }, field = { 0.03, 0.025, 0.028, 1 }, guide = { 0.29, 0.22, 0.16, 1 },
        edge = { 0.43, 0.35, 0.25, 1 },
        text = rgba(ink), muted = rgba(dim), dim = { 0.45, 0.42, 0.40, 1 }, ink = { 0.07, 0.05, 0.06, 1 },
        title = rgba(gold), inst = rgba(copper), instOpen = rgba(gold),
        plate = { 0.10, 0.08, 0.08, 1 }, plateEdge = { 0.43, 0.35, 0.25, 1 }, slot = { 0.055, 0.045, 0.05, 1 }, slotEdge = rgba(copper),
        stripe = { 1, 0.9, 0.6, 0.03 }, titlebar = { 0.05, 0.04, 0.045, 1 }, hover = { 1, 0.9, 0.6, 0.10 },
        fieldHover = { 0.15, 0.12, 0.13, 1 }, tip = rgba(UI.BG),
        closeFill = rgba(red), closeEdge = rgba(copper), closeText = rgba(ink),
        -- picked = Encore's red "on" button fade
        btnDown = { 0.38, 0.08, 0.14, 1 }, selTop = { 0.56, 0.13, 0.21, 1 }, selBottom = { 0.20, 0.03, 0.07, 1 },
    }
end

local function theme()
    local accent = UI.IsSoft() and UI.COPPER or UI.GOLD
    return {
        name = "Encore",
        description = "The Encore Essentials look (Encore or Soft, as picked in Encore's options).",
        layout = "foreverbronze", -- title bar with a portrait, tabs on the right edge, two panels: the Encore window's shape
        chrome = "blizzard",      -- the game's window template, which UI.Skin dresses like every Encore window
        font = "game",
        accent = { r = accent[1], g = accent[2], b = accent[3] }, accentLocked = true,
        maxRadius = UI.IsSoft() and 6 or 0,
        frame = UI.IsSoft() and { { 1, { 0, 0, 0, 0.5 } } } or { { 1, { 0, 0, 0, 1 } }, { 2, rgba(UI.COPPER, 0.8) }, { 1, { 0, 0, 0, 1 } } },
        rail = "slot",
        -- the game's own icons for AtlasLoot's modules
        railIcons = {
            DungeonsAndRaids = "Interface\\Icons\\INV_Misc_Bone_ElfSkull_01",
            Collections = "Interface\\Icons\\INV_Box_01",
            Crafting = "Interface\\Icons\\Trade_Engineering",
            Factions = "Interface\\Icons\\INV_Misc_Tournaments_banner_Orc",
            PvP = "Interface\\Icons\\Ability_Warrior_BattleShout",
            BiS = "Interface\\Icons\\INV_Chest_Plate16",
            Upgrades = "Interface\\Icons\\Spell_Holy_SealOfMight",
            favourites = "Interface\\Icons\\INV_Misc_Note_01",
            settings = "Interface\\Icons\\INV_Misc_Gear_01",
        },
        expander = "plusminus", -- Encore-DB's +/- boxes
        plates = true,
        stripes = true,
        itemIcons = "slot",
        closeButton = "game",
        selScale = 1.6,
        selOutline = false,
        selBar = true,          -- the gold bar on the left of a picked row, as in Encore's side lists
        pressedSelect = true,
        colors = colours(),
    }
end

---------------------------------------------------------------------------
-- Dressing the parts AtlasLoot makes from the game's templates
---------------------------------------------------------------------------
local function hideArt(frame, keep)
    for _, region in ipairs({ frame:GetRegions() }) do
        if region ~= keep and region.SetAlpha then region:SetAlpha(0) end
    end
end

-- The window: a PortraitFrameTemplate frame behind AtlasLoot's window, so UI.Skin works on it as on every Encore window
local function dressWindow(window)
    local f = window and window.frame
    if not f then return end
    -- UI.Skin restyles f.CloseButton in Soft; AtlasLoot's close button is window.close
    if window.close and not f.CloseButton then f.CloseButton = window.close end
    UI.Skin(f, ICON)
    -- AtlasLoot puts the open module's icon in the portrait; the Encore window keeps its own icon there
    local function keepIcon()
        local portrait = f.GetPortrait and f:GetPortrait() or f.portrait
        if portrait and portrait.SetTexture then
            portrait:SetTexture(ICON)
            portrait:SetTexCoord(0, 1, 0, 1)
        end
    end
    if type(window.SetPortrait) == "function" then hooksecurefunc(window, "SetPortrait", keepIcon) end
    keepIcon()
    -- the page title in the Encore title font
    local host = f:GetParent()
    local title = host and host.contentFrame and host.contentFrame.title
    if title then UI.TitleFont(title, 18) end
end

-- An inner panel (the tree and the loot list): the Encore well
local function dressInset(inset)
    if not inset or inset.encoreDressed then return end
    inset.encoreDressed = true
    if inset.NineSlice then inset.NineSlice:Hide() end
    if inset.Bg then inset.Bg:Hide() end
    hideArt(inset)
    UI.PaintWell(inset)
end

-- A module tab on the right edge: the Encore side tab
local function dressTab(tab)
    if not tab or tab.encoreDressed or not tab.Icon then return end
    tab.encoreDressed = true
    hideArt(tab, tab.Icon)
    UI.DressSideTab(tab, tab.Icon, "RIGHT")
    if type(tab.SetChecked) == "function" then
        hooksecurefunc(tab, "SetChecked", function(self, checked) self:SetOn(checked) end)
    end
    if tab.GetChecked then tab:SetOn(tab:GetChecked()) end
end

-- Wraps one of AtlasLoot's builders so what it returns is dressed; a dressing that fails leaves AtlasLoot's part as is.
local function wrap(chrome, name, dress)
    local original = chrome[name]
    if type(original) ~= "function" then return end
    chrome[name] = function(...)
        local a, b = original(...)
        if a and Skin.active then
            local ok, err = pcall(dress, a)
            if not ok then Skin.lastError = err end
        end
        return a, b
    end
end

-- Tooltips over AtlasLoot's window get the Encore tooltip look (Soft only, as for Encore's own windows)
local function insideAtlasLoot(owner)
    local root = _G["AtlasLoot_GUI-Frame"]
    for _ = 1, 12 do
        if not owner then return false end
        if owner == root then return true end
        owner = owner.GetParent and owner:GetParent()
    end
    return false
end
local function hookTooltip()
    if not GameTooltip then return end
    hooksecurefunc(GameTooltip, "Show", function(tip)
        if not Skin.active then return end
        local ok, owner = pcall(tip.GetOwner, tip)
        if ok and insideAtlasLoot(owner) then UI.StyleTooltip(tip) end
    end)
end

---------------------------------------------------------------------------
-- Installing
---------------------------------------------------------------------------
function Skin.Install()
    if Skin.installed or not Encore.db then return Skin.installed end
    local AL = _G.AtlasLoot
    local gui = type(AL) == "table" and AL.GUI
    local Theme = gui and gui.NavTheme
    if not (Theme and type(Theme.Register) == "function" and type(Theme.GetKey) == "function") then return false end
    Skin.installed = true
    if not Skin.Enabled() then return true end
    -- AtlasLoot builds its window while it loads. Encore gets there first only with the "load early" addon
    -- (!EncoreEssentials_Early); without it the window is already drawn in AtlasLoot's own look.
    if gui.frame then
        Skin.late = true
        Encore:Print(ns.L.ATLASLOOT_SKIN_LATE)
        return true
    end
    local ok, err = pcall(function()
        Theme.Register(KEY, theme())
        -- while the skin is on, AtlasLoot's window uses the Encore theme (AtlasLoot's own saved choice is untouched)
        local getKey = Theme.GetKey
        Theme.GetKey = function(...)
            if Skin.Enabled() and Theme.themes and Theme.themes[KEY] then return KEY end
            return getKey(...)
        end
        -- The Encore look is drawn on AtlasLoot's Atlas Nav window. A player on AtlasLoot's Classic window gets Atlas
        -- Nav while the skin is on: the choice is set back right after the window is built, so it stays saved and
        -- returns when the skin is turned off.
        if type(gui.Create) == "function" then
            local create = gui.Create
            gui.Create = function(...)
                local db = AL.db and AL.db.GUI
                local saved = db and db.style
                if saved == "legacy" and Skin.Enabled() then db.style = "nav" end
                local results = { pcall(create, ...) }
                if saved == "legacy" and db then db.style = saved end
                if not results[1] then error(results[2], 0) end
                return unpack(results, 2)
            end
        end
        local chrome = gui.NavChrome
        if chrome then
            wrap(chrome, "Window", dressWindow)
            wrap(chrome, "Inset", dressInset)
            wrap(chrome, "SideTab", dressTab)
        end
        hookTooltip()
        Skin.active = true
    end)
    if not ok then Skin.lastError = err end
    return true
end

-- Turning the skin on or off: AtlasLoot draws its window once per session, so it changes after a reload.
function Skin.SetEnabled(on)
    if not Encore.db then return end
    local before = Skin.Enabled()
    Encore.db.settings.skinAtlasLoot = (not on) and false or nil
    if before ~= Skin.Enabled() and Skin.Present() then StaticPopup_Show("ENCORE_RELOAD_ATLASLOOT") end
end

StaticPopupDialogs["ENCORE_RELOAD_ATLASLOOT"] = {
    text = ns.L.ATLASLOOT_SKIN_RELOAD,
    button1 = RELOADUI or "Reload UI",
    button2 = LATER or CANCEL,
    OnAccept = function() ReloadUI() end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

-- AtlasLoot builds its window in its own ADDON_LOADED. With !EncoreEssentials_Early, Encore loads first, so this frame
-- is registered before AtlasLoot's and runs first on AtlasLoot's ADDON_LOADED: AtlasLoot's files are loaded by then
-- (the theme list exists), its window is not built yet.
local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self)
    if Skin.Install() then
        self:UnregisterAllEvents()
    end
end)
