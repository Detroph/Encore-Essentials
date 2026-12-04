-- Encore-DB: loot and recipe database module (load on demand).
-- /encore db opens the window built in Window.lua (design: docs/mockup/encore-db-mockup.html).
-- Data from ForeverDB.net (https://foreverdb.net); see NOTICE.txt.
local _, ns = ...
local Encore = _G.EncoreEssentials
local DB = Encore:RegisterModule("DB", {})
ns.DB = DB
-- The data files (Data\*.lua) are kept out of the public repository and releases (Det, 2026-12-04): they live in
-- local copies only. The lists come from the AtlasLoot addon (AtlasLootData.lua); without both, the lists are empty.
ns.HasData = ns.Loot ~= nil
ns.Loot = ns.Loot or {}
for _, k in ipairs({ "items", "instances", "vendors", "standing", "world" }) do ns.Loot[k] = ns.Loot[k] or {} end
ns.Loot.standing = next(ns.Loot.standing) and ns.Loot.standing or { [3] = "Unfriendly", [4] = "Neutral", [5] = "Friendly", [6] = "Honored", [7] = "Revered", [8] = "Exalted" }
ns.Recipes, ns.RecipeSources, ns.RecipeNames = ns.Recipes or {}, ns.RecipeSources or {}, ns.RecipeNames or {}
DB.Loot = ns.Loot
DB.Recipes = ns.Recipes
DB.RecipeSources = ns.RecipeSources
DB.Credit = "Data from ForeverDB.net (https://foreverdb.net)"

function DB:Toggle()
    if self.ToggleWindow then
        self:ToggleWindow()
    else
        Encore:Print("Encore-DB: the window did not load. Check for Lua errors.")
    end
end
