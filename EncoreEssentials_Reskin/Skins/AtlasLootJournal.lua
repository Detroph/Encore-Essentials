-- Encore-Reskin: AtlasLoot, the Journal strip (Det's picks, 2026-12-12: the "Journal strip" look for dungeons and the
-- "Profession strip" for crafting). Only while AtlasLoot draws the Encore Soft theme (Skins/AtlasLoot.lua).
--
-- A strip above AtlasLoot's loot list:
--   Dungeons and Raids  a round portrait for every boss of the open dungeon (the game draws it from the creature's
--                       display ID); the open boss is ringed in Encore red and gold, rare bosses in silver. A click
--                       opens that boss.
--   Crafting            the player's professions as large round icons with name and skill, the others as small
--                       dimmed icons; a click opens that profession. Each recipe row then shows its name and a bar
--                       in the colour the recipe has for the player's skill (orange, yellow, green, grey; red =
--                       skill too low), the crafted item's kind under the name, and at the right the four
--                       skill-up points with where it is learned (from Encore-Professions, when that is on).
-- Everything goes through what AtlasLoot's window offers: its selection widgets (GUI.frame.boss, .subCatSelect),
-- its loot data (AtlasLoot.ItemDB), its recipe data (AtlasLoot.Data.Profession) and its window's own refresh
-- (GUI.Nav.Refresh / LayoutItems, hooked after they run). AtlasLoot is GPL v2 only: none of its code is copied.
local _, ns = ...
local R, UI = ns.R, ns.UI

local format = string.format

local J = {}
R.AtlasLootJournal = J

local KEY = "encoresoft"
local STRIP_H = 92
local MEDIA = "Interface\\AddOns\\EncoreEssentials\\Media\\"
local RING = MEDIA .. "soft-ring"
local DISC = MEDIA .. "soft-corner"
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local UNKNOWN = "Interface\\Icons\\INV_Misc_QuestionMark"
local NO_PORTRAIT = "Interface\\Icons\\INV_Box_01" -- a strip entry that is no single creature (trash, a chest)

-- recipe colours for the player's skill: can't learn yet, orange, yellow, green, grey
local SKILL_COLOURS = {
    low = { 0.80, 0.25, 0.25 }, orange = { 1.0, 0.50, 0.25 }, yellow = { 1.0, 1.0, 0.0 },
    green = { 0.25, 0.75, 0.25 }, grey = { 0.50, 0.50, 0.50 },
}

local function AL() return _G.AtlasLoot end
local function nav() return AL().GUI.Nav end
local function frame() return AL().GUI.frame end

-- Only in the Encore Soft theme, and only while AtlasLoot's Atlas Nav window is the one in use.
local function active()
    local theme = AL().GUI.NavTheme
    local n = nav()
    return theme and theme.active and theme.active.key == KEY and n and n.active and n.list ~= nil
end

local function selectedId(widget)
    local s = widget and widget.selected
    if type(s) == "table" then return s[2] end
    return s
end

local function moduleKind()
    local f = frame()
    local module = f and f.moduleSelect and f.moduleSelect.selectedId
    if type(module) ~= "string" then return nil end
    if module:find("DungeonsAndRaids", 1, true) then return "dungeons", module end
    if module:find("Crafting", 1, true) then return "crafting", module end
    return nil, module
end

-- the data AtlasLoot holds for the open instance (a dungeon, or a profession)
local function instanceData(module)
    local db = AL().ItemDB
    local data = db and db.Get and db:Get(module)
    local id = frame().subCatSelect.selectedId
    return data and id and data[id], id
end

---------------------------------------------------------------------------
-- The player's profession skills, by the (localised) profession name the game gives
---------------------------------------------------------------------------
local function playerSkills()
    local skills = {}
    if GetProfessions and GetProfessionInfo then
        for _, index in pairs({ GetProfessions() }) do
            local name, _, rank, max = GetProfessionInfo(index)
            if name then skills[name] = { rank = rank, max = max } end
        end
    end
    if GetNumSkillLines and GetSkillLineInfo then
        for i = 1, GetNumSkillLines() do
            local name, header, _, rank, _, _, max = GetSkillLineInfo(i)
            if name and not header and not skills[name] then skills[name] = { rank = rank, max = max } end
        end
    end
    return skills
