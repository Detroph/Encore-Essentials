# Encore Essentials data tools

Scripts that build Encore-Professions' data. Downloaded data is not stored in the repository; fetch it into a working folder first. (Encore-DB, the loot and quest database these tools also used to build, was removed in December 2026.)

## Refreshing the data (one command)

`tools/refresh.mjs` rebuilds the recipe source data, `tools/data/Recipes.lua`, in the agreed source order on your own computer, without a Claude session: ForeverDB first, then every recipe checked against Wowhead Forever (`tools/out/recipes-check.json`). Then run `tools/professions/build.py` (below) to write the addon's own files.

Setup, once: copy `tools/refresh.config.example.json` to `tools/refresh.config.json` (not in the repository).

```
node tools/refresh.mjs professions --download   # download the sources again, then rebuild and check
node tools/refresh.mjs professions              # from the cached downloads
```

## 1. Client tables (wago.tools)

Find the latest WoW Forever build in `https://wago.tools/api/builds` (product `wowf`) and download these tables as CSV into one folder, e.g. `wago/`:

```
https://wago.tools/db2/<Table>/csv?build=<build>
```

Tables: `SkillLine`, `SkillLineAbility`, `SpellName`, `SpellReagents`, `SpellEffect`, `ItemEffect`, `ItemXItemEffect`, `ItemSparse`, `UiMap`, `UiMapAssignment`, `Map`, `FactionTemplate`.

For the new/changed comparison, download `SkillLineAbility`, `SpellReagents` and `ItemSparse` for the latest `wow_classic_era` build into `era/`. Note that the Classic Era client also contains Season of Discovery data, so content Forever shares with SoD is not flagged as new.

## 2. Build a profession

```
python3 prof.py wago 171 > alchemy.json             # 171 = Alchemy skill line
python3 diff.py wago era alchemy.json               # marks new / changed vs Classic Era
python3 mockdata.py alchemy.json wago recipes.json  # sample data for the mock-up
```

WoW Forever is its own game, so no Vanilla server databases are used.

## 3. Recipe sources (Node 18+)

These tools fetch politely. They send one request per host every 1.2 s, cache every answer in `tools/cache/` (not in the repository), and stop after three failed requests in a row. A rerun fetches only what is not cached yet. Delete `tools/cache/<host>/` to refresh a source.

```
node tools/loot/foreverdb-files.mjs                   # ForeverDB.net addon data files (main source), checked against its manifest
node tools/loot/build-recipes.mjs                     # -> tools/data/Recipes.lua (lists recipe items with no source)
node tools/loot/fc-items.mjs                          # foreverchanges.pro: sources for those recipe items (fill-in)
node tools/loot/build-recipes.mjs                     # again, with the fill-in
node tools/loot/check-recipes.mjs --fetch             # check every recipe against Wowhead Forever -> tools/out/recipes-check.json
```

`foreverdb-files.mjs` downloads the data files listed in `https://foreverdb.net/downloads/addon-manifest.json`. It checks each file's SHA-256 and saves it under `tools/cache/foreverdb-files/<data version>/`. The builders read the newest version with `lua-table.mjs`, which parses the Lua tables as text and never runs them. The ForeverDB website and its `/api/` are not used.

Rules the builder applies:

- **ForeverDB comes first.** In `Items.lua`, recipe sources labelled Classic are dropped (there, `c` on an item means "changed in Forever"). Recipes with a speculation reason (`sp`) and skill levels that are Classic trainer data are dropped. Vendor lists without `fv` (not seen in Forever) are dropped.
- **Credit.** The generated file starts with ForeverDB's credit line, and `EncoreEssentials_Professions/NOTICE.txt` gives its terms: GPL-3.0 with the attribution "Data from ForeverDB.net (https://foreverdb.net)".
- **Report.** `tools/out/recipes-report.json` lists the recipe counts and the recipe items that have no Forever source.

`alchemy-forever-70959.json` is the Alchemy output for Forever build 1.60.1.70959.

## Checks

`python3 tools/check.py` (needs `luac5.1` or `pip install lupa`) compiles every Lua file as Lua 5.1, checks the .toc and .xml file lists and texture paths, and lists what the release zip would hold. GitHub runs it on every pull request, and the release workflow runs it before tagging.

## Encore-Professions data

`tools/professions/build.py` writes `EncoreEssentials_Professions/Data/Recipes.lua` and `Data/World.lua`. It reads every input as text and never runs it:

```
python3 tools/professions/build.py --wt <AddOns>/WhatsTraining \
    --gatherlite <AddOns>/GatherLite --skillup <AddOns>/SkillUpForever
python3 tools/professions/test_planner.py        # plans every profession outside the game (needs: pip install lupa)
```

- Recipes, colours, reagents, trainer fees and pattern vendors: `tools/data/Recipes.lua` (ForeverDB, section 3 above). Only trainer recipes and vendor patterns sold for gold without a stock limit are kept. Reputation, Merchant's Favor, recipes not in the client, transmutes and Mooncloth (cooldowns) are left out.
- Ranks (Journeyman, Expert, Artisan with their book or quest) and a few learn skills ForeverDB lacks: What's Training?'s `Crafting/Recipes/Camelot` (MIT).
- Not built here: trainers (by title, with the trainer flag), the rank books' vendors' and rank quests' givers' names and places, recipe vendors' places, and each zone's mob levels and skinnable beasts (by name). `EncoreEssentials_Professions/QuestieLive.lua` reads them in the game from the QuestieDB addon (its Forever data) and keeps the trainers and zones in `EncoreProfessionsDB` until QuestieDB updates.
- Herb and ore skill levels, node places and fish caught per zone: GatherLite (MIT). Vendor reagent prices: SkillUp Forever's `Data/Vendor.lua` (client buy prices).
