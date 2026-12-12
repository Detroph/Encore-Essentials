# Encore Essentials

## 1.2.1

Hotfix:

- Encore-Stonks: fixed "constant table overflow" when the game loads Stonks' saved data. Realms with very many items (around 68,000, mostly from guild sync) made the file too big for the game to read. Stonks now saves its price history in a packed form, so the file stays well under that limit.
- Encore-Stonks: if its saved file ever fails to load, Stonks no longer saves an empty history over it. It warns in chat to replace `EncoreEssentials_Stonks.lua` with `EncoreEssentials_Stonks.lua.bak` in your SavedVariables folder (with the game closed); `/stonks startfresh` starts a new history if you deleted the file on purpose.

## 1.2.0

Main release with everything from 1.1.2-beta:


- Encore-Loot is removed, with `/encore loot`, its key binding, its Encore window tile and Setup entry. Delete the old EncoreEssentials_Loot folder if it is still there.
- The quest rewards Encore noted for Encore-Loot are no longer recorded, and `/encore forgetquests` is gone.

## 1.1.1

Hotfix:

- Encore-Farm: the gold-per-hour clock no longer starts by itself; it only starts when you press Start. A running clock comes back paused after a logout or reload.

## 1.1.0

Main release with everything from 1.0.1-beta, plus:

- Encore-Alts is removed (Syndicator and Journalator cover alts). Delete the old EncoreEssentials_Alts folder if it is still there.
- The Encore window shows its module tiles in rows of three.
- What's new scrolls in the shared Encore scroll text, so long notes fit.
- Encore-Professions: the fishing catch log fills in item names and icons that the game had not loaded yet.

## 1.0.1-beta

- Encore-Reskin is its own module: its own window with a card per skin (what it does, on or off, waiting for a reload), a Reload UI button that lights up when a change waits, a tile in the Encore window, a row in the setup window and its own icon. `/ereskin` opens the window, `/ereskin options` the options page.
- Encore-Professions: a cogwheel in the guide's title bar while Fishing is open, and in the catch log window, opens the fishing settings (one-button fishing, key, lures, bar, catch log).
- Encore-Professions levelling route: it now weighs buying a reagent against crafting it with the same profession (Blasting Powder for Dynamite, Heavy Blasting Powder for bombs and so on), and keeps items made in earlier steps for later ones ("Keep N for ..."), so a route can say "make powder now, bombs later" where that is cheaper. The step shows "Craft first" lines, the Now card lists the sub-crafts and raw materials, and the Auctionator shopping list buys only what the route still needs. Saved routes are planned again once.
- Encore-Professions: items the route sells back on the auction house are priced at the lower of the last scan and the 7-day average.
- Encore-Professions: click a step in the route list to see it on the right, with its reagents and the trainer or vendor to learn it from (with a waypoint); Back to now, or a second click, returns.
- Encore-Loot dungeon quests show which group members have each quest and how far they are ("Group: Name 3/10, Name done" on the card, and a count in the status line), read from Questie when it is installed (group members need Questie too). Encore's own quest-list sharing in the group is removed. Quest cards also fill in XP, money and reward items the game showed you at the quest giver or in your quest log when Encore-Loot's data has none.
- Encore-Farm: the icon sits centred in the window portrait at the same size as the other Encore icons (Encore-Stonks as the guide), and the minimap button follows.

## 1.0.0

The first 1.0 release. In short: Encore-Loot replaces Encore-DB and the wishlist, Encore-QoL is removed (fishing and Train all live on in Encore-Professions), and two new modules arrive, Encore-Farm and Encore-Reskin. Encore-Stonks Deals is rebuilt with a watchlist. From now on a patch number (1.0.x) is a beta and a minor number (1.x.0) a main release.

