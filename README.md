# Encore Essentials

**Hourly auction price graphs with guild sharing, a profession levelling guide, quality of life and battleground tools, built for World of Warcraft: Forever.**

Encore Essentials is the addon suite of **Encore**, a Horde guild on the EU PvP realms. Six addons ship together:

| Folder | In-game name | What it does |
|---|---|---|
| `EncoreEssentials/` | Encore Essentials | Core: settings, the `/encore` command, the minimap crest button and the Encore Essentials window that opens the modules. Always loaded. |
| `EncoreEssentials_Stonks/` | Encore-Stonks | Auction price history by date, weekday and hour from Auctionator scans, shared with your guild. |
| `EncoreEssentials_QoL/` | Encore-QoL | Quality of life, interface, visual and combat options, and one-button fishing. Every feature starts off. |
| `EncoreEssentials_PvP/` | Encore-PvP | Battleground timers for Alterac Valley and Arathi Basin, a resurrection timer, enemy bars and battleground history. Works with or without Encore-QoL: `/epvp` opens its settings, on the PvP page of the Encore-QoL window when that is on. |
| `EncoreEssentials_Professions/` | Encore-Professions | A levelling guide beside the profession window: the cheapest or fastest route of trainer and vendor recipes with where to learn them, an Auctionator shopping list, and where to farm for Mining, Herbalism, Skinning and Fishing (`/eprof`). |

Open everything from the Encore crest on the minimap, the game's addon list button, or `/encore`.

## Highlights

### Encore-Stonks
- **Hourly price history.** Auctionator keeps one price per item per day; Stonks records every scan by the hour.
- **Trend, By weekday, By hour and Whole market** charts, with 3, 7 and 14-day moving averages and bars labelled with their % above or below normal.
- **Docks beside the auction house** and follows your selection in the Browse, Bids and Auctions tabs, the sell slot and Auctionator's Shopping and Selling tabs.
- **Auction-house-style browser** with categories and your Auctionator shopping lists.
- **Item tooltips** with the 3, 7 and 14-day averages.
- **Deals tab in the auction house:** listings under vendor price, or a chosen percentage under the market average, from an Auctionator full scan under 15 minutes old. Click one to buy it right there, one purchase per click, never above the limit.
- **Guild price sharing:** one claimed scan per hour, a login summary of what changed while you were away (AFK players send first), and *Share item* / *Share scan* chat links that guildmates import only after clicking and confirming. At most 400 bytes a second, nothing in combat or instances, only item, price, quantity and hour leave your client. See [`docs/stonks-guild-sharing.md`](docs/stonks-guild-sharing.md).

### Encore-QoL
- **Everything starts off.** Turn on only what you want, in one resizable window laid out like the game's Options: a tree of tabs and sections on the left (Quality of life, Interface, Visual & audio, Combat, PvP, Professions), a search box and an Overview.
- **Knows your other addons.** When Enhance QoL, Leatrix Plus, BetterFishing, KelaGraphics, ErrorMonster, MinimapButtonBag, Bartender4 and others already do something, its switch is locked and names that addon. Encore never changes their settings; turn it off there and Encore's unlocks.
- **Who rolled what:** counts on the Need, Greed and Pass buttons of each group loot roll; hover a button to see who picked it, their rolls, the winner and who is still choosing. After you pick, a copy of the roll stays in its place until the roll ends.
- **Action bars 1 to 6, pet and stance bars:** show always, never, in or out of combat, on mouseover or by your own rules (target, casting, group, fishing pole equipped, mounted...), with alpha and fade time. Button text: keybind, macro name, count and cooldown font, size, outline, colour and position.
- **Minimap and frames:** square minimap, button drawer, wheel zoom, movers for frames the game keeps fixed, class colours, chat and tooltip tidy-ups.
- **Visual & audio:** graphics sliders past the menu caps (ground clutter, view distance, particles, weather), cursor ring, mute sounds, max camera distance.
- **PvP:** Alterac Valley and Arathi Basin frames in four styles each, with win prediction, capture timers, generals' health and officers, and a tooltip on every icon and bar. Right-click to lock or scale, Preview outside a battleground, timers shared with your group and with Capping users. A resurrection timer for every battleground with a "Die now" warning, and enemy bars sorted by kill priority (left-click target, right-click focus, also in combat), each customizable per battleground.
- **One-button fishing:** one key casts and reels in, louder splash, auto loot, pole and lure, a fishing bar and a sortable catch log.

