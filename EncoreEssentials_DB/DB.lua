-- Encore-DB data: loot, quests, recipes, item sets and boss portraits for Encore Essentials (load on demand).
-- The old Encore-DB window was removed in December 2026; this folder keeps the data and its loaders (LootData.lua,
-- QuestData.lua, QuestieLive.lua) for Encore-Loot, which is built on them. Not in the release package until then.
-- Data from ForeverDB.net (https://foreverdb.net); see NOTICE.txt.
local _, ns = ...
local Encore = _G.EncoreEssentials
local DB = Encore:RegisterModule("DB", {})
ns.DB = DB
DB.Loot = ns.Loot
DB.Recipes = ns.Recipes
DB.RecipeSources = ns.RecipeSources
DB.Credit = "Data from ForeverDB.net (https://foreverdb.net)"