- New module Encore-Reskin (`/ereskin`, Options > AddOns > Encore Essentials > Encore-Reskin): gives Baganator (with Syndicator), RestedXP Guides (an Encore theme to pick in RestedXP > Themes, old and new guide window), Layer-Swap, LFG Forever, Journalator and PallyPower (icon bar, status list or compact grid) Encore's look, following your Encore or Soft look. Every skin starts off and only installed addons are listed; a change takes effect after a reload. Encore never changes the other addons' saved settings.
- Encore-Stonks: the one-time launch-week rebuild of saved averages (since 0.2.2) is gone, as launch week has aged out of Auctionator's 21 days. The averages still leave out 4-11 Nov 2026.
- Encore-QoL is removed. One-button fishing and Train all move to Encore-Professions with your settings (`/eprof fishing`, catch log `/eprof log`, the fishing key binding is kept); Encore-PvP stays its own module. Everything else in Encore-QoL (roll counts, action bars, minimap, errands and the rest) is gone. If the old EncoreEssentials_QoL folder is still there it hands its settings over once, puts back the game settings it changed and turns itself off: delete the folder after that. The self-test is now `/encore selftest`.
- New module Encore-Farm (/efarm, its own minimap button, the Encore window or Options): a small, resizable Gold per hour tracker with a session clock (Start/Pause, Save and stop, Reset), Raw profit (looted money + vendoring everything) and Potential profit (the same, but items in the categories you pick count at an auction price) per hour and in total; hover either for what it counts. The loot list sits below, right or left of the numbers, as History (every loot, newest first) or Total (each item once); all columns sort. The cog sets which categories are auctioned, which rarities of bind on equip weapons and armour, the price source (Auctionator last scan, Encore-Stonks 7 or 14-day average, or the lower of scan and average) and the 5% auction cut. Quivers count with Containers and projectiles with Miscellaneous. Soulbound and grey items always count at vendor price. Vendors, mail, the auction house, trade and banks never count. Crafting counts: materials this session looted come off when you use them, and what you craft is added (History shows both); the clock can pause while you are away.
- Encore-Farm Farm history (its own window: /efarm history, the minimap button's menu or the Encore window): Save and stop keeps a session there (Reset never saves). Each shows when, where, who, how long, Raw and Potential profit per hour and Potential profit in total; all columns sort; hover for money and the best items, right-click to delete one, Clear history (asks first) deletes them all.
- Encore-Stonks Deals is one list: deals under vendor price and under the market average together, each item once with the reason it is a deal ("Vendor pays ...", "31% under 7-day avg ..."), sorted by gain. Four cards on top filter it and show the count and total: Every deal, Under vendor price, Under market price and Watchlist. Type buttons narrow it (Trade goods, Weapons and armour, Consumables, Recipes, Grey items), with a minimum gain, a highest price each, "Only what I can use" and a Hide list. The market percentage, average and 3+ days setting are behind Change.
- Right-click a deal for a menu: Buy, Watch this item, Hide from Deals, Show its graph, Link in chat.
- Encore-Stonks watchlist: items you want, each with your own price (a fixed price, or a percentage under the 7-day average). Alt-click an item in your bags or a chat link with the auction house closed, use a deal's right-click menu, or Add item on the Watchlist card. When Stonks sees one under your price (your scans and searches, or a guild member's hourly scan) you get a notice at the top of the screen with a sound and a chat line, once per item per hour. The Watchlist card shows your price, the lowest seen and where, and how many are listed under your price, with Buy all under your price. Watched items say so in their tooltip.
- Encore-Stonks window: a Watchlist page under All items in the list on the left (or /stonks watch). Every watched item with your price, the lowest seen, how far that is from yours, the 7-day average and when it was seen, under your price first; all columns sort. Hover for the times it was seen under your price, right-click to change or stop watching, Add item at the bottom. The graph draws your price as a dashed line and marks the times it went under it. The Stonks cog has the watchlist switches (guild scan alerts, sound, Alt-click).
- Watchlist "since you logged out": the guildmate who sends your login summary now also sends the lowest price they saw for each item since your last summary (only items under their 7-day average, a small addition to the summary). If a watched item went under your price while you were away, one chat line and a notice say which. Your list is never sent; older versions ignore the extra message.
- New module Encore-Loot replaces the Encore-DB window and the wishlist, which are removed. A dungeon journal: each dungeon's bosses in the order you meet them as portraits, with their loot and drop chances (Everything, Gear or Recipes; recipes show where they drop, no chance); the dungeon's quests for your side, white when not taken, yellow when in your quest log with your progress, green when done; a Crafting tab with your professions across the top, the game's own item categories on the left (Armor, Plate, Chest and so on) and every recipe coloured for your skill with where to learn it (trainer, boss drop, mob drop, reputation, vendor, quest); Factions, PvP and Collections tabs with item sets and the pieces you own; and Search all. /encore loot, a key binding and the first tile in the Encore window open it.
- Encore-Loot has its own database, built from UnifiedGameData and completed with drop chances, boss order and levels, set pieces and recipe sources from Encore-DB's data (tools/loot-db/build.py).
