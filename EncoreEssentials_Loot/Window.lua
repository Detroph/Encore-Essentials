-- Encore-Loot window: the shared Encore window (1100 x 680, carries the mark), side tabs down the outside of the
-- left edge (Search all, Dungeons, Crafting, Factions, PvP, Collections), the tab's list on the left and its page
-- on the right, a status line and the version at the bottom. The cog holds the options.
local _, ns = ...
local Encore = _G.EncoreEssentials
local UI = Encore.UI
local Loot = ns.Loot

local DEFAULT_W, DEFAULT_H = 1100, 680
local MIN_W, MIN_H = 960, 560
Loot.LIST_W = 230
Loot.PANE_BOTTOM = 34

Loot.views = {}
Loot.tabs = {
    { key = "search", name = "Search all", icon = "Interface\\Icons\\INV_Misc_Spyglass_03", gap = true },
    { key = "dungeons", name = "Dungeons", icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01" },
    { key = "crafting", name = "Crafting", icon = "Interface\\Icons\\Trade_BlackSmithing" },
    { key = "factions", name = "Factions", icon = "Interface\\Icons\\INV_Misc_Note_02" },
    { key = "pvp", name = "PvP", icon = "Interface\\Icons\\INV_BannerPVP_02" },
    { key = "collections", name = "Collections", icon = "Interface\\Icons\\INV_Chest_Plate16" },
}

local frame, statusText, sideButtons = nil, nil, {}
local needs -- nil, "items" (new item info only) or "all"

local function current()
    local s = Loot:Settings()
    if not Loot.views[s.tab or ""] then s.tab = "dungeons" end
    return s.tab, Loot.views[s.tab]
end

function Loot:SetStatus(text) if statusText then statusText:SetText(text or "") end end

local function layoutSideTabs()
    local y, cur = 76, current()
    for _, b in ipairs(sideButtons) do
        b:ClearAllPoints()
        b:SetPoint("TOPRIGHT", frame, "TOPLEFT", 2, -y)
        b:SetOn(b.key == cur)
        y = y + 54 + (b.gap and 14 or 0)
    end
end

local function layoutAll()
    needs = nil
    if not frame then return end
    local key, view = current()
    for k, v in pairs(Loot.views) do
        if v.panel then v.panel:SetShown(k == key) end
    end
    if not view.panel then
        view.panel = CreateFrame("Frame", nil, frame)
        view.panel:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, Loot.PANE_TOP)
        view.panel:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, Loot.PANE_BOTTOM)
        view:Build(view.panel)
    end
    view.panel:Show()
    layoutSideTabs()
    frame.title:SetText("|cffeb9339Encore|r-Loot  ·  " .. view.name)
    view:Refresh()
end

function Loot:SelectTab(key)
    self:Settings().tab = key
    layoutAll()
end

-- Draw the page again: at once for "all", next frame for new item info (many arrive together).
function Loot:Redraw(itemsOnly)
    if not (frame and frame:IsShown()) then return end
    if itemsOnly then needs = needs or "items" else needs = "all" end
end

local function cogMenu(owner)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle("Encore-Loot")
        local function check(label, key)
            root:CreateCheckbox(label, function() return Loot:Opt(key) end, function()
                Loot:SetOpt(key, not Loot:Opt(key))
                layoutAll()
            end)
        end
        check("Open the dungeon I am in", "autoDungeon")
        check("Colour quests by my progress", "questColours")
        check("Hide quests I have done", "hideDone")
        check("Hide recipes I know", "hideKnown")
        check("Show auction prices (Encore-Stonks)", "prices")
        root:CreateDivider()
        root:CreateButton("Reset window size and place", function() if frame then frame:ResetSize(); layoutAll() end end)
    end)
end

local function create()
    local s = Loot:Settings()
    frame = UI.Window({
        name = "EncoreLootFrame", title = "|cffeb9339Encore|r-Loot", icon = Loot.ICON, strata = "HIGH", bare = true,
        width = DEFAULT_W, height = DEFAULT_H, minW = MIN_W, minH = MIN_H, saved = s,
        onResized = function() needs = "all" end,
        cog = { tip = "Encore-Loot options", onClick = cogMenu, texture = UI.MEDIA .. "cogwheel" },
    })
    Loot.frame = frame
    Loot.PANE_TOP = UI.PaneTop()
    for _, t in ipairs(Loot.tabs) do
        local b = UI.SideTab(frame, t.icon, t.name, function() Loot:SelectTab(t.key) end, "LEFT")
        b.key, b.gap = t.key, t.gap
        sideButtons[#sideButtons + 1] = b
    end
    statusText = UI.Text(frame, "GameFontHighlightSmall", "", UI.DIM)
    statusText:SetPoint("BOTTOMLEFT", 16, 12)
    statusText:SetPoint("RIGHT", frame, "BOTTOMRIGHT", -160, 0)
    statusText:SetWordWrap(false)
    local version = UI.Text(frame, "GameFontHighlightSmall",
        "v" .. tostring(Encore.version or ""):gsub("^[vV]", "") .. "  ·  " .. Loot.SLASH, UI.DIM)
    version:SetPoint("BOTTOMRIGHT", -26, 12)
    frame:HookScript("OnSizeChanged", function() needs = "all" end)
    frame:SetScript("OnUpdate", function()
        if needs then
            local key, view = current()
            if needs == "items" and view.RefreshItems then needs = nil; view:RefreshItems() else layoutAll() end
        end
    end)
    frame:HookScript("OnShow", function()
        local key, view = current()
        if view.OnShow then view:OnShow() end
        layoutAll()
    end)
end

function Loot:Toggle()
    if not frame then create() end
    frame:SetShown(not frame:IsShown())
end

function Loot:Show(tab)
    if not frame then create() end
    if tab then self:Settings().tab = tab end
    frame:Show()
    layoutAll()
end

-- Opens the window on an item's first source (search results, links from other modules).
function Loot:ShowItem(id)
    for _, s in ipairs(Loot.Sources(id)) do
        if s.kind == "boss" and s.dungeon and Loot.views.dungeons.ShowBoss then
            self:Show("dungeons")
            Loot.views.dungeons:ShowBoss(s.dungeon, s.boss, id)
            return
        end
    end
    self:Show("search")
end