### Encore-Professions
- **A guide beside the profession window.** The round Encore button by the skill bar turns it on or off (remembered). While it is on, the guide opens with your professions: *Select a profession*, then that profession's route.
- **Only recipes you can buy.** Like What's Training?, the route uses trainer recipes and vendor patterns bought for gold. No drops, quests, reputation or Merchant's Favor; where nothing is left it says *No trainer or vendor recipe*.
- **Cheapest or Fewest crafts,** for every skill point: reagents at the last Auctionator scan (the Encore-Stonks 7-day average when a scan is far off), vendor reagents at the vendor's price, plus what learning the recipe costs. Skill-up chances from the recipe colours, with the Working Overtime Legacy talent (read from your tree, or set by hand).
- **Planned once.** The route stays as it is until you press *Recalculate*; it warns when it is over 3 days old or reagent prices moved more than 15%.
- **Where to learn:** the nearest trainer for each rank and recipe, the vendor of each pattern, the Expert books and the Artisan quests for First Aid, Cooking and Fishing, with a waypoint (TomTom when installed).
- **Auctionator shopping list** "Encore: <profession>" with what you still need for the next 3 steps, kept up to date.
- **Where to farm:** Mining and Herbalism get the best, 2nd and 3rd zone for the nodes that still give skill-ups (Show nodes turns on GatherLite's markers), Skinning the zones with the beasts you can skin and their levels, Fishing zones by level with what is caught there and a button to Encore-QoL's fishing settings.

### Minimap button
The Encore crest sits under the day and night indicator at the same size at any resolution or UI scale, and minimap button collectors (EnhanceQoL's button sink, MinimapButtonBag) leave it alone.

## Install

From CurseForge: install **Encore Essentials** with the CurseForge app, or download the zip and unzip it into your WoW Forever folder's `Interface\AddOns`, so that `Interface\AddOns\EncoreEssentials`, `EncoreEssentials_Stonks`, `EncoreEssentials_QoL`, `EncoreEssentials_PvP` and `EncoreEssentials_Professions` exist. Encore-Stonks needs [Auctionator](https://www.curseforge.com/wow/addons/auctionator) for scanning.

Encore Essentials is in English only. The core's text is in `EncoreEssentials/Locales/enUS.lua`; the modules' text is written in their own files.

## Commands

| Command | What it does |
|---|---|
| `/encore` | List the commands |
| `/encore stonks` | Open Encore-Stonks |
| `/encore qol` or `/eqol` | Open Encore-QoL (`/eqol check` checks your other addons again, `/eqol preview` or `/epvp preview` shows the battleground frames) |
| `/encore minimap` | Show or hide the minimap button |
| `/encore info` | Addon version, game build and saved-data details |
| `/encore reset` | Restore default settings |
| `/stonksync` | Guild price sharing: `share`, `receive`, `off`, `status`, `perf`, `lowend`, `mute`, `link` |

## Install for development (Windows)

Link the repository folders into the game instead of copying them, so every `git pull` updates the addon.

### Quick setup (PowerShell)

With [Git for Windows](https://git-scm.com/download/win) installed, run these two commands in PowerShell:

```powershell
git clone https://github.com/Detroph/Encore-Essentials.git C:\dev\Encore-Essentials
powershell -ExecutionPolicy Bypass -File C:\dev\Encore-Essentials\tools\setup-dev.ps1
```

The script finds your `_forever_` folder (or asks for it), creates `Interface\AddOns` if needed and links every addon folder. It never replaces an existing addon folder. Run it again any time; it also pulls the latest version.

### Manual setup

1. Clone the repository somewhere outside the game folder, for example `C:\dev`:
   ```bat
   cd C:\dev
   git clone https://github.com/Detroph/Encore-Essentials.git
   ```
2. Find your WoW Forever game folder: the one that contains both `Interface` and `WTF`. In the Battle.net app, select WoW Forever, open the gear menu next to Play and choose **Show in Explorer**.
3. Open **Command Prompt** (not PowerShell) and create one link per addon folder. Replace `<FOREVER>` with the folder from step 2:
   ```bat
   mklink /J "<FOREVER>\Interface\AddOns\EncoreEssentials" "C:\dev\Encore-Essentials\EncoreEssentials"
   mklink /J "<FOREVER>\Interface\AddOns\EncoreEssentials_Stonks" "C:\dev\Encore-Essentials\EncoreEssentials_Stonks"
   mklink /J "<FOREVER>\Interface\AddOns\EncoreEssentials_QoL" "C:\dev\Encore-Essentials\EncoreEssentials_QoL"
   mklink /J "<FOREVER>\Interface\AddOns\EncoreEssentials_PvP" "C:\dev\Encore-Essentials\EncoreEssentials_PvP"
   mklink /J "<FOREVER>\Interface\AddOns\EncoreEssentials_Professions" "C:\dev\Encore-Essentials\EncoreEssentials_Professions"
   ```
   If `Interface\AddOns` does not exist yet, create it first. Junctions (`/J`) need no administrator rights.
4. Start the game. On the character screen, open **AddOns** and check that *Encore Essentials* and its modules are listed and enabled.

### Check that it works

In game:

- `/encore` lists the commands.
- `/encore info` shows the addon version and the game's Interface number. If it reports a mismatch, change `## Interface:` in every `.toc` file to the number shown, then **fully restart the game** (`/reload` does not re-read `.toc` files).
- `/encore stonks` opens the Encore-Stonks browser.
- The Encore crest button sits on the minimap ring just below the day/night indicator, at the same size, and keeps that size at any resolution or UI scale. Left-click it to open the **Encore Essentials window** in the middle of the screen, which lists the modules. Right-click it for options: addon info, the login-message setting and *Hide minimap button*. `/encore minimap` shows or hides it. The game's addon list button on the minimap (Addon Compartment) also opens the window.
- Right-click the button and choose *Unlock button* to drag it anywhere on screen, or *Use large square button* for a larger rounded-square version. While it's unlocked, the square button has a resize knob at its bottom-right corner (up to 72 px, the width of two standard icons). Right-click again to *Lock button position*, switch between round and square, or *Reattach to minimap*. These settings are saved account-wide.
- The button is not a LibDBIcon button and is not attached to the minimap frame, so minimap button collectors (EnhanceQoL's button sink, MinimapButtonBag) do not pick it up.

After changing Lua files, `/reload` is enough. After changing `.toc` files, restart the game.

## Saved data

`EncoreEssentialsDB` (account-wide) is written to `<FOREVER>\WTF\Account\<ACCOUNT>\SavedVariables\EncoreEssentials.lua` when you log out or `/reload`. Changes since the last logout or reload are lost if the game crashes.

`EncoreStonksDB` (account-wide, `SavedVariables\EncoreEssentials_Stonks.lua`) holds Encore-Stonks' price samples per realm. See below.

## Encore-Stonks and Auctionator

Auctionator keeps **one price per item per day** (the day's lowest buyout, the highest "lowest buyout" and the most units seen) for **21 days** (its `price_history_days` setting), with no time of day. That is enough for a rough weekday chart but not for hours.

Encore-Stonks therefore hooks `Auctionator.Database:SetPrice`, which every Auctionator full scan and search goes through, and keeps its own copy: per item per hour, the lowest unit buyout and the most units on sale. Auctionator's data is read live and never copied. Hourly samples are kept for 7 days (14 or 30 in the cogwheel menu); older ones are folded into 31 running totals per item (7 weekdays, 24 hours, each a count and a sum of log(price / normal)), so the weekday and hour charts keep learning for months while the saved data stays bounded. For 7,000 items: about 0.6 MB of totals plus about 0.55 MB of hourly detail per daily full scan (1.2 MB at one scan a day, 2.3 MB at three). Auctionator's own daily history fills in days Stonks has no sample for (switchable in the cogwheel menu).

- **Statistics** (like Auctioneer's Stat-Simple, Stat-StdDev and Stat-Histogram, kept as running numbers rather than raw scans, about 50 bytes per item): 3, 7 and 14-day moving averages, median and middle-50% range from a price histogram in 4% steps, mean and standard deviation weighted towards the last month. Each day counts once with its lowest buyout; prices more than 5x off the 14-day average are ignored.
- **Two windows.** `/encore stonks` opens a browser laid out like the auction house: a name search on top, the auction house categories on the left (Weapons, Armor with Plate/Mail/Leather/Cloth, Containers, Consumables, Trade Goods, Ammo, Recipes, Quest Items, Miscellaneous; the game's own list once the auction house has been opened, item classes before that) followed by your Auctionator shopping lists, and the items with price history on the right (last price, 7-day average, trend). The graph opens in its own panel to the right, which says "Select an item or a shopping list to display historic data." until something is picked.
- **Follows your selection.** At the auction house the graph panel docks to its right and shows whatever item you select: in the auction house's Browse, Bids and Auctions tabs (and the sell slot), in Auctionator's Shopping and Selling tabs, or in the Stonks browser. Searching an Auctionator shopping list shows the whole list with each item's trend; click an item to see its graph. The panel closes with the auction house (cogwheel menu to turn docking off).
- **Item tooltips:** every item tooltip with Stonks prices (bags, auction house, chat links) shows the 3, 7 and 14-day averages and the last price's % against each (cogwheel menu to turn off).
- **Trend:** price line (teal: Stonks samples with the hour, copper: Auctionator's daily lows) with a gold 3, 7 or 14-day moving average (buttons under the graph), the normal price (median) and the units on sale.
- **By weekday / By hour:** the typical price at each weekday or hour on a gold axis, each bar labelled with its % above or below the item's normal price, averaged on a log scale so one odd listing can't skew a bar. Thin data is drawn fainter, and the tooltip gives the sample count.
- **Whole market:** every item's weekday and hour profile averaged, each item counted once: when is the auction house as a whole cheap or expensive.

Weekdays and hours use the computer's time zone. Only hours you actually scan in get data, so scanning at different times of day fills the hour chart in.

## Repository layout

```
EncoreEssentials/        core addon (TOC, Lua, Media/*.tga textures)
EncoreEssentials_Stonks/ Encore-Stonks module (auction price graphs, records Auctionator scans)
docs/                    guild sharing design notes and window mock-ups
assets/                  Encore crest and icons (SVG sources and PNG exports)
EncoreEssentials_Professions/ Encore-Professions module (levelling guide beside the profession window)
tools/                   data-extraction scripts for Encore-Professions (tools/data/Recipes.lua is its recipe source)
```

## Data sources

Encore-Professions' recipes, skill colours, reagents, trainer fees and recipe vendors are **Data from ForeverDB.net (https://foreverdb.net)**, filled in from [foreverchanges.pro](https://foreverchanges.pro) and checked against [Wowhead Forever](https://www.wowhead.com/forever). Its trainers, rank quests and zone levels are read in the game from the [QuestieDB](https://github.com/Questie/QuestieDB) addon by the Questie team (GPL-3.0), through its public API; nothing of QuestieDB is bundled. The data files keep ForeverDB's credit line, and [`EncoreEssentials_Professions/NOTICE.txt`](EncoreEssentials_Professions/NOTICE.txt) gives the terms and every other source. See [`tools/README.md`](tools/README.md) for how the data is built.

WoW Forever is its own game. No Vanilla server or emulator databases (CMaNGOS, VMaNGOS, AzerothCore, TrinityCore) are used, apart from what comes through QuestieDB, whose Forever data starts from Questie's Classic data with Forever corrections on top.

## License

Copyright (C) 2026 the Encore Essentials authors. Licensed under GPL-3.0: see [`LICENSE`](LICENSE). Encore-Professions reads data from the QuestieDB addon (GPL-3.0), and its data files carry ForeverDB.net's attribution term (GPL-3.0 section 7(b)): see [`EncoreEssentials_Professions/NOTICE.txt`](EncoreEssentials_Professions/NOTICE.txt). World of Warcraft and its content are trademarks and copyrights of Blizzard Entertainment.
