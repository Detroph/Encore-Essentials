-- Encore-Loot, Crafting tab: the professions across the top (your skill under the ones you have), the game's own
-- categories on the left (item class, subclass and slot of what the recipe makes, as the auction house sorts them),
-- and the recipes of the picked category: names and skill numbers coloured for your skill, where you learn each one
-- (trainer, boss drop, mob drop, reputation, vendor, quest, or not known yet), and whether you know it.
-- Hover a recipe for what it makes, its reagents with auction prices and every place to learn it.
local _, ns = ...
local Encore = _G.EncoreEssentials
local UI = Encore.UI
local Loot, W = ns.Loot, ns.W

local V = { key = "crafting", name = "Crafting" }
Loot.views.crafting = V

local PROFS = {
    { "Alchemy", "Interface\\Icons\\Trade_Alchemy" }, { "Blacksmithing", "Interface\\Icons\\Trade_BlackSmithing" },
    { "Enchanting", "Interface\\Icons\\Trade_Engraving" }, { "Engineering", "Interface\\Icons\\Trade_Engineering" },
    { "Inscription", "Interface\\Icons\\INV_Inscription_Tradeskill01" }, { "Jewelcrafting", "Interface\\Icons\\INV_Misc_Gem_01" },
    { "Leatherworking", "Interface\\Icons\\Trade_LeatherWorking" }, { "Tailoring", "Interface\\Icons\\Trade_Tailoring" },
    { "Mining", "Interface\\Icons\\Trade_Mining" }, { "Cooking", "Interface\\Icons\\INV_Misc_Food_15" },
    { "First Aid", "Interface\\Icons\\Spell_Holy_SealOfSacrifice" }, { "Poisons", "Interface\\Icons\\Trade_BrewPoison" },
}
local SKILLS = Loot.SKILL_COLOURS

local list, main, strip, title, info, skillChoice, hideKnown, sources, grid
local byProf -- [profession name] = { spell, ... }

local function S()
    local s = Loot:Settings()
    if type(s.craftClosed) ~= "table" then s.craftClosed = {} end
    return s
end

local function recipesOf(prof)
    if not byProf then
        byProf = {}
        for spell, r in pairs(ns.Recipes) do
            local p = ns.Professions[r.prof]
            if p and not r.old then
                byProf[p] = byProf[p] or {}
                table.insert(byProf[p], spell)
            end
        end
    end
    return byProf[prof] or {}
end

local function pickedProf()
    local s, mine = S(), Loot.MySkills()
    if not s.prof then
        for _, p in ipairs(PROFS) do if mine[p[1]] and #recipesOf(p[1]) > 0 then s.prof = p[1] break end end
        s.prof = s.prof or "Blacksmithing"
    end
    return s.prof, mine[s.prof]
end

local function catKey(a, b, c) return a .. "\001" .. (b or "") .. "\001" .. (c or "") end

