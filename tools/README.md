# Data tools

Scripts that build Encore-Professions' data. Downloaded data is not stored in the repository: it goes to `tools/cache/` and `tools/out/` (both ignored).

## Recipe data (Node 18+)

`EncoreEssentials_DB/Data/Recipes.lua` holds every profession's recipes and where their recipe items come from. It is the input of Encore-Professions' build (below) and is not released. The old Encore-DB window and its loot, quest and portrait data were removed in December 2026; they are in the git history.

```
node tools/loot/foreverdb-files.mjs        # ForeverDB.net addon data files, checked against its manifest
node tools/loot/build-recipes.mjs          # -> EncoreEssentials_DB/Data/Recipes.lua (lists recipe items with no source)
node tools/loot/fc-items.mjs               # foreverchanges.pro: sources for those recipe items (fill-in)
node tools/loot/build-recipes.mjs          # again, with the fill-in
node tools/loot/check-recipes.mjs --fetch  # check every recipe against Wowhead Forever -> tools/out/recipes-check.json
```

`--fetch` needs `wowhead-items.mjs`, which lives in the separate encore-data-tools project; copy it into `tools/loot/` first.

`foreverdb-files.mjs` downloads the files listed in `https://foreverdb.net/downloads/addon-manifest.json`, checks each file's SHA-256 and saves it under `tools/cache/foreverdb-files/<data version>/`. `lua-table.mjs` parses them as text and never runs them. The tools fetch politely: one request per host every 1.2 s, every answer cached, and they stop after three failed requests in a row.

Rules `build-recipes.mjs` applies:

- Recipes with a speculation reason (`sp`) and skill levels that are Classic trainer data are dropped.
- In `Items.lua`, recipe sources labelled Classic are dropped (there, `c` on an item means "changed in Forever"). Vendor lists without `fv` (not seen in Forever) are dropped.
- **Credit.** Recipes.lua starts with ForeverDB's credit line, and `EncoreEssentials_DB/NOTICE.txt` gives its terms: GPL-3.0 with the attribution "Data from ForeverDB.net (https://foreverdb.net)".

## Checks

`python3 tools/check.py` (needs `luac5.1` or `pip install lupa`, and luacheck) compiles every Lua file as Lua 5.1, checks the .toc and .xml file lists and texture paths, and lists what the release zip would hold. GitHub runs it on every pull request, and the release workflow runs it before tagging.

## Encore-Professions data

`tools/professions/build.py` writes `EncoreEssentials_Professions/Data/Recipes.lua` and `Data/World.lua`. It reads every input as text and never runs it:

```
python3 tools/professions/build.py --wt <AddOns>/WhatsTraining \
    --gatherlite <AddOns>/GatherLite --skillup <AddOns>/SkillUpForever
python3 tools/professions/test_planner.py        # plans every profession outside the game (needs: pip install lupa)
```

- Recipes, colours, reagents, trainer fees and pattern vendors: Encore-DB's `Data/Recipes.lua` (ForeverDB). Only trainer recipes and vendor patterns sold for gold without a stock limit are kept. Reputation, Merchant's Favor, recipes not in the client, transmutes and Mooncloth (cooldowns) are left out.
- Ranks (Journeyman, Expert, Artisan with their book or quest) and a few learn skills ForeverDB lacks: What's Training?'s `Crafting/Recipes/Camelot` (MIT).
- Not built here: trainers (by title, with the trainer flag), the rank books' vendors' and rank quests' givers' names and places, recipe vendors' places, and each zone's mob levels and skinnable beasts (by name). `EncoreEssentials_Professions/QuestieLive.lua` reads them in the game from the QuestieDB addon (its Forever data) and keeps the trainers and zones in `EncoreProfessionsDB` until QuestieDB updates.
- Herb and ore skill levels, node places and fish caught per zone: GatherLite (MIT). Vendor reagent prices: SkillUp Forever's `Data/Vendor.lua` (client buy prices).

## Encore-Stonks' materials

`python3 tools/professions/crafts.py` writes `EncoreEssentials_Stonks/Data/Crafts.lua`: every crafted item with its recipe's reagents, from Encore-DB's `Data/Recipes.lua`, with today's amounts from foreverchanges.pro and the vendor prices from Encore-Professions' data. After a hotfix changes recipes, run it with `--refresh` to download those pages again. `python3 tools/professions/test_crafts.py` checks the costs worked out from it.
