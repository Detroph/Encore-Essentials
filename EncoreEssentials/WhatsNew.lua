-- Encore Essentials: "What's new" window, shown once on the first login after an update.
-- Keep each version to a few short lines a player can read in ten seconds; CHANGELOG.md has the details.
local _, ns = ...
local Encore = ns.Encore
local L = ns.L

-- Newest first. A version here is the tag without the leading v ("0.2.6.1-beta" is written "0.2.6.1").
-- A full release (three numbers) sums up its betas: players updating to it see only that entry.
local NOTES = {
    { version = "1.0.1", lines = {
        "Encore-Reskin is its own module with its own window, icon and tile in the Encore window (/ereskin).",
        "Encore-Professions: the levelling route crafts reagents itself and keeps items from earlier steps for later ones when that is cheaper; click a step to see its reagents and trainer.",
        "Encore-Professions: route sell-backs use the lower of the last auction scan and the 7-day average, and a cogwheel opens the fishing settings.",
        "Encore-Loot shows your group's progress on each dungeon quest, read from Questie (group members need Questie too). Encore's own group quest sharing is removed.",
        "Encore-Farm: the icon is centred in its window.",
    } },
    { version = "1.0.0", lines = {
        "New module Encore-Loot replaces Encore-DB and the wishlist: a dungeon journal with each boss's loot and drop chances, the dungeon's quests, recipes by profession, sets and Search all (/encore loot).",
        "Encore-QoL is removed. One-button fishing and Train all move to Encore-Professions with your settings (/eprof fishing). Delete the old EncoreEssentials_QoL folder if it is still there.",
        "New module Encore-Farm: gold per hour while you farm, with a Farm history (/efarm).",
        "New module Encore-Reskin: Encore's look for Baganator, RestedXP, Layer-Swap, LFG Forever, Journalator and PallyPower. Every skin starts off (/ereskin).",
        "Encore-Stonks Deals is one list with filter cards, and a watchlist tells you when an item you want is under your price.",
        "The self-test is now /encore selftest.",
    } },
    { version = "0.2.10", lines = {
        "The Encore window closes when you open a module from it.",
        "The version in the Encore and Encore-QoL windows no longer shows a double v.",
    } },
    { version = "0.2.9", lines = {
        "New looks: Encore (default) and Soft, with new module icons and colours to match (/encore look). Blizzlike is gone and Modern is now Soft.",
        "The Encore window has a big tile for each module: click one to open it. The setup window (/encore setup) walks through Look, Modules and Ready.",
        "Encore-DB is laid out like AtlasLoot, with icon tabs down the side, a Search all tab, vendor and auction prices in item lists, and item sets by tier, then class.",
        "Encore-DB Wishlist: \"Tell me when\" turns each alert on or off on its own.",
        "Encore-QoL: a new window with Search all and an Overview, and roll counts on the Need, Greed and Pass buttons (hover for who rolled what).",
        "Encore-PvP works without Encore-QoL (/epvp). Enemy bars list every enemy in a fixed order, and the resurrection timer has three new styles.",
        "Encore-Stonks: plain 3, 7 and 14-day averages, an easier graph panel, Deals with one row per item, and no more \"script ran too long\" after login.",
        "Import settings now checks the text and shows what it would change before applying.",
    } },
    { version = "0.2.9.2", lines = {
        "Encore-DB is laid out like AtlasLoot: Dungeons & Raids, Crafting, Factions, PvP, Collections and Wishlist. World Epics and Rares are now in Collections.",
        "Encore-DB Collections: item sets by tier or source, then by class, with each piece's source, what you already have and the set bonuses. PvP sets are in Collections and the PvP tab.",
        "Encore-DB: one dungeon list by level, rare spawns below the bosses, and factions grouped into Classic, New in WoW Forever and Steamwheedle Cartel.",
        "Encore-PvP enemy bars: every enemy player in a fixed order (class, then name) in every battleground except Alterac Valley, and clicking a bar targets or focuses again.",
        "Encore-PvP resurrection timer: three new styles, Medallion, Cast bars and Dial, under Look > Style.",
        "New Look setting for every Encore window: Encore (default), Modern or Blizzlike (/encore look).",
        "Encore-QoL: mouseover action bars can rest at a chosen transparency instead of hiding fully.",
        "Encore-Stonks: fixed \"script ran too long\" shortly after login with a lot of price data.",
    } },
    { version = "0.2.9.1", lines = {
        "Encore-Stonks: the 3, 7 and 14-day averages are now the plain average of the daily lows over the last 3, 7 and 14 days.",
        "Encore-Stonks: the graph panel is easier to read, with the prices in labelled boxes and a legend for the trend.",
        "Encore-Professions: the on/off button is bigger and sits just under the profession window's close button.",
        "The Encore window has an Options button, and Shift-right-click on the minimap button opens the options.",
    } },
    { version = "0.2.8", lines = {
        "Encore-Professions' description now says what it does: levelling routes and your most profitable crafts.",
    } },
    { version = "0.2.7", lines = {
        "Fixed a Lua error from wishlist chat alerts (\"a secret string value\"): chat text the game hides from addons is now skipped.",
    } },
    { version = "0.2.6", lines = {
        "New module Encore-Professions: a levelling guide and a selling guide beside the profession window. The round Encore button in the window's title bar turns it on or off.",
        "The levelling guide plans the cheapest route from trainer and vendor recipes, counts what you can sell the crafted items back for, and shows where to train and where to farm.",
        "The selling guide shows what you can craft for a profit at the auction house or a vendor, and what other players buy for their Waylaid Crates and Craftsman's Writs.",
        "New module Encore-PvP: battleground timers, frames and enemy bars move out of Encore-QoL, plus a battleground history (/epvp history).",
        "Encore-DB reads quests and boss levels live from QuestieDB, which the CurseForge app installs with Encore. Quests now show their XP.",
        "Encore-Stonks: a Stonks tab in the auction house lists items under vendor price or under the market average, with a buy prompt.",
        "Wishlist: Alt-click an item in Encore-DB and Encore tells you when it drops, is rolled for or is at the auction house.",
        "Encore-DB: AH price and crafting profit columns; tooltips can show where an item drops (option).",
        "Encore-QoL: open all mail, restock at vendors, ready check buffs, and more UI scaling options.",
        "Every Encore window shares one look, and every price shows gold, silver and copper coins.",
        "Share your settings with /encore export and /encore import, and set key bindings for every window. /encore setup chooses which modules load.",
    } },
    { version = "0.2.6.1", lines = {
        "New module Encore-PvP: battleground timers and history.",
        "New module Encore-Professions: a levelling guide beside the profession window (the Encore button by the skill bar).",
        "Wishlist: Alt-click an item in Encore-DB; Encore tells you when it drops, is rolled for or is at the AH.",
        "Encore-DB: AH price and crafting profit columns; tooltips can show where items drop (option).",
        "Encore-QoL: open all mail, restock at vendors, ready check buffs.",
        "Encore-Stonks: a Stonks tab in the auction house lists items under vendor price or under the market average.",
        "Share your settings with /encore export and /encore import. Key bindings for every window.",
        "/encore setup: choose which Encore modules load.",
        "Beta versions test themselves at login and show any error in a window (/eqol selftest).",
    } },
}
Encore.WHATS_NEW = NOTES

