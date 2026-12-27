-- Encore Essentials: "What's new" window, shown once on the first login after an update.
-- Keep each version to a few short lines a player can read in ten seconds; CHANGELOG.md has the details.
local _, ns = ...
local Encore = ns.Encore
local L = ns.L

-- Newest first. A version here is the tag without the leading v ("0.2.6.1-beta" is written "0.2.6.1").
-- A full release (three numbers) sums up its betas: players updating to it see only that entry.
local NOTES = {
    { version = "1.3.2", lines = {
        "Encore-PvP is removed. Delete the old EncoreEssentials_PvP folder if it is still there.",
    } },
    { version = "1.3.1", lines = {
        "Minimap fan: fixed a Lua error that repeated while a module's card was open.",
    } },
    { version = "1.3.0", lines = {
        "New module Encore-AtlasLoot: AtlasLoot's loot and recipes in an Encore window. Needs AtlasLoot Continued (/eal).",
        "A left-click on the minimap button fans out your modules, and the gear opens the Encore window, now a list.",
        "Encore-Professions: Cooking profits count Master Chef, the Selling guide filters by character level, and reagent amounts come from the game. Press Recalculate to update a saved route.",
        "Encore-Stonks: a button on the auction house opens the graph, which now starts closed. The Deals tab is removed; the Watchlist stays.",
        "Encore-PvP and Encore-Professions have their own Options pages. /encore opens the Encore window; /encore help lists the commands.",
    } },
    { version = "1.2.1", lines = {
        "Encore-Stonks: fixed \"constant table overflow\" on big realms; the price history is now saved packed.",
        "Encore-Stonks: a saved file that fails to load is no longer overwritten. Follow the chat warning to restore the .bak copy.",
    } },
    { version = "1.2.0", lines = {
        "Main release with the 1.1.2 beta.",
        "Encore-Loot is removed. Delete the old EncoreEssentials_Loot folder if it is still there.",
    } },
    { version = "1.1.1", lines = {
        "Encore-Farm: the clock only starts when you press Start, and a running clock comes back paused after a logout or reload.",
    } },
    { version = "1.1.0", lines = {
        "Main release with everything from the 1.0.1 beta below.",
        "Encore-Alts is removed; Syndicator and Journalator cover alts. Delete the old EncoreEssentials_Alts folder if it is still there.",
        "The Encore window shows its tiles in rows of three, and this What's new window scrolls.",
        "Encore-Professions: the fishing catch log fills in item names and icons the game had not loaded yet.",
    } },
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
    window = UI.Window({ name = "EncoreEssentialsWhatsNew", width = 460, height = 380 })
    -- the notes scroll inside the pane, above the checkbox hint and Got it button (kit scroll text)
    window.text = UI.ScrollText(window.content)
    window.text:SetPoint("TOPLEFT", 0, 0)
    window.text:SetPoint("BOTTOMRIGHT", -24, 40)
    window.text.box:SetFontObject(GameFontHighlight)
    window.text.box:SetSpacing(3)
    window.ok = UI.Button(window.well, L.WHATSNEW_OK, function() window:Hide() end, 100)
    window.ok:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -14, 14)
    window.hint = UI.Text(window.well, "GameFontDisableSmall", L.WHATSNEW_AGAIN)
    window.hint:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 16, 19)
end

-- The latest notes (the setup window's Ready step shows the newest entry)
function Encore:WhatsNewEntries()
    return entriesBetween(nil, self.version == "dev" and NOTES[1] and NOTES[1].version or self.version)
end

function Encore:ShowWhatsNew(entries)
    entries = entries or entriesBetween(nil, self.version == "dev" and NOTES[1] and NOTES[1].version or self.version)
    if not window then build() end
    window.title:SetText(L.WHATSNEW_TITLE:format(self.version))
    local out = {}
    if #entries == 0 then out[1] = "|cff9e9690" .. L.WHATSNEW_NONE .. "|r" end
    for _, e in ipairs(entries) do
        if #entries > 1 then out[#out + 1] = "|cffd9b078" .. e.version .. "|r" end
        for _, text in ipairs(e.lines) do out[#out + 1] = "|cffeb9339•|r " .. text .. "\n" end
    end
    window.text:SetText(table.concat(out, "\n"))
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
