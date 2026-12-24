-- Encore-AtlasLoot: AtlasLoot's loot tables in a window of our own (Det's pick, 2026-12-17: "Rail and detail pane").
--
-- Built with the Encore UI kit in the Soft colours. Everything it lists is read from the installed AtlasLoot
-- Continued while the game runs, through what AtlasLoot offers other code: its module loader (AtlasLoot.Loader),
-- its loot database (AtlasLoot.ItemDB: modules, content types, instances, bosses, difficulties, item tables), its
-- drop rates (AtlasLoot.Data.Droprate), recipe data (AtlasLoot.Data.Profession, .Recipe) and set data
-- (AtlasLoot.Data.ItemSet). So AtlasLoot's categories are the window's categories, and an AtlasLoot update shows
-- here with no Encore update. AtlasLoot is GPL v2 only: none of its code, data or art is copied.
--
--   left   round medallions, one per AtlasLoot module (Dungeons and Raids, Crafting, PvP, ...)
--   list   AtlasLoot's categories: content types as headings (Dungeons, Raids ...) with their instances; in
--          Crafting the open profession's recipe groups (Armor - Cloak, Bag, Sets ...)
--   strip  round boss portraits of the open dungeon (the game draws them from the creature's display ID); in
--          Crafting the professions, yours first and large with your skill, the rest small
--   rows   the loot, or the recipes coloured for your skill with the four skill-up points
--   pane   the picked row: the game's item tooltip, where it drops and how often, buttons to link it in chat,
--          search the auction house or try it on; for a recipe the skill points, reagents and where to learn it
--
-- AtlasLoot's minimap button, /al and its key binding open this window; the button at the top right opens
-- AtlasLoot's own window. /eal and the Encore window's tile open this one too.
local _, ns = ...
local Encore = _G.EncoreEssentials
local UI = Encore.UI

local W = {}
ns.W = W
Encore:RegisterModule("AtlasLoot", W)

local format = string.format
local WIDTH, HEIGHT = 1180, 680
local RAIL_W, LIST_W, PANE_W = 60, 210, 270
local STRIP_H, ROW_H, NAV_H = 104, 34, 20
local MEDIA = "Interface\\AddOns\\EncoreEssentials\\Media\\"
local RING, DISC = MEDIA .. "soft-ring", MEDIA .. "soft-corner"
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local UNKNOWN = "Interface\\Icons\\INV_Misc_QuestionMark"
local BOX = "Interface\\Icons\\INV_Box_01"

local MODULE_ICONS = {
    AtlasLootContinued_DungeonsAndRaids = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01",
    AtlasLootContinued_Crafting = "Interface\\Icons\\Trade_BlackSmithing",
    AtlasLootContinued_Factions = "Interface\\Icons\\INV_Shirt_GuildTabard_01",
    AtlasLootContinued_PvP = "Interface\\Icons\\Ability_DualWield",
    AtlasLootContinued_Collections = "Interface\\Icons\\INV_Chest_Plate16",
    AtlasLootContinued_BiS = "Interface\\Icons\\INV_Misc_Book_09",
    AtlasLootContinued_Upgrades = "Interface\\Icons\\Spell_ChargePositive",
}

-- the game's icon for each profession, by AtlasLoot's instance key without "Forever"
local PROFESSION_SPELLS = {
    Alchemy = 2259, Blacksmithing = 2018, Enchanting = 7411, Engineering = 4036, Tailoring = 3908,
    Leatherworking = 2108, Mining = 2575, Herbalism = 2366, Skinning = 8613, Cooking = 2550, FirstAid = 3273,
    Fishing = 7620, RoguePoisons = 2842,
}
local CLASS_ONLY = { RoguePoisons = "ROGUE", MageScrolls = "MAGE" }

local SKILL = {
    low = { 0.80, 0.25, 0.25 }, orange = { 1.0, 0.50, 0.25 }, yellow = { 1.0, 1.0, 0.0 },
    green = { 0.25, 0.75, 0.25 }, grey = { 0.50, 0.50, 0.50 },
}

local function AL() return _G.AtlasLoot end
local function hex(c) return format("|cff%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255) end
local function plain(text)
    if type(text) ~= "string" then return "" end
    return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", ""))
end
local function spellIcon(spell)
    if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(spell) end
    return _G.GetSpellTexture and _G.GetSpellTexture(spell)
end
local function spellName(spell)
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(spell) end
    return _G.GetSpellInfo and (_G.GetSpellInfo(spell))
end

-- saved: EncoreReskinDB.atlasWindow = { size, point, module, inst = { [module] = id }, boss = "module:inst:boss", diff }
-- AtlasLoot gives a boss level as a number, or as { low, ..., high } for fights with several mobs
local function levelText(level)
    if type(level) == "table" then
        local lo, hi = level[1], level[#level]
        if not lo then return nil end
        return lo == hi and tostring(lo) or (lo .. "-" .. hi)
    end
    return level and tostring(level) or nil
end

-- The Soft look's colours. Uses the kit's UI.SoftPalette when the installed core has it; v1.2.1 doesn't, so the
-- same values are kept here.
local function softPalette()
    if UI.SoftPalette then return UI.SoftPalette() end
    return {
        COPPER = { 0.82, 0.71, 0.56 }, GOLD = { 0.93, 0.83, 0.64 }, INK = { 0.93, 0.90, 0.87 }, DIM = { 0.61, 0.58, 0.56 },
        BG = { 0.105, 0.095, 0.10 }, RED = { 0.74, 0.34, 0.41 }, TEAL = { 0.47, 0.73, 0.73 },
        PANE = { 0.125, 0.10, 0.084 }, BAR = { 0.88, 0.79, 0.66, 0.05 }, EDGE = { 0.88, 0.79, 0.66, 0.14 },
        PICKED = { 0.52, 0.19, 0.26 }, WIDGET_EDGE = { 0.23, 0.19, 0.16 },
    }
end

-- saved: EncoreAtlasLootDB = { size, point, module, inst = { [module] = id }, boss = "module:inst:boss", diff }
local function saved()
    if type(_G.EncoreAtlasLootDB) ~= "table" then _G.EncoreAtlasLootDB = {} end
    local db = _G.EncoreAtlasLootDB
    if type(db.inst) ~= "table" then db.inst = {} end
    return db
end

---------------------------------------------------------------------------
-- Reading AtlasLoot
---------------------------------------------------------------------------
local D = {}
W.Data = D

function D.Modules()
    local loader = AL() and AL().Loader
    local ok, list = pcall(loader.GetLootModuleList, loader)
    local out = {}
    if ok and list and list.module then
        for _, m in ipairs(list.module) do
            out[#out + 1] = { id = m.addonName, name = plain(m.name), about = m.tt_text }
        end
    end
    return out
end

function D.IsCrafting(module) return type(module) == "string" and module:find("Crafting", 1, true) ~= nil end

function D.Module(module) return AL().ItemDB:Get(module) end

-- the instances of a module, grouped under AtlasLoot's content types, in AtlasLoot's order
function D.Instances(module)
    local data = D.Module(module)
    if not data then return {} end
    local okList, list = pcall(AL().ItemDB.GetModuleList, AL().ItemDB, module)
    if not okList then return {} end
    local version = data:GetAviableGameVersion(AL().db and AL().db.GUI and AL().db.GUI.selectedGameVersion)
    local types = data:GetContentTypes() or {}
    local byType = {}
    for _, id in ipairs(list) do
        local inst = data[id]
        if inst and (inst.gameVersion == version or inst.gameVersion == 0) then
            local _, index = inst:GetContentType()
            local group = byType[index]
            if not group then
                group = { name = plain(types[index] and types[index][1] or ""), entries = {} }
                byType[index] = group
            end
            local range = type(inst.LevelRange) == "table" and inst.LevelRange
            group.entries[#group.entries + 1] = {
                id = id,
                name = plain(inst:GetName(true)),
                level = range and range[2] and range[3] and (range[2] .. "-" .. range[3]) or nil,
            }
        end
    end
    local out = {}
    for i = 1, #types do if byType[i] then out[#out + 1] = byType[i] end end
    if byType[0] then out[#out + 1] = byType[0] end
    return out
end

-- the bosses (or recipe groups) of an instance
function D.Bosses(module, inst)
    local data = D.Module(module)
    local content = data and data[inst]
    local out = {}
    if not (content and content.items) then return out end
    for i, tab in ipairs(content.items) do
        if tab then
            local name = content:GetNameForItemTable(i, true)
            if name then
                local display = type(tab.DisplayIDs) == "table" and type(tab.DisplayIDs[1]) == "table" and tab.DisplayIDs[1][1]
                out[#out + 1] = {
                    id = i, name = plain(name), extra = tab.ExtraList and true or false, npcID = tab.npcID,
                    display = display or nil, rare = tab.specialType == "rare", level = levelText(tab.Level),
                }
            end
        end
    end
    return out
end

function D.Difficulties(module, inst, boss)
    local data = D.Module(module)
    local tab = data and data[inst] and data[inst].items[boss]
    local out = {}
    if not tab then return out end
    for i, d in ipairs(data:GetDifficultys() or {}) do
        if tab[i] then out[#out + 1] = { id = i, name = (type(tab[i]) == "table" and tab[i].diffName) or d.name } end
    end
    return out
end

-- The rows of a loot table, in AtlasLoot's order (its positions: 1-15 the left column, 16-30 the right one,
-- 101 on the next page and so on). Returns rows, or nil and the module AtlasLoot still has to load.
function D.Rows(module, inst, boss, diff)
    local data = D.Module(module)
    if not (data and data[inst] and data[inst].items[boss]) then return {} end
    pcall(data.CheckForLink, data, inst, boss, true)
    local ok, tab, typ = pcall(AL().ItemDB.GetItemTable, AL().ItemDB, module, inst, boss, diff)
    if not ok then return {} end
    if type(tab) == "string" then return nil, tab end
    if type(tab) ~= "table" then return {} end
    local mainType = type(typ) == "table" and typ[1] or "Item"
    local list = {}
    for _, e in ipairs(tab) do
        if type(e) == "table" and type(e[1]) == "number" then list[#list + 1] = e end
    end
    table.sort(list, function(a, b) return a[1] < b[1] end)
    local npc = data[inst].items[boss].npcID
    if type(npc) == "table" then npc = npc[1] end
    local out = {}
    for _, e in ipairs(list) do
        local v = e[2]
        local row
        if type(v) == "number" then
            if mainType == "Profession" then row = { kind = "recipe", spell = v }
            elseif mainType == "Set" then row = { kind = "set", set = v }
            else row = { kind = "item", item = v } end
        elseif type(v) == "string" then
            local prefix, id = v:match("^(%a+)(%d+)")
            if v:find("^INV_") or v:find("^ICON_") or v:find("^ABILITY_") then
                row = { kind = "head", icon = "Interface\\Icons\\" .. v, text = e[4] }
            elseif prefix == "i" then row = { kind = "item", item = tonumber(id) }
            elseif prefix == "prof" then row = { kind = "recipe", spell = tonumber(id) }
            elseif prefix == "set" then row = { kind = "set", set = tonumber(id) }
            elseif prefix == "f" then
                local rep = v:match("rep(%d+)")
                row = { kind = "faction", faction = tonumber(id), rep = tonumber(rep) }
            end
        end
        if row then
            if row.kind == "item" and npc then
                local rate = AL().Data.Droprate and AL().Data.Droprate:GetData(npc, row.item)
                row.chance = tonumber(rate)
            end
            if row.kind == "head" and (not row.text or row.text == "") then row = nil end
        end
        if row then out[#out + 1] = row end
    end
    return out
end

-- the player's profession skills, by the profession's name as the game gives it
function D.Skills()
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

-- learn, yellow, green, grey of a recipe, or nil
function D.Ranks(spell)
    local P = AL().Data.Profession
    local d = P and P.GetProfessionData(spell)
    if not d then return nil end
    local learn, yellow, grey = d[3] or 0, d[4] or 0, d[5] or 0
    if learn <= 0 and yellow <= 0 and grey <= 0 then return nil end
    if yellow <= 0 and grey <= 0 then return learn end
    return learn, yellow, math.floor(yellow + (grey - yellow) / 2), grey
end

function D.SkillColour(spell, rank)
    local learn, yellow, green, grey = D.Ranks(spell)
    if not (rank and yellow) then return nil end
    if rank < learn then return SKILL.low end
    if rank < yellow then return SKILL.orange end
    if rank < green then return SKILL.yellow end
    if rank < grey then return SKILL.green end
    return SKILL.grey
end

function D.Pips(spell)
    local learn, yellow, green, grey = D.Ranks(spell)
    if not learn then return nil end
    if not yellow then return hex(SKILL.orange) .. learn .. "|r" end
    return format("%s%d|r  %s%d|r  %s%d|r  %s%d|r", hex(SKILL.orange), learn, hex(SKILL.yellow), yellow,
        hex(SKILL.green), green, hex(SKILL.grey), grey)
end

-- where a recipe is learned, from Encore-Professions when it is on
function D.LearnFrom(profName, spell)
    local P = _G.EncoreProfessions
    if not (P and P.RecipeSource) then return nil end
    local how, cost = P.RecipeSource(profName, spell)
    if how == nil then return "Drop, quest or reputation" end
    if how == "a" then return "Known from the start" end
    local money = cost and cost > 0 and ("  " .. UI.Coins(cost, true)) or ""
    if how == "t" then return "Trainer" .. money end
    return "Vendor pattern" .. money
end

-- the item's kind as the game names it (Chest, Leather / One-Hand, Sword / Quest item ...)
function D.ItemKind(item)
    if not (item and C_Item.GetItemInfoInstant) then return "" end
    local _, itemType, subType, equipLoc = C_Item.GetItemInfoInstant(item)
    local slot = equipLoc and equipLoc ~= "" and _G[equipLoc]
    if slot and subType and subType ~= "" and subType ~= slot then return slot .. ", " .. subType end
    return slot or subType or itemType or ""
end

---------------------------------------------------------------------------
-- What a row shows: icon, name, colour, line under the name, text at the right
---------------------------------------------------------------------------
local pending = {}

local function itemLook(item)
    local name, _, quality, _, _, _, _, _, _, icon = C_Item.GetItemInfo(item)
    icon = icon or (C_Item.GetItemIconByID and C_Item.GetItemIconByID(item)) or UNKNOWN
    if not name then
        pending[item] = true
        if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(item) end
        return icon, (C_Item.GetItemNameByID and C_Item.GetItemNameByID(item)) or ("Item " .. item), { 0.6, 0.6, 0.6 }
    end
    local r, g, b = C_Item.GetItemQualityColor(quality or 1)
    return icon, name, { r, g, b }
end

function D.Describe(row, ctx)
    if row.kind == "item" then
        local icon, name, colour = itemLook(row.item)
        row.icon, row.name, row.colour = icon, name, colour
        row.sub = D.ItemKind(row.item)
        row.right = row.chance and format("%.1f%%", row.chance) or nil
        row.link = select(2, C_Item.GetItemInfo(row.item))
    elseif row.kind == "recipe" then
        local P = AL().Data.Profession
        local made = P.GetCreatedItemID(row.spell)
        row.made = made and made > 0 and made or nil
        if row.made then
            local icon, name = itemLook(row.made)
            row.icon, row.name = icon, name
            row.sub = D.ItemKind(row.made)
            row.link = select(2, C_Item.GetItemInfo(row.made))
        else
            row.icon = (P.GetIcon and P.GetIcon(row.spell)) or spellIcon(row.spell) or UNKNOWN
            row.name = spellName(row.spell) or ("Spell " .. row.spell)
            row.sub = "Enchant"
        end
        row.colour = D.SkillColour(row.spell, ctx.rank) or { 1, 0.82, 0 }
        row.right = D.Pips(row.spell)
        row.right2 = D.LearnFrom(ctx.profName, row.spell)
    elseif row.kind == "set" then
        local S = AL().Data.ItemSet
        row.name = plain(S.GetSetName(row.set) or ("Set " .. row.set))
        row.icon = S.GetSetIcon(row.set) or UNKNOWN
        local items = S.GetSetItems(row.set)
        row.sub = items and (#items .. " pieces") or "Set"
        row.colour = { 0.64, 0.21, 0.93 }
    elseif row.kind == "faction" then
        local name
        if C_Reputation and C_Reputation.GetFactionDataByID then
            local f = C_Reputation.GetFactionDataByID(row.faction)
            name = f and f.name
        end
        if not name and _G.GetFactionInfoByID then name = _G.GetFactionInfoByID(row.faction) end
        local standing = row.rep and _G["FACTION_STANDING_LABEL" .. row.rep]
        row.text = (name or "Faction") .. (standing and (": " .. standing) or "")
        row.icon = "Interface\\Icons\\INV_Misc_Note_02"
    end
end

---------------------------------------------------------------------------
-- Round buttons (module medallions and the strip)
---------------------------------------------------------------------------
local function ring(b, layer, sub)
    local t = b:CreateTexture(nil, layer, nil, sub)
    t:SetTexture(RING)
    return t
end

local function newRound(parent, labelled)
    local P = softPalette()
    local b = CreateFrame("Button", nil, parent)
    b.palette = P
    b.shadow = b:CreateTexture(nil, "BACKGROUND")
    b.shadow:SetTexture(DISC)
    b.shadow:SetVertexColor(0, 0, 0, 0.45)
    b.pic = b:CreateTexture(nil, "ARTWORK")
    b.mask = b:CreateMaskTexture()
    b.mask:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    b.mask:SetAllPoints(b.pic)
    b.outer = ring(b, "OVERLAY", 1)
    b.inner = ring(b, "OVERLAY", 2)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetTexture(DISC)
    b.hl:SetAllPoints(b.pic)
    b.hl:SetVertexColor(1, 0.95, 0.85, 0.12)
    if labelled then
        b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.label:SetPoint("TOP", b.pic, "BOTTOM", 0, -6)
        b.label:SetMaxLines(2)
        b.label:SetJustifyV("TOP")
        b.sub = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        b.sub:SetPoint("TOP", b.label, "BOTTOM", 0, -1)
    end
    b:SetScript("OnEnter", function(self)
        if not self.tip then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(self.tip, P.GOLD[1], P.GOLD[2], P.GOLD[3])
        if self.tip2 then GameTooltip:AddLine(self.tip2, P.INK[1], P.INK[2], P.INK[3], true) end
        UI.StyleTooltip()
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self) if self.onClick then self.onClick() end end)
    return b
end

-- size of the picture; top = its distance from the button's top
local function sizeRound(b, size, top)
    b.size = size
    b.pic:SetSize(size, size)
    b.pic:ClearAllPoints()
    b.pic:SetPoint("TOP", b, "TOP", 0, -(top or 4))
    b.shadow:SetSize(size + 6, size + 6)
    b.shadow:SetPoint("CENTER", b.pic, "CENTER", 0, -2)
    b.outer:SetSize(size + 8, size + 8)
    b.outer:SetPoint("CENTER", b.pic, "CENTER")
    b.inner:SetSize(size + 4, size + 4)
    b.inner:SetPoint("CENTER", b.pic, "CENTER")
end

local function picture(b, display, icon)
    b.pic:RemoveMaskTexture(b.mask)
    if display and SetPortraitTextureFromCreatureDisplayID then
        SetPortraitTextureFromCreatureDisplayID(b.pic, display)
        b.pic:SetTexCoord(0, 1, 0, 1)
    else
        b.pic:SetTexture(icon or UNKNOWN)
        b.pic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.pic:AddMaskTexture(b.mask)
    end
end

-- look: "open" (red and gold), "rare" (silver), "have" (copper), "off" (dimmed)
local function paint(b, look)
    local P = b.palette
    b.pic:SetDesaturated(look == "off")
    b.pic:SetAlpha(look == "off" and 0.5 or 1)
    if look == "open" then
        b.outer:SetVertexColor(P.GOLD[1], P.GOLD[2], P.GOLD[3], 1); b.outer:Show()
        b.inner:SetVertexColor(P.PICKED[1] * 1.3, P.PICKED[2] * 1.3, P.PICKED[3] * 1.3, 1)
    else
        b.outer:Hide()
        local c = look == "rare" and { 0.79, 0.80, 0.82 } or P.COPPER
        b.inner:SetVertexColor(c[1], c[2], c[3], look == "off" and 0.35 or 0.9)
    end
    if b.label then
        local t = look == "open" and P.GOLD or (look == "rare" and { 0.79, 0.80, 0.82 }) or (look == "off" and P.DIM) or P.INK
        b.label:SetTextColor(t[1], t[2], t[3])
    end
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local win
local S = {} -- what is open: module, inst, boss, diff, pick (row), rows, kind
W.state = S

local function scrollList(parent)
    local l = {}
    l.scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    l.child = CreateFrame("Frame", nil, l.scroll)
    l.child:SetSize(10, 10)
    l.scroll:SetScrollChild(l.child)
    l.rows = {}
    return l
end

local function heading(parent, text)
    local fs = UI.Text(parent, "GameFontNormal", text, UI.IsSoft() and UI.COPPER or UI.GOLD)
    if UI.TitleFont then UI.TitleFont(fs, 13) end
    return fs
end

local function setStatus(text)
    win.status:SetText(text or "")
    win.status:SetShown(text ~= nil)
end

-- Module rail ----------------------------------------------------------------
local function layoutRail()
    local modules = D.Modules()
    win.modules = modules
    for i, m in ipairs(modules) do
        local b = win.rail.buttons[i]
        if not b then
            b = newRound(win.rail)
            b:SetSize(44, 44)
            sizeRound(b, 36, 4)
            win.rail.buttons[i] = b
        end
        b:ClearAllPoints()
        b:SetPoint("TOP", win.rail, "TOP", 0, -14 - (i - 1) * 52)
        picture(b, nil, MODULE_ICONS[m.id] or BOX)
        b.tip, b.tip2 = m.name, m.about
        b.onClick = function() W.OpenModule(m.id) end
        paint(b, m.id == S.module and "open" or "have")
        b:Show()
    end
    for i = #modules + 1, #win.rail.buttons do win.rail.buttons[i]:Hide() end
end

-- Category list --------------------------------------------------------------
local function navRow(i)
    local l = win.list
    local r = l.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, l.child)
    r:SetHeight(NAV_H)
    UI.NavRow(r)
    r.right = UI.Text(r, "GameFontDisableSmall", "")
    r.right:SetPoint("RIGHT", -6, 0)
    r.right:SetJustifyH("RIGHT")
    r:SetScript("OnClick", function(self) if self.onClick then self.onClick() end end)
    l.rows[i] = r
    return r
end

local closedHeads = {}

local function fillList(entries)
    local l = win.list
    local width = l.scroll:GetWidth()
    l.child:SetWidth(width)
    local filter = string.lower(strtrim(win.search:GetText() or ""))
    local n, y = 0, 0
    for _, e in ipairs(entries) do
        local show = e.head or filter == "" or string.lower(e.text):find(filter, 1, true)
        if show and not e.head and e.parentHead and closedHeads[e.parentHead] and filter == "" then show = false end
        if show then
            n = n + 1
            local r = navRow(n)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 0, -y)
            r:SetPoint("RIGHT", l.child, "RIGHT", 0, 0)
            UI.NavSet(r, { text = e.text, head = e.head, open = e.head and not closedHeads[e.text], selected = e.selected,
                indent = e.indent, dim = e.dim })
            r.label:SetPoint("RIGHT", -44, 0)
            r.right:SetText(e.right or "")
            r.onClick = e.onClick
            r:Show()
            y = y + NAV_H
        end
    end
    for i = n + 1, #l.rows do l.rows[i]:Hide() end
    l.child:SetHeight(math.max(y, 10))
end

local function listEntries()
    local entries = {}
    if S.kind == "crafting" then
        -- the open profession's recipe groups; "Armor - Cloak" style names get a heading for the part before " - "
        local lastHead
        for _, b in ipairs(S.bosses or {}) do
            local headText, rest = b.name:match("^(.-) %- (.+)$")
            if headText and headText ~= lastHead then
                entries[#entries + 1] = { text = headText, head = true,
                    onClick = function() closedHeads[headText] = not closedHeads[headText] or nil; W.FillList() end }
                lastHead = headText
            elseif not headText then
                lastHead = nil
            end
            entries[#entries + 1] = { text = rest or b.name, selected = b.id == S.boss, indent = headText and 8 or 0,
                parentHead = headText, onClick = function() W.OpenBoss(b.id) end }
        end
        return entries
    end
    for _, group in ipairs(S.instances or {}) do
        local headText = group.name ~= "" and group.name or nil
        if headText then
            entries[#entries + 1] = { text = headText, head = true,
                onClick = function() closedHeads[headText] = not closedHeads[headText] or nil; W.FillList() end }
        end
        for _, inst in ipairs(group.entries) do
            local open = inst.id == S.inst
            entries[#entries + 1] = { text = inst.name, right = inst.level, selected = open and not S.listBosses,
                parentHead = headText, onClick = function() W.OpenInstance(inst.id) end }
            -- tables with no portraits (PvP, Collections ...) list their pages under the open entry, not in the strip
            if open and S.listBosses then
                for _, b in ipairs(S.bosses or {}) do
                    entries[#entries + 1] = { text = b.name, selected = b.id == S.boss, indent = 12, parentHead = headText,
                        onClick = function() W.OpenBoss(b.id) end }
                end
            end
        end
    end
    return entries
end

function W.FillList() fillList(listEntries()) end

-- Strip ------------------------------------------------------------------------
local function stripEntries()
    local out = {}
    if S.kind == "crafting" then
        local skills = D.Skills()
        local _, class = UnitClass("player")
        local have, other = {}, {}
        for _, group in ipairs(S.instances or {}) do
            for _, inst in ipairs(group.entries) do
                local key = inst.id:gsub("Forever$", "")
                if not CLASS_ONLY[key] or CLASS_ONLY[key] == class then
                    local skill = skills[inst.name]
                    local e = {
                        name = inst.name, icon = PROFESSION_SPELLS[key] and spellIcon(PROFESSION_SPELLS[key]) or BOX,
                        small = skill == nil, sub = skill and (skill.rank .. " / " .. skill.max),
                        look = inst.id == S.inst and "open" or (skill and "have" or "off"),
                        tip2 = skill and ("Your skill: " .. skill.rank .. " / " .. skill.max) or "Not learned",
                        onClick = function() W.OpenInstance(inst.id) end,
                    }
                    local list = skill and have or other
                    list[#list + 1] = e
                end
            end
        end
        for _, e in ipairs(have) do out[#out + 1] = e end
        for _, e in ipairs(other) do out[#out + 1] = e end
        return out
    end
    if S.listBosses then return out end
    for _, b in ipairs(S.bosses or {}) do
        out[#out + 1] = {
            name = b.name, display = b.display, icon = BOX,
            look = b.id == S.boss and "open" or (b.rare and "rare" or "have"),
            tip2 = b.level and ("Level " .. b.level) or nil,
            onClick = function() W.OpenBoss(b.id) end,
        }
    end
    return out
end

local function fillStrip()
    local strip = win.strip
    local entries = stripEntries()
    local width = strip:GetWidth()
    local nWide, nSmall = 0, 0
    for _, e in ipairs(entries) do if e.small then nSmall = nSmall + 1 else nWide = nWide + 1 end end
    local wide, small
    if nSmall > 0 then
        small = math.max(28, math.min(42, (width - 16 - nWide * 92) / nSmall))
        wide = nWide > 0 and math.min(100, (width - 16 - small * nSmall) / nWide) or 0
    else
        small = 0
        wide = #entries > 0 and math.min(80, (width - 16) / #entries) or 0
    end
    local used = wide * nWide + small * nSmall
    local gap = (nSmall > 0 and nWide > 0) and math.max(0, math.min(18, width - 16 - used)) or 0
    local x = (width - used - gap) / 2
    for i, e in ipairs(entries) do
        local b = strip.buttons[i]
        if not b then
            b = newRound(strip, true)
            strip.buttons[i] = b
        end
        local slot = e.small and small or wide
        local size = e.small and math.min(30, slot - 6) or 46
        sizeRound(b, size, 4 + (e.small and (46 - size) / 2 or 0))
        b:SetSize(math.max(slot, size + 8), STRIP_H - 30)
        b:ClearAllPoints()
        b:SetPoint("TOP", strip, "TOPLEFT", x + slot / 2, -30)
        x = x + slot
        if not e.small and entries[i + 1] and entries[i + 1].small then x = x + gap end
        picture(b, e.display, e.icon)
        local named = not e.small and (wide >= 56 or e.look == "open")
        b.label:SetWidth(math.max(slot - 4, 40))
        b.label:SetText(e.name or "")
        b.label:SetShown(named)
        b.sub:SetText(e.sub or "")
        b.sub:SetShown(named)
        b.tip, b.tip2, b.onClick = e.name, e.tip2, e.onClick
        paint(b, e.look)
        b:Show()
    end
    for i = #entries + 1, #strip.buttons do strip.buttons[i]:Hide() end
end

-- Rows -------------------------------------------------------------------------
local function linkOrSearch(link, name)
    if AuctionHouseFrame and AuctionHouseFrame:IsShown() and name then
        local api = Auctionator and Auctionator.API and Auctionator.API.v1
        if api and api.MultiSearchExact and pcall(api.MultiSearchExact, "Encore-AtlasLoot", { name }) then return end
        local bar = AuctionHouseFrame.SearchBar
        if bar then
            if bar.SetSearchText then bar:SetSearchText(name) elseif bar.SearchBox then bar.SearchBox:SetText(name) end
            if bar.StartSearch then bar:StartSearch() end
        end
        return
    end
    if not link then return end
    local insert = (ChatFrameUtil and ChatFrameUtil.InsertLink) or ChatEdit_InsertLink
    if not (insert and insert(link)) and ChatFrame_OpenChat then ChatFrame_OpenChat(link) end
end
W.LinkOrSearch = linkOrSearch

local function showRowTip(r)
    local row = r.data
    if not row then return end
    GameTooltip:SetOwner(r, "ANCHOR_RIGHT")
    if row.kind == "item" then
        GameTooltip:SetItemByID(row.item)
    elseif row.kind == "recipe" then
        if row.made then GameTooltip:SetItemByID(row.made) else GameTooltip:SetSpellByID(row.spell) end
        local ranks = AL().Data.Profession.GetColorSkillRank(row.spell)
        if ranks then GameTooltip:AddLine(ranks) end
    elseif row.kind == "set" then
        GameTooltip:SetText(row.name, row.colour[1], row.colour[2], row.colour[3])
        GameTooltip:AddLine(row.sub, 1, 1, 1)
    else
        return
    end
    if row.kind ~= "set" then
        GameTooltip:AddLine("Shift-click: link in chat, or search the auction house. Ctrl-click: try on.", 0.62, 0.58, 0.56, true)
    end
    GameTooltip:Show()
end

local function rowFrame(i)
    local l = win.rows
    local r = l.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, l.child)
    r:SetHeight(ROW_H)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    r.sel = r:CreateTexture(nil, "BACKGROUND", nil, 1)
    r.sel:SetAllPoints()
    r.sel:SetColorTexture(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 0.16)
    r.bar = r:CreateTexture(nil, "ARTWORK")
    r.bar:SetPoint("TOPLEFT", 0, -2); r.bar:SetPoint("BOTTOMLEFT", 0, 2)
    r.bar:SetWidth(3)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.05)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(28, 28)
    r.icon:SetPoint("LEFT", 8, 0)
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if UI.ICON_MASK and r.CreateMaskTexture then
        local m = r:CreateMaskTexture()
        m:SetTexture(UI.ICON_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        m:SetAllPoints(r.icon)
        r.icon:AddMaskTexture(m)
    end
    r.name = UI.Text(r, "GameFontNormal", "")
    r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, -1)
    r.name:SetWordWrap(false)
    r.sub = UI.Text(r, "GameFontDisableSmall", "")
    r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
    r.sub:SetWordWrap(false)
    r.right = UI.Text(r, "GameFontHighlightSmall", "")
    r.right:SetPoint("TOPRIGHT", -10, -5)
    r.right:SetJustifyH("RIGHT")
    r.right2 = UI.Text(r, "GameFontDisableSmall", "")
    r.right2:SetPoint("TOPRIGHT", r.right, "BOTTOMRIGHT", 0, -3)
    r.right2:SetJustifyH("RIGHT")
    r.head = heading(r, "")
    r.head:SetPoint("LEFT", 8, -2)
    r.line = r:CreateTexture(nil, "ARTWORK")
    r.line:SetHeight(1)
    r.line:SetPoint("BOTTOMLEFT", 8, 4); r.line:SetPoint("BOTTOMRIGHT", -8, 4)
    local c = UI.IsSoft() and UI.COPPER or UI.GOLD
    r.line:SetColorTexture(c[1], c[2], c[3], 0.3)
    r:SetScript("OnEnter", showRowTip)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:SetScript("OnClick", function(self, button)
        local row = self.data
        if not row or row.kind == "head" or row.kind == "faction" then return end
        local link = row.link or (row.kind == "recipe" and AL().Data.Profession.GetChatLink and AL().Data.Profession.GetChatLink(row.spell))
        if IsModifiedClick and IsModifiedClick("DRESSUP") or IsControlKeyDown() then
            if row.link and DressUpItemLink then DressUpItemLink(row.link) end
            return
        end
        if IsShiftKeyDown() then linkOrSearch(link, row.name) return end
        if button == "LeftButton" then W.Pick(self.index) end
    end)
    l.rows[i] = r
    return r
end

local function filterRows(rows)
    local filter = string.lower(strtrim(win.search:GetText() or ""))
    if filter == "" then return rows end
    local out = {}
    for _, row in ipairs(rows) do
        local text = row.name or row.text or ""
        if row.kind == "head" or string.lower(text):find(filter, 1, true) then out[#out + 1] = row end
    end
    return out
end

local function fillRows()
    local l = win.rows
    local width = l.scroll:GetWidth()
    l.child:SetWidth(width)
    local rows = filterRows(S.rows or {})
    S.shown = rows
    local y = 0
    for i, row in ipairs(rows) do
        local r = rowFrame(i)
        r.data, r.index = row, i
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 0, -y)
        r:SetWidth(width)
        local isHead = row.kind == "head" or row.kind == "faction"
        r.head:SetShown(isHead); r.line:SetShown(isHead)
        r.icon:SetShown(not isHead)
        r.name:SetShown(not isHead); r.sub:SetShown(not isHead)
        r.right:SetShown(not isHead); r.right2:SetShown(not isHead)
        if isHead then
            r.head:SetText(row.text or "")
            r.bg:SetColorTexture(0, 0, 0, 0)
            r.sel:Hide(); r.bar:Hide()
            r:SetHeight(26)
            y = y + 26
        else
            r:SetHeight(ROW_H)
            r.icon:SetTexture(row.icon or UNKNOWN)
            r.name:SetText(row.name or "")
            local c = row.colour or UI.INK
            r.name:SetTextColor(c[1], c[2], c[3])
            r.sub:SetText(row.sub or "")
            r.right:SetText(row.right or "")
            r.right2:SetText(row.right2 or "")
            local rightW = math.max(r.right:GetStringWidth(), r.right2:GetStringWidth())
            r.name:SetPoint("RIGHT", r, "RIGHT", -(rightW + 20), 0)
            r.sub:SetPoint("RIGHT", r, "RIGHT", -(rightW + 20), 0)
            r.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.025 or 0)
            r.sel:SetShown(S.pick == row)
            if row.kind == "recipe" then
                r.bar:SetColorTexture(c[1], c[2], c[3], 1); r.bar:Show()
            else
                r.bar:Hide()
            end
            y = y + ROW_H
        end
        r:Show()
    end
    for i = #rows + 1, #l.rows do l.rows[i]:Hide() end
    l.child:SetHeight(math.max(y, 10))
    win.empty:SetShown(#rows == 0)
end

-- Detail pane ------------------------------------------------------------------
local function paneButton(text, onClick)
    local b = UI.Button(win.pane, text, onClick, PANE_W - 28)
    return b
end

local function fillPane()
    local p = win.pane
    local row = S.pick
    for _, f in ipairs(p.parts) do f:Hide() end
    p.tip:Hide()
    if not row then
        p.hint:Show()
        return
    end
    p.hint:Hide()
    p.icon:SetTexture(row.icon or UNKNOWN); p.icon:Show()
    p.name:SetText(row.name or ""); p.name:Show()
    local c = row.colour or UI.INK
    p.name:SetTextColor(c[1], c[2], c[3])
    p.sub:SetText(row.sub or ""); p.sub:Show()
    local y = -64
    local function head(text)
        local h = p.heads[#p.usedHeads + 1]
        if not h then
            h = heading(p, "")
            p.heads[#p.heads + 1] = h
            p.parts[#p.parts + 1] = h
        end
        p.usedHeads[#p.usedHeads + 1] = h
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", 14, y)
        h:SetText(text)
        h:Show()
        y = y - 20
    end
    local function line(text, icon, right)
        local n = #p.usedLines + 1
        local l = p.lines[n]
        if not l then
            l = CreateFrame("Button", nil, p)
            l:SetSize(PANE_W - 28, 22)
            l.icon = l:CreateTexture(nil, "ARTWORK")
            l.icon:SetSize(20, 20)
            l.icon:SetPoint("LEFT")
            l.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            l.text = UI.Text(l, "GameFontHighlightSmall", "")
            l.text:SetPoint("LEFT", l.icon, "RIGHT", 6, 0)
            l.text:SetPoint("RIGHT", -40, 0)
            l.text:SetWordWrap(false)
            l.right = UI.Text(l, "GameFontNormalSmall", "", UI.GOLD)
            l.right:SetPoint("RIGHT")
            l.right:SetJustifyH("RIGHT")
            l:SetScript("OnEnter", function(self)
                if not self.item then return end
                GameTooltip:SetOwner(self, "ANCHOR_LEFT")
                GameTooltip:SetItemByID(self.item)
                GameTooltip:Show()
            end)
            l:SetScript("OnLeave", function() GameTooltip:Hide() end)
            l:SetScript("OnClick", function(self)
                if self.item and IsShiftKeyDown() then
                    local name, link = C_Item.GetItemInfo(self.item)
                    linkOrSearch(link, name)
                end
            end)
            p.lines[n] = l
            p.parts[#p.parts + 1] = l
        end
        p.usedLines[n] = l
        l:ClearAllPoints()
        l:SetPoint("TOPLEFT", 14, y)
        l.icon:SetShown(icon ~= nil)
        l.icon:SetTexture(icon)
        l.text:ClearAllPoints()
        l.text:SetPoint("LEFT", icon and l.icon or l, icon and "RIGHT" or "LEFT", icon and 6 or 0, 0)
        l.text:SetPoint("RIGHT", -40, 0)
        l.text:SetText(text or "")
        l.right:SetText(right or "")
        l.item = nil
        l:Show()
        y = y - 24
        return l
    end
    p.usedHeads, p.usedLines = {}, {}

    if row.kind == "item" or (row.kind == "recipe" and row.made) then
        -- the game's own tooltip, inside the pane
        local tip = p.tip
        tip:SetOwner(p, "ANCHOR_NONE")
        tip:ClearAllPoints()
        tip:SetPoint("TOPLEFT", p, "TOPLEFT", 10, y)
        tip:SetItemByID(row.item or row.made)
        tip:Show()
        local h = tip:GetHeight() or 120
        if h > 230 then h = 230 end
        y = y - h - 8
    end
    if row.kind == "item" and S.bossInfo then
        head("Drops from")
        line(S.bossInfo.name, nil, row.chance and format("%.1f%%", row.chance) or nil)
    elseif row.kind == "recipe" then
        local learn, yellow, green, grey = D.Ranks(row.spell)
        if learn then
            head("Skill-up points")
            line(yellow and format("%s%d|r learn   %s%d|r   %s%d|r   %s%d|r", hex(SKILL.orange), learn,
                hex(SKILL.yellow), yellow, hex(SKILL.green), green, hex(SKILL.grey), grey) or (learn .. " to learn"))
        end
        local d = AL().Data.Profession.GetProfessionData(row.spell)
        if d and type(d[6]) == "table" and #d[6] > 0 then
            head("Reagents")
            for i, item in ipairs(d[6]) do
                local icon, name = itemLook(item)
                local l = line(name, icon, "x" .. tostring(d[7] and d[7][i] or 1))
                l.item = item
            end
        end
        local recipe = AL().Data.Recipe and AL().Data.Recipe.GetRecipeForSpell and AL().Data.Recipe.GetRecipeForSpell(row.spell)
        local from = D.LearnFrom(S.profName, row.spell)
        if recipe or from then
            head("Learn from")
            if recipe then
                local icon, name = itemLook(recipe)
                local l = line(name, icon)
                l.item = recipe
            end
            if from then line(from) end
        end
    elseif row.kind == "set" then
        local items = AL().Data.ItemSet.GetSetItems(row.set)
        if items then
            head("Pieces")
            for _, item in ipairs(items) do
                local icon, name = itemLook(item)
                local l = line(name, icon)
                l.item = item
            end
        end
    end
    local link = row.link or (row.kind == "recipe" and AL().Data.Profession.GetChatLink and AL().Data.Profession.GetChatLink(row.spell))
    p.chat:SetShown(link ~= nil)
    p.chat.link = link
    p.ah:SetShown(row.kind ~= "set" and row.name ~= nil)
    p.dress:SetShown(row.link ~= nil and row.kind == "item")
end

function W.Pick(index)
    local row = S.shown and S.shown[index]
    S.pick = row
    fillRows()
    fillPane()
end

-- Header -----------------------------------------------------------------------
local function fillHeader()
    local h = win.headText
    if S.kind == "crafting" then
        local skill = S.profName and D.Skills()[S.profName]
        h.title:SetText(S.profName or "")
        h.sub:SetText(skill and format("Your skill %d / %d", skill.rank, skill.max) or "Not learned")
    else
        local inst
        for _, g in ipairs(S.instances or {}) do
            for _, e in ipairs(g.entries) do if e.id == S.inst then inst = e end end
        end
        h.title:SetText(inst and inst.name or "")
        local bosses = 0
        for _, b in ipairs(S.bosses or {}) do if not b.extra then bosses = bosses + 1 end end
        local parts = {}
        if not S.listBosses and bosses > 0 then parts[#parts + 1] = bosses .. (bosses == 1 and " boss" or " bosses") end
        if inst and inst.level then parts[#parts + 1] = "level " .. inst.level end
        h.sub:SetText(table.concat(parts, "  ·  "))
    end
    local b = S.bossInfo
    win.listTitle:SetText(b and b.name or "")
    win.listSub:SetText(b and b.level and ("Level " .. b.level) or "")
    -- difficulties
    local diffs = (S.module and S.inst and S.boss) and D.Difficulties(S.module, S.inst, S.boss) or {}
    for i, d in ipairs(diffs) do
        local btn = win.diffs[i]
        if not btn then
            btn = UI.Button(win.main, "", nil, 80)
            win.diffs[i] = btn
        end
        btn:SetText(plain(d.name))
        btn:SetWidth(math.max(60, btn:GetFontString():GetStringWidth() + 20))
        btn:ClearAllPoints()
        if i == 1 then btn:SetPoint("TOPRIGHT", win.main, "TOPRIGHT", -12, -(STRIP_H + 10))
        else btn:SetPoint("RIGHT", win.diffs[i - 1], "LEFT", -4, 0) end
        btn:SetOn(d.id == S.diff)
        btn:SetScript("OnClick", function() S.diff = d.id; saved().diff = d.id; W.LoadRows() end)
        btn:SetShown(#diffs > 1)
    end
    for i = #diffs + 1, #win.diffs do win.diffs[i]:Hide() end
end

---------------------------------------------------------------------------
-- Opening things
---------------------------------------------------------------------------
function W.LoadRows()
    S.pick = nil
    if not (S.module and S.inst and S.boss) then S.rows = {} fillRows() fillPane() fillHeader() return end
    local data = D.Module(S.module)
    local content = data and data[S.inst]
    if content and not content.items[S.boss] then S.boss = 1 end
    local diffs = D.Difficulties(S.module, S.inst, S.boss)
    local okDiff = false
    for _, d in ipairs(diffs) do if d.id == S.diff then okDiff = true end end
    if not okDiff then S.diff = (content and content.LoadDifficulty) or (diffs[1] and diffs[1].id) or 1 end
    local rows, waitFor = D.Rows(S.module, S.inst, S.boss, S.diff)
    if not rows then
        setStatus("Loading " .. tostring(waitFor) .. " ...")
        AL().Loader:LoadModule(waitFor, function() if win:IsShown() then W.LoadRows() end end)
        return
    end
    setStatus(nil)
    S.bossInfo = nil
    for _, b in ipairs(S.bosses or {}) do if b.id == S.boss then S.bossInfo = b end end
    local ctx = { rank = nil, profName = S.profName }
    if S.kind == "crafting" then
        local skill = S.profName and D.Skills()[S.profName]
        ctx.rank = skill and skill.rank
    end
    for _, row in ipairs(rows) do D.Describe(row, ctx) end
    S.rows, S.ctx = rows, ctx
    win.rows.scroll:SetVerticalScroll(0)
    fillHeader()
    fillRows()
    fillPane()
end

function W.OpenBoss(id)
    S.boss = id
    saved().boss = S.module .. ":" .. S.inst .. ":" .. id
    W.FillList()
    fillStrip()
    W.LoadRows()
end

function W.OpenInstance(id)
    S.inst = id
    saved().inst[S.module] = id
    S.bosses = D.Bosses(S.module, id)
    S.profName = nil
    if S.kind == "crafting" then
        for _, g in ipairs(S.instances) do for _, e in ipairs(g.entries) do if e.id == id then S.profName = e.name end end end
    end
    -- portraits go in the strip; pages without any (PvP, Collections ...) are listed under the entry instead
    local portraits = false
    for _, b in ipairs(S.bosses) do if b.display or b.npcID then portraits = true end end
    S.listBosses = S.kind ~= "crafting" and not portraits
    local keep = saved().boss
    S.boss = nil
    for _, b in ipairs(S.bosses) do if keep == S.module .. ":" .. id .. ":" .. b.id then S.boss = b.id end end
    S.boss = S.boss or (S.bosses[1] and S.bosses[1].id)
    win.list.scroll:SetVerticalScroll(0)
    W.FillList()
    fillStrip()
    W.LoadRows()
end

function W.OpenModule(id)
    S.module = id
    saved().module = id
    S.kind = D.IsCrafting(id) and "crafting" or "loot"
    layoutRail()
    local state = AL().Loader:LoadModule(id, function()
        if S.module ~= id then return end
        setStatus(nil)
        S.instances = D.Instances(id)
        local want = saved().inst[id]
        local first, found, yours
        local skills = S.kind == "crafting" and D.Skills() or {}
        for _, g in ipairs(S.instances) do
            for _, e in ipairs(g.entries) do
                first = first or e.id
                if e.id == want then found = want end
                if not yours and skills[e.name] then yours = e.id end
            end
        end
        -- the last page open here, else (Crafting) your first profession, else the first page
        first = found or yours or first
        if first then W.OpenInstance(first) else S.rows = {} W.FillList() fillStrip() fillRows() fillPane() end
    end)
    if state == "InCombat" then setStatus("AtlasLoot loads this after combat.")
    elseif state == "DISABLED" then setStatus("This AtlasLoot module is turned off in your AddOns list.")
    elseif state == "MISSING" then setStatus("This AtlasLoot module is not installed.") end
end

---------------------------------------------------------------------------
-- Building the window
---------------------------------------------------------------------------
local function build()
    local sv = saved()
    win = UI.Window({
        name = "EncoreAtlasLootWindow", title = "AtlasLoot", icon = "Interface\\AddOns\\EncoreEssentials_AtlasLoot\\Media\\encore-atlasloot-icon",
        width = WIDTH, height = HEIGHT, minW = 1000, minH = 560, saved = sv,
        onResized = function() if win:IsShown() then W.Relayout() end end,
    })
    local c = win.content

    -- AtlasLoot's own window
    win.own = UI.Button(win.header, "AtlasLoot's window", function()
        win:Hide()
        if W.origToggle then W.origToggle(AL().GUI) else AL().GUI:Toggle() end
    end, 140)
    win.own:SetPoint("RIGHT", win.header, "RIGHT", -24, 0)

    -- left: module medallions
    win.rail = CreateFrame("Frame", nil, c)
    win.rail:SetPoint("TOPLEFT"); win.rail:SetPoint("BOTTOMLEFT")
    win.rail:SetWidth(RAIL_W)
    local railBg = win.rail:CreateTexture(nil, "BACKGROUND")
    railBg:SetAllPoints()
    railBg:SetColorTexture(0, 0, 0, 0.22)
    win.rail.buttons = {}

    -- category list
    local listPane = CreateFrame("Frame", nil, c)
    listPane:SetPoint("TOPLEFT", win.rail, "TOPRIGHT", 0, 0)
    listPane:SetPoint("BOTTOMLEFT", win.rail, "BOTTOMRIGHT", 0, 0)
    listPane:SetWidth(LIST_W)
    local sep = listPane:CreateTexture(nil, "BORDER")
    sep:SetPoint("TOPRIGHT"); sep:SetPoint("BOTTOMRIGHT"); sep:SetWidth(1)
    sep:SetColorTexture(1, 1, 1, 0.06)
    win.search = CreateFrame("EditBox", nil, listPane, "SearchBoxTemplate")
    win.search:SetSize(LIST_W - 22, 20)
    win.search:SetPoint("TOPLEFT", 14, -8)
    win.search:SetAutoFocus(false)
    if type(win.search.Instructions) == "table" then win.search.Instructions:SetText("Search this page") end
    win.search:HookScript("OnTextChanged", function() W.FillList(); fillRows() end)
    win.list = scrollList(listPane)
    win.list.scroll:SetPoint("TOPLEFT", 4, -34)
    win.list.scroll:SetPoint("BOTTOMRIGHT", -24, 6)

    -- detail pane on the right
    win.pane = CreateFrame("Frame", nil, c)
    win.pane:SetPoint("TOPRIGHT"); win.pane:SetPoint("BOTTOMRIGHT")
    win.pane:SetWidth(PANE_W)
    local paneBg = win.pane:CreateTexture(nil, "BACKGROUND")
    paneBg:SetAllPoints()
    paneBg:SetColorTexture(0, 0, 0, 0.16)
    local p = win.pane
    p.parts, p.heads, p.lines = {}, {}, {}
    p.icon = p:CreateTexture(nil, "ARTWORK")
    p.icon:SetSize(42, 42)
    p.icon:SetPoint("TOPLEFT", 14, -12)
    p.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    p.name = UI.Text(p, "GameFontNormalLarge", "")
    p.name:SetPoint("TOPLEFT", p.icon, "TOPRIGHT", 10, -2)
    p.name:SetPoint("RIGHT", -12, 0)
    p.name:SetWordWrap(true)
    p.name:SetMaxLines(2)
    p.sub = UI.Text(p, "GameFontDisableSmall", "")
    p.sub:SetPoint("TOPLEFT", p.name, "BOTTOMLEFT", 0, -3)
    p.parts[#p.parts + 1] = p.icon; p.parts[#p.parts + 1] = p.name; p.parts[#p.parts + 1] = p.sub
    p.hint = UI.Text(p, "GameFontDisable", "Click an item to see it here.")
    p.hint:SetPoint("TOPLEFT", 14, -16)
    p.hint:SetPoint("RIGHT", -14, 0)
    p.hint:SetWordWrap(true)
    p.tip = CreateFrame("GameTooltip", "EncoreAtlasLootPaneTip", p, "GameTooltipTemplate")
    p.tip:SetFrameLevel(p:GetFrameLevel() + 5)
    p.chat = paneButton("Link in chat", function(self) linkOrSearch(self.link) end)
    p.ah = paneButton("Search the auction house", function()
        local row = S.pick
        if not row then return end
        if not (AuctionHouseFrame and AuctionHouseFrame:IsShown()) then
            UIErrorsFrame:AddMessage("Open the auction house first.", 1, 0.82, 0)
            return
        end
        linkOrSearch(nil, row.name)
    end)
    p.dress = paneButton("Try on", function() if S.pick and S.pick.link then DressUpItemLink(S.pick.link) end end)
    p.dress:SetPoint("BOTTOM", p, "BOTTOM", 0, 12)
    p.ah:SetPoint("BOTTOM", p.dress, "TOP", 0, 6)
    p.chat:SetPoint("BOTTOM", p.ah, "TOP", 0, 6)
    p.parts[#p.parts + 1] = p.chat; p.parts[#p.parts + 1] = p.ah; p.parts[#p.parts + 1] = p.dress

    -- the middle: strip band, title line, rows
    win.main = CreateFrame("Frame", nil, c)
    win.main:SetPoint("TOPLEFT", listPane, "TOPRIGHT", 0, 0)
    win.main:SetPoint("BOTTOMRIGHT", win.pane, "BOTTOMLEFT", 0, 0)
    local band = win.main:CreateTexture(nil, "BACKGROUND")
    band:SetPoint("TOPLEFT"); band:SetPoint("TOPRIGHT")
    band:SetHeight(STRIP_H)
    band:SetColorTexture(0, 0, 0, 0.18)
    win.headText = {}
    win.headText.title = UI.Text(win.main, "GameFontNormalLarge", "", UI.GOLD)
    win.headText.title:SetPoint("TOPLEFT", 14, -8)
    win.headText.sub = UI.Text(win.main, "GameFontDisableSmall", "")
    win.headText.sub:SetPoint("TOPRIGHT", -14, -12)
    win.strip = CreateFrame("Frame", nil, win.main)
    win.strip:SetPoint("TOPLEFT"); win.strip:SetPoint("TOPRIGHT")
    win.strip:SetHeight(STRIP_H)
    win.strip.buttons = {}
    win.listTitle = UI.Text(win.main, "GameFontNormal", "", UI.INK)
    if UI.TitleFont then UI.TitleFont(win.listTitle, 15) end
    win.listTitle:SetPoint("TOPLEFT", 14, -(STRIP_H + 12))
    win.listSub = UI.Text(win.main, "GameFontDisableSmall", "")
    win.listSub:SetPoint("LEFT", win.listTitle, "RIGHT", 10, 0)
    win.diffs = {}
    win.rows = scrollList(win.main)
    win.rows.scroll:SetPoint("TOPLEFT", 6, -(STRIP_H + 38))
    win.rows.scroll:SetPoint("BOTTOMRIGHT", -26, 26)
    win.hint = UI.Text(win.main, "GameFontDisableSmall",
        "Hover: the game's item tooltip   ·   Shift-click: link in chat, or search the auction house   ·   Ctrl-click: try on")
    win.hint:SetPoint("BOTTOMLEFT", 14, 8)
    win.empty = UI.Text(win.main, "GameFontDisable", "Nothing to show here.")
    win.empty:SetPoint("TOP", win.rows.scroll, "TOP", 0, -30)
    win.status = UI.Text(win.main, "GameFontNormal", "", UI.GOLD)
    win.status:SetPoint("TOP", win.rows.scroll, "TOP", 0, -60)
    win.status:Hide()

    -- item names arrive from the server later: show them when they do
    win:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    win:RegisterEvent("SKILL_LINES_CHANGED")
    win:SetScript("OnEvent", function(self, event, item)
        if not self:IsShown() then return end
        if event == "GET_ITEM_INFO_RECEIVED" then
            if not pending[item] then return end
            pending[item] = nil
            if self.redraw then return end
            self.redraw = true
            C_Timer.After(0.2, function()
                self.redraw = nil
                if not self:IsShown() or not S.rows then return end
                for _, row in ipairs(S.rows) do D.Describe(row, S.ctx or {}) end
                fillRows()
                fillPane()
            end)
        elseif event == "SKILL_LINES_CHANGED" and S.kind == "crafting" then
            fillStrip()
        end
    end)
    win:HookScript("OnShow", function() W.Relayout() end)
end

function W.Relayout()
    if not win then return end
    win.strip:SetWidth(win.main:GetWidth())
    layoutRail()
    W.FillList()
    fillStrip()
    fillRows()
end

function W.Open()
    if not (AL() and AL().ItemDB and AL().Loader) then
        print("|cffeb9339Encore-AtlasLoot|r: AtlasLoot is not loaded.")
        return
    end
    if not win then build() end
    win:Show()
    if not S.module then
        local want = saved().module
        local modules = D.Modules()
        local pick = modules[1] and modules[1].id
        for _, m in ipairs(modules) do if m.id == want then pick = want end end
        if pick then W.OpenModule(pick) end
    end
end

function W.Toggle()
    if win and win:IsShown() then win:Hide() else W.Open() end
end

---------------------------------------------------------------------------
-- AtlasLoot's minimap button, /al and its key binding open this window; /eal does too.
---------------------------------------------------------------------------
local function hookAtlasLoot()
    local GUI = AL() and AL().GUI
    if not GUI or W.origToggle then return end
    W.origToggle = GUI.Toggle
    GUI.Toggle = function(self, ...)
        if AL().GUI.frame and AL().GUI.frame:IsShown() then return W.origToggle(self, ...) end
        return W.Toggle()
    end
end

local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent", hookAtlasLoot)

SLASH_ENCOREATLASLOOT1 = "/eal"
SlashCmdList.ENCOREATLASLOOT = function() W.Toggle() end