local FIRST_VERSION = "0.2.5" -- the last version before this window existed; players coming from it see what's new

-- "0.2.6.1-beta" -> { 0, 2, 6, 1 }; a full "0.2.6" -> { 0, 2, 6, huge } so it sorts after its betas.
local function parse(v)
    local t = {}
    for n in tostring(v or ""):gsub("^v", ""):gmatch("%d+") do t[#t + 1] = tonumber(n) end
    if #t == 3 then t[4] = math.huge end
    for i = #t + 1, 4 do t[i] = 0 end
    return t
end

local function compare(a, b)
    local x, y = parse(a), parse(b)
    for i = 1, 4 do
        if x[i] ~= y[i] then return x[i] < y[i] and -1 or 1 end
    end
    return 0
end

local function isFull(v) return parse(v)[4] == math.huge end

-- Entries newer than `seen`, up to `current`. Updating to a full release shows only full-release entries.
local function entriesBetween(seen, current)
    local list = {}
    for _, e in ipairs(NOTES) do
        if compare(e.version, current) <= 0 and (not seen or compare(e.version, seen) > 0)
            and (not isFull(current) or isFull(e.version)) then
            list[#list + 1] = e
            if #list == 3 then break end
        end
    end
    return list
end

local window
local function build()
    local UI = Encore.UI
    window = UI.Window({ name = "EncoreEssentialsWhatsNew", width = 420, height = 200 })
    window.lines = {}
    window.ok = UI.Button(window.well, L.WHATSNEW_OK, function() window:Hide() end, 100)
    window.ok:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -14, 14)
    window.hint = UI.Text(window.well, "GameFontDisableSmall", L.WHATSNEW_AGAIN)
    window.hint:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 16, 19)
