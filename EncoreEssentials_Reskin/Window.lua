-- Encore-Reskin: its own window (Det, 2026-12-08: "make encore reskin its own module"), built from the shared
-- Encore UI kit. A card per skin: the addon's name, what the skin does, whether it is on, and a switch. Skins for
-- addons that aren't installed are listed last, greyed out. PallyPower's card also has its style picker.
-- Nothing changes until a reload (skins only dress frames as the UI loads); the Reload UI button lights up as soon
-- as a switch differs from what this session loaded.
-- /ereskin opens it, so do the Encore window's tile and the minimap menu; /ereskin options opens the options page.
local _, ns = ...
local R, Encore = ns.R, ns.Encore

local MEDIA = "Interface\\AddOns\\EncoreEssentials\\Media\\"
local WIDTH = 660
local PAD, GAP = 12, 6
local CARD_H, PALLY_H = 74, 104
local TOP, FOOT = 46, 40 -- room for the intro line above the cards, the reload bar under them

local win

-- installed skins first, in their registered order, then the ones whose addon is missing
local function sortedKeys()
    local have, missing = {}, {}
    for _, key in ipairs(R.order) do
        local list = R.Installed(R.skins[key]) and have or missing
        list[#list + 1] = key
    end
    for _, key in ipairs(missing) do have[#have + 1] = key end
    return have
end

local function cardHeight(key)
    return (key == "pallypower" and R.PALLY_STYLES and R.Installed(R.skins[key])) and PALLY_H or CARD_H
end

-- status line and tone of a skin: on / off now, or what it will be after the reload
local function status(key)
    local def = R.skins[key]
    if not R.Installed(def) then return "Not installed", nil end
    local on, active = R.IsOn(key), R.IsActive(key)
    if on and active then return "On", "good" end
    if on then return "On after a reload", "good" end
    if active then return "Off after a reload", "bad" end
    return "Off", nil
end

local function buildCard(parent, key, y)
    local UI = Encore.UI
    local def = R.skins[key]
    local installed = R.Installed(def)
    local h = cardHeight(key)
    local c = CreateFrame("Frame", nil, parent)
    c:SetPoint("TOPLEFT", 0, -y)
    c:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
    c:SetHeight(h)
    UI.Card(c)
    c.key = key

    c.name = UI.Text(c, "GameFontNormal", def.name, installed and UI.GOLD or UI.DIM)
    c.name:SetPoint("TOPLEFT", 12, -10)

    c.statusLine = CreateFrame("Frame", nil, c)
    c.statusLine:SetSize(160, 14)
    c.statusLine:SetPoint("LEFT", c.name, "RIGHT", 10, 0)
    c.dot = UI.Dot(c.statusLine)
    c.dot:SetPoint("LEFT", 0, 0)
    c.status = UI.Text(c.statusLine, "GameFontHighlightSmall", "")
    c.status:SetPoint("LEFT", c.dot, "RIGHT", 5, 0)

    c.about = UI.Text(c, "GameFontHighlightSmall", def.about or "", installed and UI.INK or UI.DIM)
    c.about:SetPoint("TOPLEFT", 12, -28)
    c.about:SetPoint("RIGHT", c, "RIGHT", -70, 0)
    c.about:SetJustifyV("TOP")
    c.about:SetHeight(40) -- three lines
    c.about:SetWordWrap(true)
    c:EnableMouse(true)
    UI.Tooltip(c, def.name, function()
        if not installed then return (def.about or "") .. "\n\n" .. ("Install %s to use this skin."):format(def.name) end
        return (def.about or "") .. "\n\n" .. (def.lookNote or "It follows the look picked for Encore (Encore or Soft)") .. " and takes effect after a reload."
    end)

    c.switch = UI.Switch(c, function(self)
        local on = not R.IsOn(key)
        R.SetOn(key, on, true)
        PlaySound(on and (SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856)
            or (SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF or 857))
    end)
    c.switch:SetPoint("TOPRIGHT", -14, -12)
    c.switch:SetLocked(not installed)

    if h == PALLY_H then
        c.style = UI.Choice(c, "Style", R.PALLY_STYLES, function(v) R.SetPallyStyle(v, true) end, 150)
        c.style:SetWidth(200)
        c.style:SetPoint("BOTTOMLEFT", 12, 8)
        UI.Tooltip(c.style.button, "PallyPower style",
            "Icon bar: one row of small class tiles. Status list: an Encore panel with a row per class. Compact grid: big class tiles three across. Takes effect after a reload.")
    end
    return c, h
end

local function refreshCard(c)
    local UI = Encore.UI
    local key = c.key
    local text, tone = status(key)
    c.status:SetText(text)
    c.dot:SetTone(tone)
    UI.Color(c.status, tone == "good" and UI.GREEN or tone == "bad" and UI.ToneColor("bad") or UI.DIM)
    c.switch:SetOn(R.IsOn(key))
    if c.style then
        c.style:SetValue(R.PallyStyle())
        c.style:SetLocked(not R.IsOn(key))
    end
end

local function create()
    local UI = Encore.UI
    local keys = sortedKeys()
    local cardsH = 0
    for i, key in ipairs(keys) do cardsH = cardsH + cardHeight(key) + (i > 1 and GAP or 0) end

    win = UI.Window({
        name = "EncoreReskinWindow",
        title = "|cffeb9339Encore|r-Reskin",
        width = WIDTH,
        height = 56 + 8 + TOP + cardsH + FOOT + 8,
        icon = MEDIA .. "encore-reskin-icon",
        y = 40,
        cog = { tip = "Encore-Reskin options", onClick = function()
            win:Hide()
            if R.optionsCategory then Encore:OpenOptions(R.optionsCategory) end
        end, texture = MEDIA .. "cogwheel" },
    })

    local content = win.content
    local intro = UI.Text(content, "GameFontHighlight",
        "Gives other addons Encore's look. Every skin starts off; a change takes effect after a reload.", UI.INK)
    intro:SetPoint("TOPLEFT", PAD - 4, -8)
    intro:SetPoint("RIGHT", content, "RIGHT", -PAD, 0)
    intro:SetWordWrap(true)

    local list = CreateFrame("Frame", nil, content)
    list:SetPoint("TOPLEFT", 0, -TOP + 8)
    list:SetPoint("RIGHT", content, "RIGHT", 0, 0)
    list:SetHeight(cardsH)
    win.cards = {}
    local y = 0
    for _, key in ipairs(keys) do
        local c, h = buildCard(list, key, y)
        win.cards[#win.cards + 1] = c
        y = y + h + GAP
    end
    if #keys == 0 then
        local none = UI.Text(list, "GameFontHighlight", "No skins are registered.", UI.DIM)
        none:SetPoint("TOPLEFT", 8, -8)
    end

    win.hint = UI.Text(content, "GameFontHighlightSmall", "")
    win.hint:SetPoint("BOTTOMLEFT", PAD - 4, 10)
    win.hint:SetPoint("RIGHT", content, "RIGHT", -150, 0)
    win.hint:SetWordWrap(false)
    win.reload = UI.Button(content, RELOADUI or "Reload UI", function() ReloadUI() end, 130)
    win.reload:SetHeight(26)
    win.reload:SetPoint("BOTTOMRIGHT", -2, 2)

    function win:Refresh()
        for _, c in ipairs(self.cards) do refreshCard(c) end
        local waiting = R.NeedsReload()
        local on, installed = R.Counts()
        if waiting then
            self.hint:SetText("Reload the interface to apply your changes.")
            UI.Color(self.hint, UI.GOLD)
        elseif installed == 0 then
            self.hint:SetText("None of the addons Encore-Reskin dresses is installed.")
            UI.Color(self.hint, UI.DIM)
        else
            self.hint:SetText(("%d of %d skins on."):format(on, installed))
            UI.Color(self.hint, UI.DIM)
        end
        self.reload:SetOn(waiting)
        self.reload:SetEnabled(waiting)
    end

    win:SetScript("OnShow", function(self)
        self:Refresh()
        PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_OPEN or 839)
    end)
    win:SetScript("OnHide", function()
        PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_CLOSE or 840)
    end)
end

-- any switch flipped (here or on the options page) refreshes the window and the Encore window's tile
function R.Changed()
    if win and win:IsShown() then win:Refresh() end
    if Encore and Encore.RefreshHub then Encore:RefreshHub() end
end

function R.Show()
    if not win then create() end
    win:Show()
end

function R.Toggle()
    if not win then create() end
    win:SetShown(not win:IsShown())
end