end

local function plain(text)
    if type(text) ~= "string" then return "" end
    return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

---------------------------------------------------------------------------
-- The strip and its round buttons
---------------------------------------------------------------------------
local strip

local function ring(b, size, layer, sub)
    local t = b:CreateTexture(nil, layer, nil, sub)
    t:SetTexture(RING)
    t:SetSize(size, size)
    t:SetPoint("TOP", b, "TOP", 0, -(b.ringTop - (size - b.size) / 2))
    return t
end

local function newButton(parent)
    local P = R.SoftPalette()
    local b = CreateFrame("Button", nil, parent)
    b.size = 44
    b.ringTop = 6
    b:SetSize(70, STRIP_H)
    b.shadow = b:CreateTexture(nil, "BACKGROUND")
    b.shadow:SetTexture(DISC)
    b.shadow:SetVertexColor(0, 0, 0, 0.45)
    b.pic = b:CreateTexture(nil, "ARTWORK")
    b.pic:SetSize(b.size, b.size)
    b.pic:SetPoint("TOP", b, "TOP", 0, -b.ringTop)
    b.shadow:SetSize(b.size + 6, b.size + 6)
    b.shadow:SetPoint("CENTER", b.pic, "CENTER", 0, -2)
    b.mask = b:CreateMaskTexture()
    b.mask:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    b.mask:SetAllPoints(b.pic)
    b.outer = ring(b, b.size + 8, "OVERLAY", 1) -- gold, only on the open one
    b.inner = ring(b, b.size + 4, "OVERLAY", 2)
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.label:SetPoint("TOP", b.pic, "BOTTOM", 0, -6)
    b.label:SetWidth(68)
    b.label:SetMaxLines(2)
    b.label:SetJustifyV("TOP")
    b.sub = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    b.sub:SetPoint("TOP", b.label, "BOTTOM", 0, -1)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetTexture(DISC)
    b.hl:SetAllPoints(b.pic)
    b.hl:SetVertexColor(1, 0.95, 0.85, 0.12)
    b.palette = P
    b:SetScript("OnEnter", function(self)
        if not self.tip then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(self.tip, P.GOLD[1], P.GOLD[2], P.GOLD[3])
        if self.tip2 then GameTooltip:AddLine(self.tip2, P.INK[1], P.INK[2], P.INK[3], true) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self) if self.onClick then self.onClick() end end)
    return b
end

-- look: "open" (red and gold), "rare" (silver), "have" (sand), "off" (dim)
local function paint(b, look)
    local P = b.palette
    b.pic:SetDesaturated(look == "off")
    b.pic:SetAlpha(look == "off" and 0.45 or 1)
    if look == "open" then
        b.outer:SetVertexColor(P.GOLD[1], P.GOLD[2], P.GOLD[3], 1); b.outer:Show()
        b.inner:SetVertexColor(P.PICKED[1] * 1.3, P.PICKED[2] * 1.3, P.PICKED[3] * 1.3, 1)
        b.label:SetTextColor(P.GOLD[1], P.GOLD[2], P.GOLD[3])
    else
        b.outer:Hide()
        local c = look == "rare" and { 0.79, 0.80, 0.82 } or P.COPPER
        b.inner:SetVertexColor(c[1], c[2], c[3], look == "off" and 0.3 or 0.9)
        local t = look == "rare" and c or (look == "off" and P.DIM or P.INK)
        b.label:SetTextColor(t[1], t[2], t[3])
    end
end