-- Recipes in the picked category: "" is all; "a" a class, "a\001b" a subclass, "a\001b\001c" a slot.
local function inCat(spell, cat)
    if not cat or cat == "" then return true end
    local a, b, c = Loot.RecipeCategory(spell)
    local key = catKey(a, b, c)
    return key:sub(1, #cat) == cat and (#key == #cat or key:sub(#cat + 1, #cat + 1) == "\001")
end

local function sourceKind(spell)
    local src = Loot.RecipeSources(spell)
    return src[1] and src[1].kind or "none", src
end

---------------------------------------------------------------------------
-- Left list: the game's categories
---------------------------------------------------------------------------
local function fillList(prof)
    local s, q = S(), list:Query()
    local tree, order = {}, {}
    local total = 0
    for _, spell in ipairs(recipesOf(prof)) do
        local r = ns.Recipes[spell]
        if q == "" or (r.name or ""):lower():find(q, 1, true) then
            total = total + 1
            local a, b, c = Loot.RecipeCategory(spell)
            local A = tree[a]
            if not A then A = { n = 0, subs = {}, order = {} }; tree[a] = A; order[#order + 1] = a end
            A.n = A.n + 1
            if b then
                local B = A.subs[b]
                if not B then B = { n = 0, subs = {}, order = {} }; A.subs[b] = B; A.order[#A.order + 1] = b end
                B.n = B.n + 1
                if c then
                    if not B.subs[c] then B.subs[c] = { n = 0 }; B.order[#B.order + 1] = c end
                    B.subs[c].n = B.subs[c].n + 1
                end
            end
        end
    end
    table.sort(order, function(x, y)
        if x == "Other" or y == "Other" then return y == "Other" and x ~= "Other" end
        return x < y
    end)
    local cur = s.cat or ""
    local entries = { { text = "All recipes", right = tostring(total), selected = cur == "", onClick = function() s.cat = ""; V:Refresh() end } }
    local function add(text, key, n, depth, hasKids)
        local open = q ~= "" or s.craftClosed[key] == false
        entries[#entries + 1] = { text = text, right = tostring(n), head = hasKids, open = open, selected = cur == key,
            indent = depth * 12, onClick = function()
                if hasKids then
                    if cur == key and open then s.craftClosed[key] = true else s.craftClosed[key] = false end
                end
                s.cat = key
                V:Refresh()
            end }
        return open
    end
    for _, a in ipairs(order) do
        local A = tree[a]
        table.sort(A.order)
        if add(a, a, A.n, 0, #A.order > 0) then
            for _, b in ipairs(A.order) do
                local B = A.subs[b]
                table.sort(B.order)
                if add(b, a .. "\001" .. b, B.n, 1, #B.order > 0) then
                    for _, c in ipairs(B.order) do add(c, catKey(a, b, c), B.subs[c].n, 2, false) end
                end
            end
        end
    end
    list:Set(entries)
end

---------------------------------------------------------------------------
-- Recipe rows
---------------------------------------------------------------------------
local function hex(c) return ("|cff%02x%02x%02x"):format(c[1] * 255, c[2] * 255, c[3] * 255) end

local function skillText(r)
    local parts = {}
    for _, x in ipairs({ { r.skill or r.orange, SKILLS.orange }, { r.yellow, SKILLS.yellow }, { r.green, SKILLS.green }, { r.grey, SKILLS.grey } }) do
        if x[1] then parts[#parts + 1] = hex(x[2]) .. x[1] .. "|r" end
    end
    return table.concat(parts, " ")
end

local function reagentText(r)
    local parts = {}
    for i = 1, #(r.reagents or {}), 2 do parts[#parts + 1] = r.reagents[i + 1] .. " " .. Loot.ItemName(r.reagents[i]) end
    return table.concat(parts, ", ")
end

local function recipeTooltip(spell, tip)
    local r = ns.Recipes[spell]
    if r.makes then Loot.ItemTooltip(r.makes, tip) else tip:SetText(r.name or "", UI.GOLD[1], UI.GOLD[2], UI.GOLD[3]) end
    tip:AddLine(" ")
    tip:AddLine("Reagents", UI.GOLD[1], UI.GOLD[2], UI.GOLD[3])
    local total, missing = 0, 0
    for i = 1, #(r.reagents or {}), 2 do
        local id, n = r.reagents[i], r.reagents[i + 1]
        local p = Loot.Price(id)
        if p then total = total + p * n else missing = missing + 1 end
        tip:AddDoubleLine(n .. "x " .. Loot.ItemName(id), p and UI.Coins(p * n, true) or "", 1, 1, 1, 1, 1, 1)
    end
    if total > 0 then tip:AddDoubleLine("Reagents at auction prices", UI.Coins(total, true) .. (missing > 0 and " +" or ""), 0.62, 0.59, 0.56, 1, 1, 1) end
    tip:AddLine(" ")
    tip:AddLine("Learn from", UI.GOLD[1], UI.GOLD[2], UI.GOLD[3])
    for _, s in ipairs(Loot.RecipeSources(spell)) do
        tip:AddDoubleLine(s.label .. (s.text ~= "" and (": " .. s.text) or ""), (s.where or "") ..
            (s.price and ("  " .. UI.Coins(s.price, true)) or ""), 1, 1, 1, 0.62, 0.59, 0.56)
    end
    if r.item then tip:AddLine("Recipe item: " .. Loot.ItemName(r.item), 0.62, 0.59, 0.56) end
end

local SPEC = {
    nameTitle = "Recipe", nameKey = "name", min = 5000,
    cols = { { title = "Skill", width = 120, key = "skill" }, { title = "Learn from", width = 260, key = "from" },
        { title = "", width = 70, key = "known", right = true } },
    empty = "No recipes here.",
}

function V:Refresh()
    local s = S()
    local prof, mine = pickedProf()
    local skill = mine and mine.skill
    -- professions strip
    local entries = {}
    local all = Loot.MySkills()
    for _, p in ipairs(PROFS) do
        local n = #recipesOf(p[1])
        if n > 0 then
            local m = all[p[1]]
            entries[#entries + 1] = { icon = p[2], label = p[1], sub = m and (m.skill .. " / " .. m.max) or (n .. " recipes"),
                selected = p[1] == prof, onClick = function() s.prof = p[1]; s.cat = ""; V:Refresh() end }
        end
    end
    strip:Set(entries)
    list:SetPlaceholder("Search " .. prof)
    fillList(prof)

    local cat = s.cat or ""
    local a, b, c = strsplit("\001", cat)
    title:SetText(cat == "" and ("All " .. prof .. " recipes") or table.concat({ a, b ~= "" and b or nil, c ~= "" and c or nil }, " · "))
    local q, want, filter = list:Query(), s.skillFilter or "any", s.source or "all"
    local counts, rows, known, n = {}, {}, 0, 0
    for _, spell in ipairs(recipesOf(prof)) do
        local r = ns.Recipes[spell]
        if inCat(spell, cat) and (q == "" or (r.name or ""):lower():find(q, 1, true)) then
            local knows = Loot.Knows(spell)
            local colour = Loot.RecipeColour(r, skill)
            local okSkill = want == "any" or (want == "learn" and colour and colour ~= "red")
                or (want == "skillup" and colour and colour ~= "red" and colour ~= "grey")
            if okSkill and not (knows and Loot:Opt("hideKnown")) then
                local kind, src = sourceKind(spell)
                counts[kind] = (counts[kind] or 0) + 1
                n = n + 1
                if knows then known = known + 1 end
                if filter == "all" or filter == kind then
                    local it = r.makes and Loot.Item(r.makes)
                    local first = src[1]
                    local nameColour = colour == "red" and SKILLS.red or (it and Loot.QualityColour(it.quality)) or UI.INK
                    rows[#rows + 1] = {
                        icon = it and it.icon or 136243, name = r.name or (it and it.name) or ("Recipe " .. spell),
                        nameColour = nameColour, sub = reagentText(r), dim = false,
                        cells = {
                            { skillText(r) },
                            { first.label .. (first.text ~= "" and ("  |cffffffff" .. first.text .. "|r") or ""), UI.DIM,
                              sub = (first.where or "") .. (#src > 1 and ("  · +" .. (#src - 1) .. " more") or "") },
                            { knows and "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t Known" or (colour == "red" and ("At " .. r.skill) or ""),
                              knows and UI.GREEN or UI.DIM },
                        },
                        sortValues = { name = r.name, skill = r.skill or r.orange or 0, from = first.label .. first.text, known = knows and 1 or 0 },
                        tooltip = function(tip) recipeTooltip(spell, tip) end,
                        onClick = function(button)
                            if r.makes then Loot.ItemClick(r.makes, button) end
                        end,
                    }
                end
            end
        end
    end
    sources:SetLabel("all", "All " .. n)
    for _, k in ipairs(Loot.SOURCE_KINDS) do sources:SetLabel(k[1], k[2] .. " " .. (counts[k[1]] or 0), (counts[k[1]] or 0) > 0) end
    sources:Select(filter)
    skillChoice:SetValue(want)
    skillChoice:SetLocked(skill == nil)
    hideKnown:SetOn(Loot:Opt("hideKnown"))
    info:SetText(n .. " recipes  ·  you know " .. known .. (skill and ("  ·  names and skill numbers coloured for your " .. prof .. " (" .. skill .. ")") or ("  ·  you don't have " .. prof)))
    grid:Set(rows, SPEC)
    Loot:SetStatus(prof .. (cat ~= "" and (" · " .. title:GetText()) or "") .. ": " .. #rows .. " recipes. Hover a recipe for its reagents and every place to learn it.")
end

function V:RefreshItems()
    local scroll = grid.scroll:GetVerticalScroll()
    V:Refresh()
    grid.scroll:SetVerticalScroll(scroll)
end

function V:Build(panel)
    list = W.List(panel, "Search recipes", function() V:Refresh() end)
    list.well:SetPoint("TOPLEFT")
    list.well:SetPoint("BOTTOMLEFT")
    list.well:SetWidth(Loot.LIST_W)
    main = UI.Well(panel)
    main:SetPoint("TOPLEFT", Loot.LIST_W + 6, 0)
    main:SetPoint("BOTTOMRIGHT")
    strip = W.Strip(main, 46)
    strip.frame:SetPoint("TOPLEFT", 12, -8); strip.frame:SetPoint("TOPRIGHT", -12, -8)
    local rule = main:CreateTexture(nil, "ARTWORK")
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", 16, -96); rule:SetPoint("TOPRIGHT", -16, -96)
    rule:SetColorTexture(UI.COPPER[1], UI.COPPER[2], UI.COPPER[3], 0.3)
    title = UI.Text(main, "GameFontNormalLarge", "", UI.GOLD)
    UI.TitleFont(title, 17)
    title:SetPoint("TOPLEFT", 16, -106)
    info = UI.Text(main, "GameFontHighlightSmall", "", UI.DIM)
    info:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
    hideKnown = W.Switch(main, "Hide recipes I know", function(on) Loot:SetOpt("hideKnown", on); V:Refresh() end)
    hideKnown:SetPoint("TOPRIGHT", -16, -108)
    skillChoice = UI.Choice(main, "", { { "any", "Any skill" }, { "learn", "I can learn now" }, { "skillup", "Gives skill-ups" } },
        function(v) S().skillFilter = v; V:Refresh() end, 150)
    skillChoice:SetWidth(150)
    skillChoice:SetPoint("RIGHT", hideKnown, "LEFT", -16, 0)
    local items = { { "all", "All", 56 } }
    for _, k in ipairs(Loot.SOURCE_KINDS) do items[#items + 1] = { k[1], k[2], k[1] == "none" and 110 or 88 } end
    sources = W.ButtonRow(main, items, function(key) S().source = key; V:Refresh() end)
    sources.frame:SetPoint("TOPLEFT", 16, -146)
    grid = W.Grid(main)
    grid.frame:SetPoint("TOPLEFT", 12, -178)
    grid.frame:SetPoint("BOTTOMRIGHT", -8, 8)
    grid:SetSort("skill", false)
end
