-- Encore-Reskin: extra button layouts for PallyPower's buff bar, offered in PallyPower's own layout list while the
-- PallyPower skin is on (see PallyPower.lua).
--
-- PallyPower places its buttons from a layout table (PallyPower.Layouts[name]) in button units, measured from its
-- header: c[slot] = { x, y, p = { [n] = { x, y } } } for each class button and its pop-out player buttons (relative
-- to the class button), and ab / rf / rfd / au / aud1 / aud2 for the Auto button, the Righteous Fury / seal button
-- (with and without the Auto button) and the aura button (with both, one or none of those two shown). x grows to
-- the right and y grows upwards, one unit = one button width or height.
-- These layouts are built by the functions below (our own code), with a small gap between buttons so the Encore
-- edges don't run into each other.
local _, ns = ...
local R = ns.R

local SLOTS, PLAYERS = 11, 15 -- more than PallyPower uses on any client, so no slot is ever missing
local GX, GY = 0.04, 0.12     -- the gap between buttons: about 4 units on PallyPower's default 100 x 34 buttons
local SX, SY = 1 + GX, 1 + GY -- one button plus the gap

local function players(dx, dy)
    local p = {}
    for n = 1, PLAYERS do p[n] = { x = dx(n), y = dy(n) } end
    return p
end

-- Two columns: class buttons in pairs, row by row; the left column's players open to the left, the right column's
-- to the right. Auto and seal side by side above, the aura over the middle.
local function twoColumns()
    local c = {}
    for k = 1, SLOTS do
        local col, row = (k - 1) % 2, math.floor((k - 1) / 2)
        local side = col == 0 and -SX or SX
        c[k] = { x = col * SX, y = -row * SY, p = players(function() return side end, function(n) return -(n - 1) * SY end) }
    end
    return { c = c, ab = { x = 0, y = SY }, rf = { x = SX, y = SY }, rfd = { x = 0, y = SY },
        au = { x = SX / 2, y = 2 * SY }, aud1 = { x = SX, y = SY }, aud2 = { x = 0, y = SY } }
end

-- One row: Auto, seal and aura on the left, then the classes; players open upwards (bar at the bottom of the
-- screen) or downwards (bar at the top).
local function bar(up)
    local c = {}
    for k = 1, SLOTS do
        c[k] = { x = (2 + k) * SX + 0.15, y = 0,
            p = players(function() return 0 end, function(n) return up and n * SY or -n * SY end) }
    end
    return { c = c, ab = { x = 0, y = 0 }, rf = { x = SX, y = 0 }, rfd = { x = 0, y = 0 },
        au = { x = 2 * SX, y = 0 }, aud1 = { x = SX, y = 0 }, aud2 = { x = 0, y = 0 } }
end

-- One row with Auto, seal and aura in the middle and the classes taking turns right and left of them, so the bar
-- stays centred however many classes are in the group; players open upwards.
local function split()
    local c = {}
    for k = 1, SLOTS do
        local x
        if k % 2 == 1 then x = (2 + (k - 1) / 2) * SX + 0.15 else x = -(1 + k / 2) * SX - 0.15 end
        c[k] = { x = x, y = 0, p = players(function() return 0 end, function(n) return n * SY end) }
    end
    return { c = c, ab = { x = 0, y = 0 }, rf = { x = SX, y = 0 }, rfd = { x = 0, y = 0 },
        au = { x = -SX, y = 0 }, aud1 = { x = -SX, y = 0 }, aud2 = { x = 0, y = 0 } }
end

-- One column going down, players opening to the left, with Auto, seal and aura side by side on one row above it
-- (PallyPower's own columns stack those three on top of each other).
local function column()
    local c = {}
    for k = 1, SLOTS do
        c[k] = { x = 0, y = -(k - 1) * SY, p = players(function() return -SX end, function(n) return -(n - 1) * SY end) }
    end
    return { c = c, ab = { x = 0, y = SY }, rf = { x = -SX, y = SY }, rfd = { x = 0, y = SY },
        au = { x = -2 * SX, y = SY }, aud1 = { x = -SX, y = SY }, aud2 = { x = 0, y = SY } }
end

-- key -> { label, layout }, in the order PallyPower's list shows them
R.PALLY_LAYOUTS = {
    { key = "Encore: Column", label = "Encore: Column (one header row)", build = column },
    { key = "Encore: Two columns", label = "Encore: Two columns", build = twoColumns },
    { key = "Encore: Bottom bar", label = "Encore: Bar, players open up", build = function() return bar(true) end },
    { key = "Encore: Top bar", label = "Encore: Bar, players open down", build = function() return bar(false) end },
    { key = "Encore: Centred bar", label = "Encore: Centred bar", build = split },
}