local function setPicture(b, displayId, icon)
    b.pic:RemoveMaskTexture(b.mask)
    if displayId and SetPortraitTextureFromCreatureDisplayID then
        SetPortraitTextureFromCreatureDisplayID(b.pic, displayId)
        b.pic:SetTexCoord(0, 1, 0, 1)
    else
        b.pic:SetTexture(icon or UNKNOWN)
        b.pic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.pic:AddMaskTexture(b.mask)
    end
end

local function buildStrip(list)
    local P = R.SoftPalette()
    strip = CreateFrame("Frame", nil, list.parent)
    strip:SetSize(list.scroll:GetWidth(), STRIP_H)
    local band = strip:CreateTexture(nil, "BACKGROUND")
    band:SetAllPoints()
    band:SetColorTexture(0, 0, 0, 0.18)
    local line = strip:CreateTexture(nil, "BORDER")
    line:SetPoint("BOTTOMLEFT"); line:SetPoint("BOTTOMRIGHT")
    line:SetHeight(1)
    line:SetColorTexture(P.EDGE[1], P.EDGE[2], P.EDGE[3], 0.10)
    strip.buttons = {}
    strip:Hide()

    -- the list moves down under the strip while it shows: AtlasLoot lays its list out in Fit, so the skin adjusts
    -- the list after each Fit (the list's own height and scroll range follow viewH)
    local fit = list.Fit
    list.Fit = function(self, ...)
        fit(self, ...)
        if strip:IsShown() then
            self.viewH = self.viewH - STRIP_H
            local w, x = self.scroll:GetWidth(), 0
            self.scroll:ClearAllPoints()
            self.scroll:SetPoint("TOPLEFT", self.parent, "TOPLEFT", x, self.lift - STRIP_H)
            self.scroll:SetSize(w, self.viewH)
        end
        strip:ClearAllPoints()
        strip:SetPoint("TOPLEFT", self.parent, "TOPLEFT", 0, self.lift)
    end
end

local function showStrip(list, entries)
    local wasShown = strip:IsShown()
    if #entries == 0 then
        strip:Hide()
        if wasShown then list:Fit(); nav():LayoutItems() end
        return
    end
    strip:Show()
    if not wasShown then
        list:Fit()
        nav():LayoutItems() -- its scroll range was worked out for the taller list
    end
    local width = list.scroll:GetWidth()
    strip:SetWidth(width)
    -- every entry gets the same slot (boss strips); profession strips give the player's own professions a wide
    -- slot with name and skill under the icon, and the rest a narrow icon-only slot (e.small)
    local wide
    local narrow, nWide, nNarrow = 76, 0, 0
    for _, e in ipairs(entries) do if e.small then nNarrow = nNarrow + 1 else nWide = nWide + 1 end end
    if nNarrow > 0 then
        -- the named ones come first: the small icons shrink (down to 30) before the named slots do
        narrow = math.max(30, math.min(46, (width - 8 - nWide * 90) / nNarrow))
        wide = nWide > 0 and math.min(96, (width - 8 - narrow * nNarrow) / nWide) or 0
    else
        wide = math.min(76, width / #entries)
    end
    local used = wide * nWide + narrow * nNarrow
    local gap = nNarrow > 0 and nWide > 0 and math.max(0, math.min(18, width - used - 8)) or 0
    local x = (width - used - gap) / 2
    for i, e in ipairs(entries) do
        local b = strip.buttons[i]
        if not b then
            b = newButton(strip)
            strip.buttons[i] = b
        end
        local slot = e.small and narrow or wide
        local size = e.small and math.min(32, slot - 6) or 44
        b.size = size
        b.pic:SetSize(size, size)
        b.shadow:SetSize(size + 6, size + 6)
        b.outer:SetSize(size + 8, size + 8)
        b.inner:SetSize(size + 4, size + 4)
        local top = b.ringTop + (e.small and (44 - size) / 2 or 0)
        b.pic:ClearAllPoints(); b.pic:SetPoint("TOP", b, "TOP", 0, -top)
        b.outer:ClearAllPoints(); b.outer:SetPoint("CENTER", b.pic, "CENTER")
        b.inner:ClearAllPoints(); b.inner:SetPoint("CENTER", b.pic, "CENTER")
        b:SetWidth(math.max(slot, size + 8))
        b:ClearAllPoints()
        b:SetPoint("TOP", strip, "TOPLEFT", x + slot / 2, 0)
        x = x + slot
        if e.small == false and entries[i + 1] and entries[i + 1].small then x = x + gap end
        setPicture(b, e.displayId, e.icon)
        b.label:SetWidth(math.max(slot - 4, 40))
        b.label:SetText(e.name or "")
        -- crowded strips keep only the open one's name; the rest show it on hover
        local showName = e.showName ~= false and not e.small and (wide >= 56 or e.look == "open")
        b.label:SetShown(showName)
        b.sub:SetText(e.sub or "")
        b.sub:SetShown(showName)
        b.tip, b.tip2, b.onClick = e.name, e.tip2, e.onClick
        paint(b, e.look)
        b:Show()
    end
    for i = #entries + 1, #strip.buttons do strip.buttons[i]:Hide() end
end

---------------------------------------------------------------------------
-- What the strip shows
---------------------------------------------------------------------------
local function bossEntries(module)
    local f = frame()
    local inst = instanceData(module)
    local widget = f.boss
    local open = selectedId(widget)
    local out = {}
    for _, e in ipairs(widget.data or {}) do
        local item = inst and inst.items and inst.items[e.id]
        local display = item and type(item.DisplayIDs) == "table" and type(item.DisplayIDs[1]) == "table" and item.DisplayIDs[1][1]
        local rare = item and item.specialType == "rare"
        local level = item and R.LevelText(item.Level)
        local id = e.id
        out[#out + 1] = {
            name = plain(e.name_org or e.name),
            displayId = display,
            icon = NO_PORTRAIT,
            look = id == open and "open" or (rare and "rare" or "have"),
            tip2 = (level and ("Level " .. level) or nil),
            onClick = function() if selectedId(widget) ~= id then widget:SetSelected(id) end end,
        }
    end
    return out
end

-- A profession's icon: the game's own icon for the profession spell (by AtlasLoot's instance key, so it works in
-- every language); else the icon AtlasLoot gives the profession's first recipe.
local PROFESSION_SPELLS = {
    Alchemy = 2259, Blacksmithing = 2018, Enchanting = 7411, Engineering = 4036, Tailoring = 3908,
    Leatherworking = 2108, Mining = 2575, Herbalism = 2366, Skinning = 8613, Cooking = 2550, FirstAid = 3273,
    Fishing = 7620, RoguePoisons = 2842,
}
-- class professions show only for that class
local CLASS_ONLY = { RoguePoisons = "ROGUE", MageScrolls = "MAGE" }

local function spellIcon(spell)
    if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(spell) end
    return _G.GetSpellTexture and _G.GetSpellTexture(spell)
end

local iconCache = {}
local function professionIcon(module, id)
    if iconCache[id] then return iconCache[id] end
    local key = type(id) == "string" and id:gsub("Forever$", "") or ""
    local icon = PROFESSION_SPELLS[key] and spellIcon(PROFESSION_SPELLS[key])
    local db = AL().ItemDB
    local data = db and db.Get and db:Get(module)
    local inst = data and data[id]
    local Prof = AL().Data and AL().Data.Profession
    if not icon and inst and inst.items and Prof and Prof.GetIcon then
        for _, group in ipairs(inst.items) do
            for _, rows in pairs(group) do
                if type(rows) == "table" and type(rows[1]) == "table" and type(rows[1][2]) == "number" then
                    if Prof.IsProfessionSpell(rows[1][2]) then icon = Prof.GetIcon(rows[1][2]) end
                    break
                end
            end
            if icon then break end
        end
    end
    iconCache[id] = icon or UNKNOWN
    return iconCache[id]
end

local function professionEntries(module)
    local f = frame()
    local widget = f.subCatSelect
    local open = widget.selectedId
    local skills = playerSkills()
    local _, class = UnitClass("player")
    local out, have, other = {}, {}, {}
    for _, cat in ipairs(widget.data or {}) do
        for _, e in ipairs(cat) do
            local id = e.id
            local key = type(id) == "string" and id:gsub("Forever$", "") or ""
            if not CLASS_ONLY[key] or CLASS_ONLY[key] == class then
                local name = plain(e.name_org or e.name)
                local skill = skills[name]
                local entry = {
                    name = name,
                    icon = professionIcon(module, id),
                    small = skill == nil,
                    sub = skill and (skill.rank .. " / " .. skill.max) or nil,
                    look = id == open and "open" or (skill and "have" or "off"),
                    tip2 = skill and ("Your skill: " .. skill.rank .. " / " .. skill.max) or "Not learned",
                    onClick = function() if widget.selectedId ~= id then widget:SetSelected(id, true) end end,
                }
                local list = skill and have or other
                list[#list + 1] = entry
            end
        end
    end
    -- the player's professions first (wide, named), then the rest as small dimmed icons, in AtlasLoot's order
    for _, e in ipairs(have) do out[#out + 1] = e end
    for _, e in ipairs(other) do out[#out + 1] = e end
    return out
end

---------------------------------------------------------------------------
-- Recipe rows: a bar in the recipe's colour for the player's skill
---------------------------------------------------------------------------
local function skillColour(spell, rank)
    local Prof = AL().Data and AL().Data.Profession
    local d = Prof and Prof.GetProfessionData and Prof.GetProfessionData(spell)
    if not d or not rank then return nil end
    local learn, yellow, grey = d[3] or 0, d[4] or 0, d[5] or 0
    if yellow <= 0 and grey <= 0 then return nil end
    local green = yellow + (grey - yellow) / 2
    if rank < learn then return SKILL_COLOURS.low end
    if rank < yellow then return SKILL_COLOURS.orange end
    if rank < green then return SKILL_COLOURS.yellow end
    if rank < grey then return SKILL_COLOURS.green end
    return SKILL_COLOURS.grey
end

local function hex(c) return format("|cff%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255) end

-- the four skill-up points, in their colours: orange from, yellow from, green from, grey from
local function pips(spell)
    local Prof = AL().Data and AL().Data.Profession
    local d = Prof and Prof.GetProfessionData and Prof.GetProfessionData(spell)
    if not d then return nil end
    local learn, yellow, grey = d[3] or 0, d[4] or 0, d[5] or 0
    if yellow <= 0 and grey <= 0 then return learn > 0 and (hex(SKILL_COLOURS.orange) .. learn .. "|r") or nil end
    local green = math.floor(yellow + (grey - yellow) / 2)
    return format("%s%d|r  %s%d|r  %s%d|r  %s%d|r", hex(SKILL_COLOURS.orange), learn, hex(SKILL_COLOURS.yellow), yellow,
        hex(SKILL_COLOURS.green), green, hex(SKILL_COLOURS.grey), grey)
end

-- where a recipe is learned, from Encore-Professions' trainer and vendor list when that module is on
local function learnFrom(profName, spell)
    local P = _G.EncoreProfessions
    if not (P and P.RecipeSource) then return nil end
    local how, cost = P.RecipeSource(profName, spell)
    if how == nil then return "Drop, quest or reputation" end
    if how == "a" then return "Known from the start" end
    local money = cost and cost > 0 and UI.Coins and ("  " .. UI.Coins(cost, true)) or ""
    if how == "t" then return "Trainer" .. money end
    return "Vendor pattern" .. money
end

-- the crafted item's kind, as the game names it (Flask, Chest, Two-Hand ...)
local function itemKind(itemID)
    if not (itemID and C_Item.GetItemInfoInstant) then return nil end
    local _, _, subType, equipLoc = C_Item.GetItemInfoInstant(itemID)
    local slot = equipLoc and equipLoc ~= "" and _G[equipLoc]
    if slot and subType and subType ~= "" and subType ~= slot then return subType .. ", " .. slot end
    return slot or subType
end

-- A recipe row as in the picked draft: the name in the recipe's colour for the player's skill, the item's kind under
-- it, and at the right the four skill-up points with where to learn it below. AtlasLoot sets the row's texts again
-- on every refresh, so the original look comes back by itself when the theme is changed.
local function decorate(b, rank, profName)
    local on = b:IsShown() and b.SpellID and b.type ~= "secButton"
    local c = on and rank and skillColour(b.SpellID, rank)
    if c then
        if not b.encoreSkill then
            b.encoreSkill = b:CreateTexture(nil, "OVERLAY")
            b.encoreSkill:SetWidth(3)
            b.encoreSkill:SetPoint("TOPLEFT", 0, -3)
            b.encoreSkill:SetPoint("BOTTOMLEFT", 0, 3)
        end
        b.encoreSkill:SetColorTexture(c[1], c[2], c[3], 1)
        b.encoreSkill:Show()
        local name = plain(b.name:GetText())
        if name ~= "" then b.name:SetText(hex(c) .. name) end
    elseif b.encoreSkill then
        b.encoreSkill:Hide()
    end
    local points = on and pips(b.SpellID)
    if not points then
        if b.encorePips then b.encorePips:Hide(); b.encoreFrom:Hide() end
        return
    end
    if not b.encorePips then
        b.encorePips = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.encorePips:SetPoint("TOPRIGHT", b, "TOPRIGHT", -10, -6)
        b.encorePips:SetJustifyH("RIGHT")
        b.encoreFrom = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        b.encoreFrom:SetPoint("TOPRIGHT", b.encorePips, "BOTTOMRIGHT", 0, -3)
        b.encoreFrom:SetJustifyH("RIGHT")
        local P = R.SoftPalette()
        b.encoreFrom:SetTextColor(P.DIM[1], P.DIM[2], P.DIM[3])
    end
    b.encorePips:SetText(points)
    b.encoreFrom:SetText(learnFrom(profName, b.SpellID) or "")
    b.encorePips:Show(); b.encoreFrom:Show()
    b.extra:SetText(itemKind(b.ItemID) or "")
end

local function undecorate(b)
    if b.encoreSkill then b.encoreSkill:Hide() end
    if b.encorePips then b.encorePips:Hide(); b.encoreFrom:Hide() end
end

local function craftingInfo(module)
    local inst = instanceData(module)
    local profName = inst and plain(inst.name)
    local skill = profName and playerSkills()[profName]
    return skill and skill.rank, profName
end

local function colourRows(kind, module)
    local itemFrame = AL().GUI.ItemFrame and AL().GUI.ItemFrame.frame
    local buttons = itemFrame and itemFrame.ItemButtons
    if not buttons then return end
    if kind ~= "crafting" then
        for _, b in ipairs(buttons) do undecorate(b) end
        return
    end
    local rank, profName = craftingInfo(module)
    for _, b in ipairs(buttons) do decorate(b, rank, profName) end
end

---------------------------------------------------------------------------
-- After AtlasLoot refreshes its window
---------------------------------------------------------------------------
local function update()
    if not active() then
        if strip and strip:IsShown() then strip:Hide(); nav().list:Fit(); nav():LayoutItems() end
        return
    end
    local list = nav().list
    if not strip then buildStrip(list) end
    local kind, module = moduleKind()
    local entries = {}
    if kind == "dungeons" then
        entries = bossEntries(module)
    elseif kind == "crafting" then
        entries = professionEntries(module)
    end
    showStrip(list, entries)
end

local function safe(fn)
    return function()
        local ok, err = pcall(fn)
        if not ok then geterrorhandler()("Encore-Reskin (AtlasLoot strip): " .. tostring(err)) end
    end
end

---------------------------------------------------------------------------
-- Recipe rows (Det, 2026-12-12): hovering shows the item the recipe makes, as the game's item tooltip, with the
-- recipe's skill ranks under it; Shift-click searches the auction house for that item when it is open, and links the
-- item in chat otherwise. Other clicks keep AtlasLoot's own actions. Wraps AtlasLoot's "Profession" button type
-- (AtlasLoot.Button:GetType), only for the main row, not the small second button.
---------------------------------------------------------------------------
local CALLER = "Encore-Reskin"

local function itemLink(id)
    local _, link = C_Item.GetItemInfo(id)
    return link, C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
end

local function searchAuctionHouse(name)
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if api and api.MultiSearchExact and pcall(api.MultiSearchExact, CALLER, { name }) then return end
    local bar = AuctionHouseFrame and AuctionHouseFrame.SearchBar
    if not bar then return end
    if bar.SetSearchText then bar:SetSearchText(name) elseif bar.SearchBox then bar.SearchBox:SetText(name) end
    if bar.StartSearch then bar:StartSearch() end
end

local function linkOrSearch(id)
    local link, name = itemLink(id)
    if AuctionHouseFrame and AuctionHouseFrame:IsShown() then
        if name or link then searchAuctionHouse(name or link:match("%[(.-)%]")) end
        return
    end
    if not link then return end
    local insert = (ChatFrameUtil and ChatFrameUtil.InsertLink) or ChatEdit_InsertLink
    if not (insert and insert(link)) and ChatFrame_OpenChat then ChatFrame_OpenChat(link) end
end

local function hookRecipes()
    local Button = AL().Button
    local prof = Button and Button.GetType and Button:GetType("Profession")
    if not prof or not prof.OnEnter or not prof.OnMouseAction then return end
    local onEnter, onAction, refresh = prof.OnEnter, prof.OnMouseAction, prof.Refresh
    if refresh then
        -- a row whose item was still loading is refreshed again later: dress it again then
        prof.Refresh = function(button, ...)
            local r = refresh(button, ...)
            if active() and button.type ~= "secButton" then
                local kind, module = moduleKind()
                if kind == "crafting" then
                    local rank, profName = craftingInfo(module)
                    decorate(button, rank, profName)
                end
            end
            return r
        end
    end
    prof.OnEnter = function(button, ...)
        if button.type == "secButton" or not button.ItemID then return onEnter(button, ...) end
        local tip = AL().Tooltip.GetTooltip()
        tip:ClearLines()
        tip:SetOwner(button, "ANCHOR_RIGHT", -(button:GetWidth() * 0.5), 5)
        tip:SetHyperlink("item:" .. button.ItemID)
        local P = AL().Data and AL().Data.Profession
        local ranks = P and P.GetColorSkillRank and P.GetColorSkillRank(button.SpellID)
        if ranks then tip:AddLine(" "); tip:AddLine(ranks) end
        tip:AddLine("Shift-click: link in chat, or search the auction house", 0.62, 0.58, 0.56)
        tip:Show()
    end
    prof.OnMouseAction = function(button, mouseButton, ...)
        if mouseButton == "LeftButton" and IsShiftKeyDown() and button.type ~= "secButton" and button.ItemID then
            linkOrSearch(button.ItemID)
            return
        end
        return onAction(button, mouseButton, ...)
    end
end

-- Called once the Encore Soft theme is registered (Skins/AtlasLoot.lua).
function J.Hook()
    local n = nav()
    if not n or J.hooked then return end
    J.hooked = true
    local ok, err = pcall(hookRecipes)
    if not ok then geterrorhandler()("Encore-Reskin (AtlasLoot recipes): " .. tostring(err)) end
    hooksecurefunc(n, "Refresh", safe(update))
    hooksecurefunc(n, "LayoutItems", safe(function()
        if not active() then return end
        local kind, module = moduleKind()
        colourRows(kind, module)
    end))
end