end

local function line(i)
    local fs = window.lines[i]
    if not fs then
        fs = Encore.UI.Text(window.content, "GameFontHighlight")
        fs:SetWidth(392)
        fs:SetSpacing(2)
        window.lines[i] = fs
    end
    fs:Show()
    return fs
end

-- The latest notes (the setup window's Ready step shows the newest entry)
function Encore:WhatsNewEntries()
    return entriesBetween(nil, self.version == "dev" and NOTES[1] and NOTES[1].version or self.version)
end

function Encore:ShowWhatsNew(entries)
    entries = entries or entriesBetween(nil, self.version == "dev" and NOTES[1] and NOTES[1].version or self.version)
    if not window then build() end
    for _, fs in ipairs(window.lines) do fs:Hide() end
    window.title:SetText(L.WHATSNEW_TITLE:format(self.version))
    local UI, n, y = Encore.UI, 0, 0
    if #entries == 0 then
        n = n + 1
        local fs = line(n)
        fs:SetText(L.WHATSNEW_NONE)
        UI.Color(fs, UI.DIM)
        fs:SetPoint("TOPLEFT", 0, 0)
        y = fs:GetStringHeight()
    end
    for _, e in ipairs(entries) do
        if #entries > 1 then
            n = n + 1
            local head = line(n)
            head:SetText(e.version)
            UI.Color(head, UI.COPPER)
            head:SetPoint("TOPLEFT", 0, -y)
            y = y + head:GetStringHeight() + 4
        end
        for _, text in ipairs(e.lines) do
            n = n + 1
            local fs = line(n)
            fs:SetText("|cffeb9339•|r " .. text)
            UI.Color(fs, UI.INK)
            fs:SetPoint("TOPLEFT", 0, -y)
            y = y + fs:GetStringHeight() + 6
        end
        y = y + 6
    end
    window:SetHeight(math.min(580, y + 60 + 46))
    window:Show()
end

-- First login after an update: show what changed since the version seen last, once.
-- The setup window (Setup.lua) takes this window's place twice: on a new install, and once on the first full
-- release from SETUP_FROM for players who already had Encore. It then shows these notes itself.
function Encore:CheckWhatsNew()
    local db = self.db
    local current = self.version
    if current == "dev" then return end
    local seen = db.seenVersion
    if not seen then
        if (db.stats.logins or 0) <= 1 then -- new install: no notes, but the setup window
            db.seenVersion = current
            if self.ShowSetup and not db.setupShown then
                db.setupShown = current
                self:ShowSetup()
            end
            return
        end
        seen = FIRST_VERSION
    end
    if compare(current, seen) <= 0 then return end
    db.seenVersion = current
    local entries = entriesBetween(seen, current)
    if self.ShowSetup and not db.setupShown and isFull(current) and compare(current, self.SETUP_FROM or current) >= 0 then
        db.setupShown = current
        self:ShowSetup(entries, true)
        return
    end
    if #entries > 0 then self:ShowWhatsNew(entries) end
end
