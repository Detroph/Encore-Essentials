# Encore Essentials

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

## 0.2.10

- The Encore window closes when you open a module from it (Open, Deals, History or a click on a module tile). The Encore-Professions guide switch keeps it open.
- The version in the Encore window and the Encore-QoL window no longer shows a double v ("vv0.2.9").

## 0.2.9

Full release of everything in the 0.2.9.1 and 0.2.9.2 betas below, plus the changes since, listed here. In short:

- New looks: Encore (default) and Soft, with new module icons and matching colours. The Blizzlike look is gone and Modern became Soft.
- The Encore window is redesigned with a big tile for each module, and the setup window walks through Look, Modules and Ready.
- Encore-DB is laid out like AtlasLoot, with icon tabs down the side, a Search all tab, prices in item lists and a "Tell me when" wishlist.
- Encore-QoL: a new window in the Encore-DB style with Search all and an Overview, and roll counts on the Need, Greed and Pass buttons.
- Encore-PvP works without Encore-QoL; enemy bars and three new resurrection timer styles.
- Encore-Stonks: plain 3, 7 and 14-day averages, Deals with one row per item, and no more "script ran too long" after login.

Changes since 0.2.9.2-beta:

- The Modern look is replaced by Soft: warm dark panels with rounded corners and thin edges, an upper-case title in the title bar and rounded buttons. Players who picked Modern get Soft. /encore look encore | soft.
- Every large Encore window (700 x 420 or more) carries the Encore mark, the corner medallion at 5%, in every look.
- The Encore window is redesigned: five module tiles side by side, each led by the module's icon at full size. Click a tile to open the module, hover for what it does and its slash command. Each tile shows what the module is doing now, its buttons (Encore-Stonks Deals, Encore-PvP History, the Encore-Professions guide switch, Turn on when it is off) and a cog for its options page. Encore Essentials is a bar under the tiles with the look and big Options, What's new and Setup buttons.
- New module icons (gold rim, wine red, slate teal) and Encore and Soft colours to match. In the Soft look the module icon sits in a round medallion over the top-left corner of the window; in the Encore look it is centred in the portrait ring.
- Encore-Stonks panel: in the Soft look the Graphs and History tabs no longer cover the title.
- Encore-DB, first part of its redesign: the tabs are square icon tabs down the left side of the window (hover for the name), and the bosses, skill brackets, standings and classes now open in place under the picked dungeon, profession, faction or set in the list on the left, with a small portrait for each boss. The middle column is gone, so the items get more room. The search box sits at the top of the list, the quality and slot filters over the items. The window opens at 1100 x 680.
- Encore-DB Search all: a new first tab with a magnifier. Typing in the search box opens it. The list on the left picks what to look in (Everything, Items, Recipes, with counts) and keeps your last six searches. Clicking an item shows it in a detail pane: how it binds, slot, type, required level, where it comes from, what a vendor pays and the 7-day auction average from Encore-Stonks, with buttons to show it in its tab, add it to your wishlist or link it in chat.
- Encore-DB item lists: a Price column shows what a vendor pays for the item, with the 7-day auction average from Encore-Stonks under it ("Bind on pickup" instead when it can't be sold there). With small item icons only the vendor price shows. Faction and PvP pages keep their Price column for what the item costs.
- Encore-DB Factions and PvP: a faction's standings are a row of buttons over its items (All standings, then each standing with its item count) instead of rows in the list.
- Encore-DB Wishlist: a "Tell me when" list under your wished items turns each alert on or off on its own: it drops near me, it comes up for a roll, someone links it in chat, it is on the auction house.
- Encore-QoL window redesigned in the Encore-DB style (1100 x 680, resizable): side tabs, then a tree of sections and features with a switch each; the picked feature shows what it does, its notes and its settings in cards. Search all finds features and single settings from every tab and changes them in place; Overview lists every feature with its status. Also new: action bars 7 and 8, and the cursor ring can show the global cooldown.
- Encore-QoL roll counts: Who rolled what's separate window is gone. Need, Greed and Pass get a small count badge on the game's own roll buttons, and hovering one lists who picked it with their roll and the winner. "Keep the roll in view after I pick" (on by default) keeps a copy of the roll frame with the counts until the winner is known.
- Encore-QoL: no more "blocked from an action only available to the Blizzard UI" when pressing Escape.
- Encore-Stonks Deals: an item listed at several prices, and random-suffix gear, share one row (quantity of all listings, cheapest buyout); click shows the listings, right-click buys them all. Librams, seals and writs that sell for copper no longer show gold averages.
- The setup window is redesigned in three steps: Look (Encore or Soft, and the battleground widgets' look), Modules (a switch per module, with what it needs and whether that is found) and Ready (your choices, what's new and where to find things).
- Encore-DB Collections: the Zul'Gurub, Ruins of Ahn'Qiraj and Temple of Ahn'Qiraj sets and 10 of the 15 Other sets show again. The check that hides Burning Crusade PvP sets read the item level as a required level and hid every set above item level 60; it now only applies to PvP sets.
- Encore-DB Collections: new Tier 0 group under Tier sets with the nine Dungeon Set 1 sets (Wildheart, Beaststalker, Magister's, Lightforge, Devout, Shadowcraft, The Elements, Dreadmist, Valor), all eight pieces each as Wowhead Forever lists them. They drop in Blackrock Depths, Lower and Upper Blackrock Spire, Scholomance and Stratholme. Tier 1 to 3 stay out until WoW Forever opens a raid.
- Encore-DB Collections: the Zul'Gurub and Ahn'Qiraj sets say they drop in that raid once WoW Forever opens it.
- Encore-DB data: every item now knows whether it binds when picked up (from Wowhead Forever), ready for the new item lists.
- Encore-QoL one-button fishing: the right-click cast is let go when combat starts and when it ends, so right-click is never left casting Fishing after a fight.
- Import settings checks the text first: only settings Encore knows are taken, numbers are kept in range, and pressing Check lists what the import would switch on before Apply changes anything.
- Encore-DB and Encore-Professions read QuestieDB through one shared reader in the core. When QuestieDB is missing or too old, the Encore window and the Encore-QoL self-test say which part is missing.
- Encore-Stonks: when the hook into Auctionator's scan fails, the Encore window and the self-test say so instead of recording nothing in silence.
- Encore-Stonks guild sharing no longer runs work every frame while idle, asks again after a busy spell drops messages, and only checks for scans while sharing is on. The minimap button no longer checks its position every frame.
- Smaller download: the Encore mark texture is 256 px instead of 512 px.
- The Blizzlike look is gone: Encore stays the default and Soft the alternative. A window or battleground widget set to Blizzlike opens in the Encore look.
- The Encore-DB, Encore-QoL and Encore-Stonks windows share one window frame with the same resize grip in the corner; their saved size and place are kept.
- Encore-PvP works without Encore-QoL. With Encore-QoL off, /epvp opens Encore-PvP's own settings window; with it on, the settings stay on the PvP page of the Encore-QoL window. Encore-PvP's settings and frame positions now live in its own saved data and are copied over once, so nothing needs setting again. Exported settings carry them in their own part; texts from older versions still import.
- /epvp preview shows the battleground frames, like /eqol preview.
- Encore Essentials is English-only; the README says so.

## 0.2.9.2-beta

- Encore-DB is laid out like AtlasLoot. The tabs are Dungeons & Raids, Crafting, Factions, PvP, Collections and Wishlist. Open World is gone as a tab: World Epics and World Rares are in Collections under World drops, by required level. A window saved on the old Open World tab opens there.
- Encore-DB Dungeons & Raids: one list of dungeons by level instead of three level bands. In each dungeon the bosses come first in kill order, then rare spawns, then trash.
- Encore-DB Crafting (was Professions): Professions, Gathering and Secondary, as in AtlasLoot.
- Encore-DB Factions (was Reputations): grouped into Classic factions, New in WoW Forever and Steamwheedle Cartel, with the other side's factions at the bottom. Battleground factions (The Defilers, League of Arathor, Darkspear Raiders, Theramore Expeditionary Force) only show under PvP now, where they were listed twice before.
- Encore-DB PvP: your side's battleground factions, then the honor rewards, then the other side's, and a PvP sets group.
- Encore-DB Collections: item sets are grouped by tier or source first (Raid sets: Zul'Gurub, Ruins and Temple of Ahn'Qiraj; PvP sets: Rare; Other sets: Crafted and Dropped), then by class, opening on your own class. A class shows its set pieces head to feet with where each comes from, a tick on pieces you have, "x of y collected", and the set bonuses from the item tooltip. The PvP tab's PvP sets open the same lists. Rogue poisons stay under Class skills; mounts, companions, tabards and legendaries are under Collectibles.
- Encore-DB: the rare PvP sets no longer list Burning Crusade sets above level 60.
- New Look setting for every Encore window (Options > AddOns > Encore Essentials > Look, or /encore look encore | modern | blizz), applied after a reload. Encore is today's copper frame and stays the default. Modern has flat dark panels with thin edges, the module icon in a title bar, flat buttons that light copper on hover, underlined tabs and Encore tooltips with a copper edge (title font: Barlow Semi Condensed, SIL Open Font License). Blizzlike uses the game's own grey frame with red buttons, grey insets and tabs, and no copper.

- Encore-PvP enemy bars: the list is fixed instead of reordering by kill priority. It shows every enemy player, sorted by class and then name, in Warsong Gulch and Arathi Basin, and stays hidden in Alterac Valley. The "Show at most" setting is gone. The best kill target (healers, the flag carrier, low health, in range) glows instead of moving to the top.
- Encore-PvP enemy bars: clicking a bar targets (left) or focuses (right) again. The buttons only listened for the mouse release while the game acts on the press by default, and while the bars were unlocked a drag cover lay over them; the drag handle now sits above the bars.
- Encore-PvP enemy bars: players stay on the list while the scoreboard loads or is filtered to one side, names with a surname or realm match the nameplates, and health that the game hides from addons no longer stops the bars updating.
- Encore-PvP: battlegrounds are also recognised by name, for clients that use other instance IDs.
- Encore-PvP resurrection timer: three new styles under Look > Style, each following the Look setting (Encore, Modern or Blizzlike) and settable per battleground. The graveyard you'd come back at leads; in Arathi Basin and Alterac Valley your side's other graveyards are listed under it, and one nobody has timed yet shows "?". In the last 3 seconds it turns red.
  - Medallion (default): the resurrection spell icon in a bevelled ring, lighting up clockwise as the wave comes, with the countdown on it and the graveyard's name on a plate underneath. The other graveyards get a small medallion each.
  - Cast bars: each graveyard is a bar that fills up toward its wave, with a spark at the edge and a tick every 10 seconds. Yours is the big bar.
  - Dial: thirty marks around a dark dial, one per second, going out as the wave comes. The other graveyards get a six-step bar.
  The round or square background choice is gone, and "Round timer instead of the list" in Warsong Gulch is now "Just the timer, without the panel".
- Encore-QoL action bars: bars shown on mouseover (and custom rules with mouse over) get an "Alpha when not moused over" slider. It defaults to 0, hidden as before; hide-anyway rules still hide fully.
- Encore-Stonks: fixed "script ran too long" about 20 seconds after login with a lot of price data. The login check of every item's saved summary now runs a few milliseconds per frame instead of all at once.

## 0.2.9.1

- The Encore window has an Options button (top right) that opens Options > AddOns > Encore Essentials, and Shift-right-click on the minimap button (round or large square) opens the same page. Plain right-click still opens the button's menu.
- Encore-Alts no longer appears anywhere: the Encore window, the setup window, the Encore-QoL self-test and the /encore help text leave it out, even when its folder is still in your AddOns. Its code stays in the repository.
- Encore-Stonks: the 3, 7 and 14-day averages are now the plain average of the daily low prices over the last 3, 7 and 14 days (an item with no price in that time has no average for it). Before, they were running averages that still carried every older day. The same rule draws the average line on the graph, and works for the tooltip, the browser, Deals, and the prices Encore-DB and Encore-Professions read from Stonks. Saved summaries are worked out again each day so the windows move with the date.
- Encore-Professions: the round Encore button that turns the guide on or off is larger (36 px) and sits just under the profession window's close button.
- Encore-Stonks: tooltips and button labels that still said "moving average" now say "average of the last 3, 7 or 14 days", matching the new averages.
- Encore-Stonks: the graph panel is easier to read: the prices sit in a strip of labelled boxes (Last seen, 3, 7 and 14-day average, Median) with larger numbers, the trend has a legend with a sample of each line and dot colour, and "Normal" now reads "Usual price".

## 0.2.8

- Encore-Professions' description in the setup window, the Encore window and the addon list says it shows levelling routes and your most profitable crafts.

## 0.2.7

- No more Lua error "attempt to index ... (a secret string value)" from the wishlist chat alerts: WoW Forever hides chat text from addons at times (in encounters, for example). The wishlist, Encore-Stonks chat links and the "No player named" check, Encore-QoL's invite keyword and Who rolled what, and Encore-PvP's battleground messages now skip those lines instead of reading them.

## 0.2.6

Full release of everything in the 0.2.6.1 beta and the changes since, listed below. In short:

- New module Encore-Professions: a levelling guide (cheapest or fewest-crafts route from trainer and vendor recipes, money back for crafted items, trainers, farm zones) and a selling guide (auction house and vendor profits, items other players buy for Waylaid Crates and Craftsman's Writs) beside the profession window.
- New module Encore-PvP: battleground timers, frames, enemy bars and the resurrection timer, plus battleground history.
- Encore-DB reads quests and boss levels live from QuestieDB (a CurseForge required dependency). AH and Profit columns, optional drop-source tooltips, wishlist.
- Encore-Stonks: Deals tab in the auction house.
- Encore-QoL: errands (open all mail, restock, ready check buffs) and more UI scaling.
- Setup window, What's new window, settings sharing, key bindings, one look for every window, coin icons for every price.

### Since 0.2.6.1

- Encore-Professions: the round Encore button sits in the profession window's title bar, beside the close button, above the window's own art, so it shows on every tab (the professions overview too). Before, the skill bar's art could cover it.
- Encore-Professions: the levelling guide's Net column and footer show what a step leaves you with: minus (red) while it costs money, plus (green) when the sales pay it back and more. The Cost and Net columns are wider so amounts fit.
- Encore-Stonks Deals: the deals kept for a /reload are saved as one packed line. Saved as a table per row, a large scan (20,000 deals) made the Encore-Stonks saved file too big for the game to load ("constant table overflow"), and all Stonks data failed to load.
- Encore-Stonks sharing: when the player we are sending prices to logs off, the server answers each message with "No player named '...' is currently playing." After the third such line for that player, Encore-Stonks stops: what is still queued for them is dropped and nothing more is sent to them for 10 minutes.
- Encore-Stonks Deals: items whose name the scan didn't carry show "Loading..." and fill in when the game sends the name, instead of a blank row.
- Encore-DB reads its dungeon quests and boss levels from the QuestieDB addon instead of a copy bundled with Encore, as QuestieDB's authors ask. You get QuestieDB's updates (new Forever quests, fixed quest givers and reputation) without an Encore update, and quests now show their XP. QuestieDB is a required dependency on CurseForge, so the CurseForge app installs it. Without it, Encore-DB's loot, recipes and vendors still work and the Quests rows say to install QuestieDB.
- Encore-Professions reads its trainers, the rank books' vendors and rank quests' givers, recipe vendors' places and each zone's mob and beast levels from the QuestieDB addon too (worked out once a few seconds after login, then kept until QuestieDB updates). Without QuestieDB the guide still plans routes but shows no trainer places and no skinning or fishing zones.
- Prices show as gold, silver and copper with the game's coin icons everywhere: Encore-Professions, Encore-Alts, Encore-DB's AH and Profit columns and wishlist alerts showed raw copper ("4499700c") because WoW Forever has no GetCoinTextureString.
- Encore-Professions: the levelling guide sits further right so it no longer covers the profession tabs on the side of the profession window, and is a little wider so costs fit.
- Encore-Professions: where to farm, fish or skin never suggests the other faction's zones, and your own side's zones (where nobody can attack you) come first at the same level. Where to fish lists your side's starting zones as one "Starting zones" entry and your capital cities as one "Cities" entry; hover them for the zones.
- Encore-Professions: each recipe in the profession window's list shows its skill-up chance and what one craft gains or loses ("77% · -7c"), in the recipe's colour. The chance is the guide's own (with Working Overtime); the profit is what the item is worth (auction price, else what a vendor pays) less its reagents. It stays off while SkillUp Forever is loaded, which shows its own. /eprof rows hides or shows it.
- Encore-Alts is no longer released: its code stays in the repository, but the download, the setup window, the Encore window and the key bindings leave it out.
- The Encore-Professions guide uses the shared Encore window: copper portrait frame with the Professions icon, copper-edged buttons (the chosen mode lit red), dark sections and the corner gem, like Encore-DB and Encore-Stonks. The settings share, What's new and Encore-QoL self-test windows get the same frame. Closing the guide turns it off. Every remaining Blizzard-style button (Encore-QoL settings, Open all at the mailbox, Encore-Stonks Deals and its buy prompt, Encore-DB Reset) is now the Encore button.
- One look for every Encore window, with Encore-DB as the reference: Encore-DB, Encore-Stonks, Encore-QoL (and its catch log), the Encore window and the setup window share one frame from the core kit, each with its own module icon in the portrait (Encore-DB and Encore-Stonks showed the Encore crest). Side lists in Encore-Stonks and Encore-QoL look like Encore-DB's (gold headings with the copper +/- box, gold bar on the selected entry); Encore-DB's Quality and Slot menus are the Encore dropdown Encore-QoL uses; Encore-QoL page titles use Encore-DB's heading font.
- Encore-Professions: the guide is wider (about a fifth) with larger text, and sits in the same dark pane on the copper frame as Encore-QoL and Encore-DB. Hovering a recipe in the guide shows where it is learned (the nearest trainer, or the recipe and its vendor for your side, or already known).
- Encore-QoL's settings list and pages sit in Encore-DB's dark panes, and Encore buttons are dark with a copper edge everywhere (red only for the picked tab or mode), as in Encore-DB and Encore-Stonks. Encore-PvP's battleground history, the settings share, What's new and the self-test windows hold their content in the same dark pane, and Battleground history shows the Encore-PvP icon.
- Encore-Professions: the guide has two tabs along the top, Levelling guide and Selling guide (the tab is remembered). The Selling guide is one list in four sections for the profession on show, from the recipes you know, with every material bought (vendor materials at the vendor, the rest at the auction house; Prices: Last scan from Auctionator or the Encore-Stonks 7-day average): Auction house (what sells there for more than its materials, after the 5% cut) and Vendor (what a vendor pays more for than its materials), open by default; Waylaid Crates and Craftsman's Writs (every item you can craft that other players buy for their own crates and writs, sold to them on the auction house: crafting cost against the price after the 5% cut, with how many a crate takes or which writ rank wants it), folded by default. Each section folds (remembered) and sorts on every column; click a row for its breakdown (materials, cut, profit, and the crates or writs (NPC and zone) players buy it for). Crate and writ data from Wowhead Forever (tools/professions/selling.py). The tab row is a new piece of the shared Encore UI kit (Encore.UI.Tabs).
- Encore-Professions: the guide is wider (760, from 400) and reaches a little below the profession window, as picked from the wider-guide mock-ups (design B). Levelling guide: the skill bar across the top, the route on the left (with each recipe's item icon and a Reagents each column), and on the right the route status with Recalculate, Working Overtime, what to make now with its reagents, and the next trip. Selling guide: the four sections on the left with item icons and more columns (auction house: 7-day trend; vendor: margin; crates: how many a crate takes; writs: the writ rank), and the clicked row's breakdown on the right (the first row until you click one) with Select recipe and Shopping list (Auctionator list "Encore: Selling" with the auction materials you don't have yet). The shared kit's sortable table can show an item icon in a column.
- Encore-Professions: the levelling route counts what you get back for the items you craft on the way. For each crafted item that is what a vendor pays, or its auction price after the 5% cut when players buy it for Waylaid Crates and it sells steadily (Encore-Stonks has seen it on 4 or more days and the last scan is at most 3 days old), whichever is more; other auction prices are not counted because those items might not sell. The route picks recipes on the cost after that money comes back. Each step has a Then column (Vendor or AH) and a Net column, the Now card says what to do with the items and what the step really costs, and the footer shows materials, money back and net to the end. Routes made before are planned again.
- Encore-Professions: the Selling guide has a row of totals along the top (best at the auction house, at a vendor, for Waylaid Crates and for Craftsman's Writs); click one to open its section on that row. Hovering a Waylaid Crates or Craftsman's Writs row lists the crates or writs players buy it for.

## 0.2.6.1

- Encore-QoL: Login UI scaling goes from 0.1 to 2 and can also save the scale into the game's own UI scale setting (put back when you turn it off). New: Minimap cluster size and Experience bar size (Interface > UI scaling).
- New module Encore-Professions: a levelling guide beside the profession window. The round Encore button by the skill bar turns it on or off (remembered for the account); while it is on, the guide opens with the profession window, says "Select a profession" until one is shown, then shows that profession's route. Crafting professions (First Aid and Cooking too) get a route of trainer recipes and vendor patterns bought for gold only (no drops, quests, reputation or Merchant's Favor, like What's Training?), Cheapest or Fewest crafts, with what to make now and its reagents (in your bags and bank, price each), the next trainer, pattern vendor, Expert book or Artisan quest with a waypoint, and every step in a sortable list. Prices: the last Auctionator scan, the Encore-Stonks 7-day average when a scan is more than half off it, vendor reagents at the vendor's price (learned at every merchant). Working Overtime (Legacy talent) is read from your tree and can be set by hand; it adds 4% per point to yellow and green chances. The route is planned once and changes only with Recalculate (or a new mode or Working Overtime setting); it warns when it is over 3 days old or reagent prices moved more than 15%. The Auctionator shopping list "Encore: <profession>" holds the auction reagents still missing for the next 3 steps. Mining and Herbalism show the best, 2nd and 3rd zone for the nodes that still give skill-ups, with Show nodes (turns on GatherLite's minimap and world map markers; greyed out with "Requires GatherLite" without it); Skinning the zones with skinnable beasts and their levels; Fishing zones by level with their catches, the Expert book and Artisan quest, and an Open Encore-QoL Fishing button. /eprof turns it on or off, /eprof recalc plans again. Data built by tools/professions/build.py from Encore-DB (ForeverDB), What's Training? (MIT), QuestieDB, GatherLite (MIT) and SkillUp Forever (GPL-3.0-or-later).
- Encore: setup window. It lists the Encore modules as tiles with a few lines on what each one does, and clicking a tile turns that module off or back on (for all characters, or only the one you play). Done closes it when nothing changed; Reload UI applies the change with one reload. It opens on the first login after installing Encore, and once on the first login after 0.2.6 for players who already have it, in place of What's new (the release notes show inside it). /encore setup and Options > AddOns > Encore Essentials > Choose modules open it again.
- Encore-PvP, Encore-Alts and Encore-Professions get their own Encore icons (shield, character cards, anvil) in the Encore window and the game's addon list.
- Encore-QoL: settings that change a game option for a moment (the fishing sound boost, auto loot while fishing) now remember the original value in saved variables and put it back at logout and on the next login. Before, a crash or /reload while fishing could leave music and ambience at 0.
- Encore-QoL: every game option Encore-QoL changes keeps its original value across sessions, so turning a feature off later still restores your own setting.
- Encore-QoL: battleground timers (Alterac Valley, Arathi Basin) now work on clients in other languages. The herald's lines are read by faction and by the order of events instead of English words; Arathi Basin's bases have German, French and Spanish names built in, and every client learns its own map labels. New command /eqol bgpoi lists the map labels and how they are matched.
- Encore: /encore reset restores default settings only. Noted quest rewards are kept; /encore forgetquests clears them.
- Encore: a short "What's new" window opens once on the first login after an update. /encore whatsnew shows it again.
- Encore-QoL: self-test. In beta versions it runs a few seconds after login and opens a window listing any Lua error, blocked action, addon that didn't load, mixed Encore versions, broken feature or setting; errors later in the session open it again. /eqol selftest runs it in any version. It only reads, never changes a setting.
- Encore-DB: opens on the dungeon you are in, and remembers the last dungeon and boss you looked at. Search waits until you stop typing. The empty World Events tab is gone until WoW Forever runs events.
- All Encore windows share one look: borders in Encore-DB and Encore-Stonks keep every edge visible at small UI scales, like Encore-QoL's. The Encore title font now lives in EncoreEssentials (saved font choices move with it).
- Tooltips on the minimap button and Encore-DB recipe icons follow the mouse; the "click to sort" tooltip on column headers is gone.
- The "Encore Essentials loaded" chat line is off for new installs. /encore help lists every module's commands.
- Encore-DB: item tooltips say where an item drops (boss and dungeon with the drop chance), who sells it, or that it is a world drop, up to three places. Off by default: turn on Show where items drop in Options > AddOns > Encore Essentials. Works once Encore-DB is loaded; Load Encore-DB at login (off) makes it work from the start.
- Encore-DB: new AH column in item lists with Encore-Stonks' 7-day average price, sortable like every column (Options > AddOns > Encore-DB to turn it off).
- Encore: the main window shows what each module is doing (Encore-Stonks recording or missing Auctionator, how many Encore-QoL features are on or have errors, whether Encore-DB is loaded). When a guild member has a newer full release, you get one chat line and the main window says so.
- Wishlist: Alt-click any item in Encore-DB to wish for it (a gold star marks it; new Wishlist tab lists them by where they drop, click one to go there). Encore tells you when a wished item comes up for a roll or is in loot (raid warning and sound), is linked in chat, or Encore-Stonks sees it at the auction house, and its tooltip says it is on your list. Options > AddOns > Encore Essentials > Wishlist alerts.
- Encore-DB: profession lists get a Profit column: the product's AH price (times how many one craft makes) minus its reagents at AH prices, from Encore-Stonks, when every price is known. Sortable.
- New module Encore-PvP: the battleground timers, Alterac Valley and Arathi Basin frames, enemy bars, resurrection timer and battleground helpers move out of Encore-QoL into their own addon folder (settings are kept, still on the PvP page of the Encore-QoL window; /epvp opens it). Turn the folder off if you don't play battlegrounds. New feature Battleground history: every finished battleground with result, time, killing blows, honorable kills, deaths and honor, win rate per battleground, all columns sortable (/epvp history). Games kept is a setting (25 to 1000, 300 by default), and Delete history clears it after asking.
- Encore-QoL: new Errands section. Open all mail (a button on the mailbox; skips cash on delivery, stops when bags are full, Shift-click for money only). Restock at vendors (item IDs and amounts you always carry, with a gold limit per visit). Ready check: my buffs (tells only you about a missing food buff, flask or battle elixir, or weapon enhancement).
- Encore: key bindings (Options > Keybindings > AddOns > Encore Essentials) for the main window, Encore-DB, Encore-Stonks, Encore-QoL, Encore-PvP, battleground history and the wishlist. /encore wishlist opens the wishlist.
- Encore: settings sharing. /encore export (or the button in Options) gives one text with your settings for every module; a guildmate pastes it in /encore import. Window places, price history, wishlists and learned data stay yours. The text is read, never run, so it is safe to paste.
- New module Encore-Alts (/ealts): a window with every character you log in on: level, gold (and the total), rested experience (growing while you are logged out), professions, profession cooldowns (transmute, Mooncloth, Salt Shaker), raid lockouts and when you last played them, every column sortable; hover a row for details, right-click to forget a character. Item tooltips show how many your other characters have in their bags and bank.
- Encore-DB: dungeon prep. In a group, players with Encore share which quests are in their quest log (quest IDs only), and a dungeon's quest list tags each quest with who in the group has it.
- The download no longer contains a 2.3 MB test file by mistake (it was 42% of the zip).
- Encore-Stonks: new Stonks tab in the auction house, after Auctionator's tabs. Two modes: listings under vendor price (profit each and for the lot, Buy all button), and listings under the market price with a slider from 5% to 90% under the 3, 7 or 14-day Stonks average (averages from the days before today, launch week left out; items with fewer than 3 days of prices hidden unless you untick that box). Uses only a full Auctionator scan under 15 minutes old; otherwise the list is empty and asks for a fresh scan, with a button that starts one. Clicking a row opens a buy prompt on the same tab: a fresh search of the item, then one purchase per click, only listings still under the limit (commodity prices are checked with the server before you confirm; listings that sold meanwhile are skipped). Every column sorts. Option: Deals tab in the auction house (Options > AddOns > Encore-Stonks).
- Encore-Stonks Deals: Full scan always starts Auctionator's full scan (or Auctionator says when the next is allowed); the listings are read straight from the game when the scan arrives; deals stay after a /reload while the scan is under 15 minutes old; the Under vendor price list has a minimum profit filter (silver and copper, total profit of the row).

## 0.2.5

Full release of everything in the 0.2.5.1 to 0.2.5.7 betas below. In short, for Encore-QoL:

- Who rolled what reads the game's loot history and the newer loot chat. It shows only while you hover a roll's Need or Greed button, with pick counts under those buttons, and closes 5 seconds after the roll ends.
- Sell junk is ported from Dejunk (MIT) and only ever sells grey items, with Safe sell (12 items per visit, all buy-back-able) on.
- Button drawer: LibDBIcon addon buttons only, on top of the drawer, opens on mouseover, movable and resizable, with the muted Encore star as its icon.
- Login UI scaling with Auto, Custom and pixel-perfect presets.
- Move more frames can move the group loot roll window.
- Warsong Gulch round timer matches the mock-up; borders keep every edge at small UI scales.

## 0.2.5.7

- Encore-QoL: Who rolled what puts a small number under the Need and Greed buttons of each loot roll: how many players picked it so far. Hover the button for who picked what.
- Encore-QoL: Who rolled what shows only while the mouse is on a roll's Need or Greed button, right beside that roll (new option "Only while hovering Need or Greed", on). Turn it off to get a window for every roll as before.
- Encore-QoL: Who rolled what closes 5 seconds after a roll is won or everyone passed (was 20). The "Stays after the roll ends" slider now goes from 1 to 60 seconds in steps of 1.

## 0.2.5.6

- Encore-QoL: Sell junk could sell a non-grey item (an uncommon bow was sold). It is now ported from Dejunk (MIT), a long-standing sell-junk addon, cut down to grey items only: it starts a moment after the vendor opens, sells one item at a time at your network latency, checks right before every sale that the slot still holds the same grey item (also by the item's own info) and that it isn't locked or refundable, scans the bags again in batches, and stops when the vendor closes or doesn't buy. New option Safe sell (on): at most 12 items per visit, so all of them can be bought back from the Buyback tab. The chat line counts what was really sold.

## 0.2.5.5

- Encore-QoL: Button drawer: the addon buttons are now the top layer, above the drawer's background and border, so they no longer look dark. The layer lock LibDBIcon puts on its buttons is now always lifted before moving them (on WoW Forever the check for it could miss, which kept them under the background). Buttons also stay fully visible in the drawer when an addon fades minimap buttons.

## 0.2.5.4

- Encore-QoL: the button drawer's icon is now the Encore star with a teal gem, in softer muted tones, on the Encore frame (gold rim, teal ring, red field). Same file name, so a /reload is not enough: restart the game after updating.

## 0.2.5.3

- Encore-QoL: Button drawer: the addon buttons really sit on top of the drawer now. LibDBIcon locks its buttons' drawing layer, which silently undid the earlier fix; the drawer unlocks it, moves the buttons above its background and locks it again (and puts them back as they were when the drawer is turned off).

## 0.2.5.2

- Encore-QoL: the button drawer has its own icon: a shaded leather drawstring bag with a teal gem clasp on a red disc with a gold rim, bold enough to read at small sizes. A new file, so the game needs a full restart (not /reload) after updating.
- Encore-QoL: Button drawer is no longer see-through when the minimap is faded, so its buttons show at full strength on top of the background.
- Encore-QoL: window and frame borders keep every edge at small UI scales (like 0.53 for 1440p), where some 1-pixel edges used to vanish.

## 0.2.5.1

- Encore-QoL: Who rolled what reads the roll lines of the newer loot chat, which start with a clickable loot-history link. Before, those lines were not recognised, so the window never opened. If a roll window was missed it is now started from the chat line itself.
- Encore-QoL: the Warsong Gulch round timer now looks like the mock-up: a thin gold ring inside the copper border. In game the gold filled the whole circle and hid the border.
- Encore-QoL: new Login UI scaling (Interface > UI scaling): sets the UI scale at every login, with Auto (768 / screen height), Custom, and pixel-perfect presets for 4K, 1440p and 1080p at 100% and 125%. Goes below the game's 0.64 slider floor.
- Encore-QoL: Button drawer: the addon buttons sit on top of the drawer again instead of under its background, and the drawer button on the minimap is bigger. It can now be resized (16 to 64) and dragged anywhere, with a lock option (right-click it to lock or unlock) and a reset. The drawer opens on mouseover and closes 0.3 seconds after the mouse leaves (can be turned off to open by click).
- Encore-QoL: Button drawer picks up addon buttons as soon as they're made at login, instead of up to 5 seconds later, and no longer re-checks the minimap on a timer: only when an addon loads and after each loading screen.
- Encore-QoL: Button drawer only takes standard addon minimap buttons (LibDBIcon, used by almost every addon). Map pins (innkeepers, mailboxes, Questie and HandyNotes pins) stay on the minimap.
- Encore-QoL: Move more frames can now move the group loot roll window (Need/Greed/Pass).
- Encore-QoL: Who rolled what reads the game's own loot history where the client has it: everyone's Need, Greed, Transmog or Pass, their roll, the winner, and who is still choosing come straight from the game instead of chat. Chat lines are still read as a fallback, and now also match when extra text surrounds them.
- Encore-QoL: Who rolled what windows sit in one tidy column beside the game's loot roll frames, each right above the last, instead of fixed spots that could cover the minimap. Dragged windows stay where you put them.
- Encore-QoL: `/eqol rolls` prints what Who rolled what last saw in loot chat, to help track down rolls it misses.

## 0.2.4

Full release of everything in the 0.2.4.1 to 0.2.4.7 betas below, plus:

- Encore-QoL: the Resurrection timer follows each graveyard's own clock. Every spirit healer brings the dead back every 30 seconds on its own beat, so one shared clock was wrong. The timer is now a list of your side's graveyards, each counting down to its next wave, with the one you'd come back at (the nearest your side holds) on top in gold and "Die now" in its last 3 seconds. Clocks are learned when you or a groupmate waits at a spirit healer and shared with the group by graveyard; a graveyard nobody has waited at yet shows "?". Assaulted bases drop off the list until they're held again.
- Encore-QoL: in Warsong Gulch you can keep a single round timer instead of the list (on by default), with a round or square background. The small bar and time box looks are gone.

## 0.2.4.7

- Encore-QoL: Enemy bars have a Health text setting: percent (76%, as before), the real value (4.2k), both (4.2k · 76%) or none. It can be set per battleground.

## 0.2.4.6

- Encore-QoL: Enemy bars show a power bar under each health bar: mana in blue, rage in red, energy in yellow. On by default, with a height setting (2 to 12 px), and both can be set per battleground. Like health, it fills in once the enemy has been your target, focus or mouseover or had a nameplate on screen; until then it shows faint in the class's usual colour, and in Alterac Valley it stays faint.

## 0.2.4.5

- Encore-QoL: Resurrection timer looks, after the first test in game. Both rings have a thicker copper border (3 px, round or square) and a thinner progress ring. The Time box is now a square: the seconds large in the middle, "Time to resurrect" on two rows underneath. No box or border changes size when the numbers change.

## 0.2.4.4

- Encore-QoL: new in PvP > Battleground timers: **Resurrection timer**. Counts down to the next spirit healer wave (every 30 seconds) in every battleground, while you're dead and while you're alive. In the last 3 seconds it turns red and a "Die now" box shows underneath, so you can die just in time to come straight back. Four looks: ring with a round background, ring with a square background, small bar, or a "Time to resurrect" box, plus a size slider. The timer is shared with your battleground group, so it runs before you've died once. Drag it while unlocked; right-click it to lock or unlock.
- Encore-QoL: new in PvP > Enemies: **Enemy bars**. Every enemy player as a class-coloured bar, best kill first (healers, the flag carrier and low health go up). Left-click targets, right-click focuses, also in combat; in combat the order holds and the new best target glows. Enemies out of nameplate range fade, and health shows everywhere except Alterac Valley. Class bars (optionally in columns of 10) or columns of five (1 to 8 columns per row), with bar height, bar width, font size, how many to show and a class icon in front of the bar.
- Encore-QoL: both have **Customize for each battleground** (separate looks for Warsong Gulch, Arathi Basin and Alterac Valley), a Preview button, Lock position and Reset position.

## 0.2.4.3

- Encore-QoL: the window is laid out like the game's Options window. On the left a tree: Overview, then each tab, which opens to show its sections. On the right the section's page: each feature has a bar with its switch, name and status, a line on what it does, then its settings as rows with the name on the left and the setting on the right, in groups (for an action bar: Shows, Custom rules, Hide anyway when, See-through and fade). Custom rules only show when Shows is set to Custom rules. Search lists every matching feature across all tabs.
- Encore-QoL: drag the bottom right corner to resize the window (720 x 440 up to 1600 x 1100). The size and position are kept.
- Encore-QoL: new in Quality of life > Loot and bags: Who rolled what. A small window next to each group loot roll lists who picked Need, Greed or Pass, what each one rolled, who won, and who is still choosing (class coloured, winner on top). It stays 20 seconds after the roll ends (5 to 120), can be dragged or closed, and shows the item's tooltip on hover. It reads the game's own loot chat lines, so it works in any client language.
- Encore-QoL: the Alterac Valley and Arathi Basin frames have tooltips. Hover a general, captain, marshal or warmaster for its side, health and when it was last seen, and a tower, bunker, graveyard, mine or base (icon or bar) for who holds it, who is assaulting it and the time left.
- Encore-QoL: fixes the Lua error "Widgets.lua:56: bad argument #1 to 'SetText'" when hovering a feature's On · Encore or Off badge.
- Encore-QoL: the window no longer says which addon a feature's idea came from. Credits stay in NOTICE and the README.
- Encore-QoL: battleground messages you send yourself are no longer read back as a groupmate's (WoW Forever's first name and surname are now joined when comparing).

## 0.2.4.2

- New module: **Encore-QoL** (folder `EncoreEssentials_QoL`). Open it from the Encore window, `/encore qol` or `/eqol`. Every feature starts off.
- Each feature checks whether another addon already does it (Enhance QoL, Leatrix Plus, BetterFishing, KelaGraphics, ErrorMonster, MinimapButtonBag, Bartender4, Dominos, ElvUI, SexyMap, Capping and more). If one does, its switch is locked and names that addon. Encore never changes another addon's settings. The Overview tab lists who runs what; `/eqol check` checks again.
- Quality of life: auto repair (guild bank first), sell junk with a keep list, auto quests, auto gossip, auto dismount, faster auto loot, easy delete, free bag slots, vendor price and IDs in tooltips, summons and resurrections, invites with a whisper keyword, blocks (duels, charters, strangers), bigger reading text, flight times. Shift skips any automation for one click.
- Interface: Action bar 1 to 6, pet and stance bars each with their own show rule (always, never, in or out of combat, mouseover or custom: target, dragging, group, casting, resting, low health; hide when a fishing pole is equipped, mounted, on a flight or in a vehicle), alpha in and out of combat, fade and linger time. Action bar text: keybind, macro name, count and cooldown numbers each with show, font (Marcellus SC included), size, outline, colour and position, keybinds hideable per bar; range tint; hide borders. Square minimap, button drawer, wheel zoom and tidy, movers for the durability doll, quest tracker, error text, zone text, capture bar, ghost button and buffs while Edit Mode is open, quest log levels, class coloured names, player and target frame hidden until mouseover, chat buttons and fade time, tooltip size and guild rank, hide error text, boss banners and raid group labels.
- Visual & audio: graphics sliders past the menu caps (ground clutter density and distance, view distance, foliage, detail fade, particles, weather) with a reset to game defaults, cursor ring with trail, mute sounds by file ID, whisper sound, max camera distance, no screen glow or low-health flash, keep audio synced, screenshot on level up.
- Combat: durability warning on ready checks and entering dungeons, interrupt and crowd control announce in party or raid (never in /say), hide chat, minimap or bags in combat.
- PvP: Alterac Valley frame (Compact list, Slim strip, Two sides, Timer bars) and Arathi Basin frame (Compact card, Score bar, Base list, Floating). AV shows the generals' health on top (enemy first), enemy captain and officers as icons, your own officers only when attacked, and tower, bunker and graveyard timers while something is being capped. AB shows the score, who wins and when, the five bases and their timers. Preview button to see them outside a battleground; right-click a frame to lock it or change its size, drag to move. Timers and health are shared with your battleground group, and Encore reads and answers Capping's messages. Release in battlegrounds, queue popup with time left, hide clutter in battlegrounds.
- Professions: one-button fishing (set the key in Options > Keybindings > Encore-QoL; none by default), optional double right-click, louder splash and auto loot while fishing, best pole and lure, lure warning, fishing bar, sortable catch log per zone. Train all at trainers with the total cost. Professions keeps its own saved table so it can become its own addon later.
- Encore-QoL is new and needs testing in game: battleground widgets, POI icons and officer NPC IDs on Forever, and bobber interaction for one-button fishing (uses the game's soft target Interact).

## 0.2.4.1

- Encore-Stonks: much lighter on memory. Opening the All items market view, the daily refresh of the item list's prices and item tooltips no longer build a table for every price of every item: market view about 640 MB of short-lived memory down to about 60 MB, the first login of each day about 390 MB down to about 10 MB (only items with new prices are worked out again). The item list's prices are no longer all kept in memory as tables (about 15 MB), and the browser's item list is let go when the window closes. Every average, chart and price is the same as before.
- Encore-Stonks: an hour seen twice for the same item (after a logout or /reload within that hour) is saved once, with the lowest price and most units, as within one session. Once, on the first login with this version, Stonks merges the doubled hours already saved (about a quarter of all saved samples) and saves its price summaries again in a smaller form. No hour of prices is dropped, launch week included.
- Encore-Stonks: an hourly guild scan and a login summary no longer arrive at the same time. A guildmate who just finished a scan waits to share it while someone's login summary is being sent (up to 5 minutes before the end of the hour, then it shares anyway), and a login summary request waits while an hourly scan is still coming in. Works best when everyone has this version; older versions behave as before.
- Encore-DB: Professions are sorted by what each recipe makes. Under All recipes, the middle list now has the recipe types (Weapons - Daggers, Axes, Maces, Swords ...; Armor - Head, Shoulder, Chest ...; Shields, Enhancements, Enchants by slot, Flasks, Elixirs, Potions, Transmutes, Explosives, Parts, Bags, Materials, Misc and more), then the item sets the profession makes, then the skill brackets as before. Weapons show one-handed and two-handed side by side, armour shows cloth, leather, mail and plate side by side, and potions show healing and mana apart from the rest. Each recipe still shows its skill-up levels in orange, yellow, green and grey.
- Encore-DB: Reputations: a faction's rewards are split into groups (Armor, Weapons, Recipes, Consumables ...) under headings you can close and open again, for every standing. A group you close stays closed when you look at another faction.
- Encore-DB: 45 more dungeon drops that AtlasLoot Continued lists and Wowhead Forever confirms. Trash loot in The Drowned City (10), Krol'dok Stronghold (9), Alcaz Prison (9), Shaper's Terrace (3), City of Dalaran (2) and Ruins of Lordaeron (2). Tor'Rel's three drops under Izha'Rel and Tor'Rel. Sothos and Jarien's Heirlooms under Jarien and Sothos. The Arena Spoils (Lefty's Brass Knuckle, Malgen's Long Bow, Shroud of Arcane Mastery) under the Ring of Law. Each drop is listed where Wowhead Forever shows it.
- Encore-DB: Guardians of Hyjal also shows the six blue rewards of its reputation quests as "Quest reward", with the quest's name: Work Well Done (Horn of Ve'han, Hermit's Pauldron, Wild Wristguards, Ring of Nature's Cycles, Ketharas' Linked Belt) and Return to Jereman (Jereman's Bauble).

## 0.2.3

- Encore-DB: Collections > Item sets are listed by class (Warrior, Paladin, Hunter, Rogue, Priest, Shaman, Mage, Warlock, Druid), each with its class icon, and every class shows all its sets: PvP, Zul'Gurub, Ruins and Temple of Ahn'Qiraj. Each set says where it comes from. Sets for no single class stay under Other sets. Dungeon and tier sets will slot in the same way when they are added.
- Encore-Stonks: Auctionator's Auction price line in item tooltips shows when that price was scanned, in brackets: "Auction  12g 30s (22 Nov 14:05)". The time comes from Encore-Stonks' own record of each scan. Prices from before Stonks saw them show the day only, from Auctionator's history. On by default; turn it off in Options > AddOns > Encore Essentials > Encore-Stonks ("Show scan time on Auctionator's price"). Auctionator's own tooltip is otherwise unchanged, and nothing is changed if Auctionator's tooltip can't be found.

## 0.2.2

- Encore-Stonks: WoW Forever's launch week (4 to 11 November 2026) is left out of every average: the 3, 7 and 14-day averages, the median and mean, the normal price, the weekday and hour bars, the saved summaries and what you send to the guild. The prices stay saved and still show on the trend; hovering one says it is left out.
- Encore-Stonks: once, on the first login with this version, Stonks redoes its saved statistics and summaries without that week. Nothing is deleted.
- Encore-Stonks: hovering a point on the graph shows the year too ("Tuesday 10 Nov 2026").

## 0.2.1

- Encore-Stonks: login summaries work. On WoW Forever the game gives the addon your first name and surname apart ("Berya", "Ebonlocke") while guild messages carry the whole name ("Berya Ebonlocke"), and Stonks only used the first name. So every offer meant for you was ignored, guildmates never started sending when you picked them, and your own guild messages came back to you as if from a guildmate. Stonks now uses the whole name. Both sides need this version: the player logging in and the guildmate who sends.
- Encore-Stonks: an item with incomplete averages no longer stops a login summary you are sending halfway.

## 0.2.0

- Encore-DB: the PvP tab has Warsong Gulch (Warsong Outriders, Silverwing Sentinels) and Alterac Valley (Frostwolf Clan, Stormpike Guard) rewards by standing, and the honor rewards: armor, Grand Marshal's and High Warlord's weapons, insignia and war mounts, each with its price.
- Encore-DB: reputation rewards that were missing (Argent Dawn, Cenarion Circle, Zandalar Tribe and others) are added to their faction, with the standing they need where Wowhead Forever shows one.
- Encore-DB: the Collections tab is open. Mounts, companions, tabards and legendaries, grouped by vendors, quests, drops and crafted, each with where it comes from. Item sets: PvP sets, Zul'Gurub, Ruins and Temple of Ahn'Qiraj and other sets, with their pieces. Search finds these items too.
- Encore-DB: rogue poisons are in the Collections tab under Class skills, by the level you learn them at the rogue trainer (not under Professions).
- Everything new comes from Wowhead Forever, and only items Wowhead Forever shows a source for in WoW Forever are listed. AtlasLoot Continued's lists were only used to know which items to look up. World events stay out until they run in WoW Forever.
- Encore-Stonks: the sync history has two big tabs, Received and Sent. Sent lists what you sent to the guild: your hourly scans (to Guild), login summaries you sent to a guildmate, and items or scans you shared by chat link, with the same filters, sortable columns and tooltips as Received.
- Encore-Stonks: the sync history shows how much data went in or out: cards for today, the last 7 days and the last 30 days, and a bar per day for the last 30 days (hover a bar for that day). Both lists have a Size column. Sizes are the addon messages as they go over the wire, in B, KB or MB.
- Encore-Stonks: Clear (Shift-click) empties only the tab you're on.

## 0.1.9

- Encore-Stonks: fixes the Lua error "Browser.lua:143: attempt to call a nil value" when opening the Stonks browser in 0.1.8. The category list asked for the item list before the function that builds it was set up.
- Encore-Stonks: guild sync work (receiving a sync, the login summary) uses its few milliseconds per frame as meant. Before, it paused after every step, so big syncs took longer than needed.

## 0.1.8

- Encore-Stonks: prices seen at the neutral auction houses (Booty Bay, Gadgetzan, Everlook) are no longer recorded, so they don't pull your faction's averages up. Auctionator still keeps its own daily prices from there.
- Encore-Stonks: the browser opens without freezing. Each item's last price, 7- and 14-day averages and days are kept as a small saved summary, so opening the list no longer works out every item's price history. Summaries that are out of date (new prices, a guild sync, a new day) still show and are refreshed in the background a few milliseconds per frame, then the list redraws; the full history is untouched. About 20 seconds after login every item is brought up to date in the background.
- Encore-Stonks: the built list is reused when you reopen the browser, until new prices come in or you change the search, category or sort.
- Encore-Stonks: only the rows on screen ask the game for item names and info (all items only while searching, sorting by name or showing a shopping list). Sample and Auctionator day counts are worked out when you hover an item. When item info arrives, only the visible rows redraw.
- Encore-DB: World Rares and World Epics no longer list enchanting materials (Small and Large Glimmering, Glowing and Brilliant Shards, Nexus Crystal). They come from disenchanting, not from mobs. The data tool leaves them out on every refresh.
- Encore-Stonks: a Request sync button at the bottom left of the sync history (also `/stonksync request`) asks the guild for your login summary again, like logging in: one guildmate whispers you the prices that changed since your last summary. Once an hour; the button shows the time left, and says so when nobody has newer prices.
- Encore-Stonks: the sync history shows every login summary attempt, also one where the guildmate offered but nothing arrived. Guildmates still on 0.1.4 or older answer the login request but can't send to names with a space, so the login summary now prefers guildmates on this version, waits a little longer when only an old version answered, and doesn't ask a guildmate who never delivered again that session.

## 0.1.7

- Encore-Stonks: the item list shows 100 items per page (was the first 500), with arrows at the bottom right to page through. Sorting by price, name or days orders the whole list. iLvl and Req sort only the page you're on, so the game no longer lags looking up item info for every item.
- Encore-DB: item lists with two to four items side by side fill down each column first, then the next column, so a sorted list reads top to bottom in column 1, then column 2 and on.

## 0.1.6

- Encore-Stonks: fixes the Lua error "Browser.lua:188: attempt to call a nil value" when opening the Stonks browser in 0.1.5. The new iLvl and Req columns called GetItemInfo, which WoW Forever only has as C_Item.GetItemInfo. Share links had the same slip when naming the item.

## 0.1.5

- Encore-DB: boss loot follows AtlasLoot Continued: each boss shows the drops AtlasLoot lists for it that Wowhead Forever confirms, plus confirmed drops from summoned bosses (Valthalak, Isalien, Mor Grayhoof, Kormok), the Drowned City and the Ring of Law. About 470 drops that AtlasLoot doesn't list under a boss are gone from it. Drop chances, bosses AtlasLoot doesn't cover, recipes, world drops, reputations, vendors and quests come from the same sources as before.
- Encore-Stonks: the item list has iLvl and Req columns (item level and required level) for weapons, armor, consumables, containers, gems, ammo, quivers and quest items. They hide in categories where they mean nothing, like Trade Goods or Recipes. Both sort on click; Req shows red above your level.
- Encore-Stonks: the Filter dropdown beside the Name search is gone. It threw Lua errors; sort by the new level columns instead.
- Encore-Stonks: guild sharing works with WoW Forever's two-part names ("Berya Ebonlocke"). The space in the name made every guildmate throw out the login summary offers and accepts as malformed, so nobody ever got a login summary and the sync history stayed empty. Share links from players with such names work again too.
- Encore-Stonks: the first login with this version switches guild sharing on for everyone, once. Turning it off or to receive only afterwards sticks.
- Encore-Stonks: `/stonksync who` asks the guild who runs Encore-Stonks, with their version, sharing setting and last scan. `/stonksync status` lists the guildmates heard from this session, and `/stonksync perf` says which messages were rejected and why.
- Encore Essentials is in the game's Options > AddOns tab, with an Encore-DB and an Encore-Stonks page. General: login message, Open Encore Essentials. Minimap button: show, detach, lock, square. Encore-DB: item icon size, highlighted items, random drops open, split Blackrock Spire, reset window. Encore-Stonks: days of hourly detail, Auctionator history, open beside the auction house, tooltip averages, guild sharing (share, receive only, off), low-end mode, guild sync history. Same settings as the right-click and cogwheel menus.
- `/encore options` opens it, and the minimap button's right-click menu has Options....

## 0.1.4

- Encore-Stonks: Share scan and Share item now really go to the chat you have open, like shift-clicking an item: into the open whisper, party, raid, guild, officer or channel box at the cursor, or the chat you last had open. In 0.1.3 they opened an empty guild box instead, because the game fills a newly opened chat box one frame later and wiped the link. Guild only when your last chat was say, yell or emote, or you have not opened a chat yet this session.

## 0.1.3-beta

- Encore-DB: quests show their rewards: items, reward choices, reputation, XP and money. Exact values come from what the game shows you at quest givers and in your quest log, with QuestieDB and Wowhead Forever filling the rest.
- Encore-Stonks: a Filter button beside the Name search, like the auction house: level range, Uncollected Only, Usable Only and rarity checkboxes. The red cross clears them. The category list uses the auction house colours.
- Encore-DB: items always show at least two side by side, three or four as the window is stretched. Columns that don't fit (level, type, slot) are left out; the item tooltip still has them.
- Encore-Stonks: the graph window has two tabs in its title bar, Graphs and History. History lists every guild sync you received: hourly guild scans, your login summary, and items or scans shared by chat link, with when, from whom, how many prices came in and how many were kept. Columns sort on click; click a shared item to see its graph. Also `/stonksync history`.
- Encore-Stonks: Share scan and Share item put the link into the chat you have open (whisper, party, raid, guild, officer or a channel) instead of always guild chat. With no chat open they use the chat Enter would open, and guild chat when that is say, yell or emote.

## 0.1.2-beta

- Module window: modules show as tiles from left to right, starting a new row after four.
- Encore-DB: data refresh (ForeverDB 2026-11-20, QuestieDB, foreverchanges.pro, Wowhead Forever): 28 instances, 2,926 items, 913 quests, 2,458 recipes.
- Encore-DB: bosses list only their own loot. Random and level-range drops come off the bosses; the rare and epic ones are under World Epics and World Rares.
- Encore-DB: white and grey items are left off boss and trash tables, except quest items and recipes.
- Credits: Wowhead Forever is now credited in NOTICE, README and the in-game credit tooltip.

## 0.1.1

- Minimap button: right-click to unlock and drag it anywhere on screen, lock it, or reattach it to the minimap.
- Minimap button: optional large square style with a resize knob (24 to 72 px).

## 0.1.0

First public release.

- Encore-DB: dungeon loot with drop rates and boss portraits, dungeon quests and quest chains, World Epics and World Rares by level, recipes for every profession, PvP and reputation vendors, Forever-change highlighting.
- Encore-Stonks: hourly auction price history from Auctionator scans with trend, weekday, hour and whole-market charts, docked beside the auction house, with guild price sharing.
