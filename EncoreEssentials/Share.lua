-- Encore Essentials: settings sharing. /encore export shows one text with the settings of every Encore module
-- (core, Encore-DB window options, Encore-PvP and Encore-Professions features, Encore-Stonks options); /encore import takes
-- such a text and applies it after a /reload. Window positions, learned data, price history and wishlists are not
-- included. The text is read by a small parser, never run as code. Before anything is saved it is checked against
-- the settings Encore knows (unknown keys dropped, numbers kept finite and in range, choices kept to their list), and
-- the window lists what the text would switch on, so the player sees that before pressing Apply again.
local _, ns = ...
local Encore = ns.Encore
local L = ns.L

local MAGIC = "ENC1"

---------------------------------------------------------------------------
-- Packing: T (table) ... E, S<len>:<bytes>, N<number>;, B1 / B0. Then base64, so chat and edit boxes keep it.
---------------------------------------------------------------------------
local function pack(v, out, depth)
    local t = type(v)
    if t == "table" then
        if depth > 12 then return end
        out[#out + 1] = "T"
        for k, x in pairs(v) do
            local kt, xt = type(k), type(x)
            if (kt == "string" or kt == "number") and (xt == "table" or xt == "string" or xt == "number" or xt == "boolean") then
                pack(k, out, depth + 1)
                pack(x, out, depth + 1)
            end
        end
        out[#out + 1] = "E"
    elseif t == "string" then
        out[#out + 1] = "S" .. #v .. ":" .. v
    elseif t == "number" then
        out[#out + 1] = "N" .. string.format("%.17g", v) .. ";"
    elseif t == "boolean" then
        out[#out + 1] = v and "B1" or "B0"
    end
end

local function unpackAt(s, i, depth)
    if depth > 14 then error("too deep") end
    local c = s:sub(i, i)
    if c == "T" then
        local t = {}
        i = i + 1
        while s:sub(i, i) ~= "E" do
            if i > #s then error("cut off") end
            local k, x
            k, i = unpackAt(s, i, depth + 1)
            x, i = unpackAt(s, i, depth + 1)
            if type(k) == "table" then error("bad key") end
            t[k] = x
        end
        return t, i + 1
    elseif c == "S" then
        local len, at = s:match("^(%d+):()", i + 1)
        if not len then error("bad string") end
        len = tonumber(len)
        if at + len - 1 > #s then error("cut off") end
        return s:sub(at, at + len - 1), at + len
    elseif c == "N" then
        local num, at = s:match("^([%-%d%.eE%+infa]+);()", i + 1)
        local n = tonumber(num or "")
        if not n then error("bad number") end
        return n, at
    elseif c == "B" then
        return s:sub(i + 1, i + 1) == "1", i + 2
    end
    error("unknown piece")
end

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local function encode(data)
    local out = {}
    for i = 1, #data, 3 do
        local a, b, c = data:byte(i, i + 2)
        local n = a * 65536 + (b or 0) * 256 + (c or 0)
        local chars = {}
        for j = 3, 0, -1 do
            local k = math.floor(n / 64 ^ j) % 64
            chars[#chars + 1] = B64:sub(k + 1, k + 1)
        end
        if not b then chars[3], chars[4] = "=", "=" elseif not c then chars[4] = "=" end
        out[#out + 1] = table.concat(chars)
    end
    return table.concat(out)
end

local function decode(text)
    text = text:gsub("[^%w%+/=]", "")
    local map = {}
    for i = 1, 64 do map[B64:sub(i, i)] = i - 1 end
    local out = {}
    for i = 1, #text, 4 do
        local q = text:sub(i, i + 3)
        local n, pad = 0, 0
        for j = 1, 4 do
            local ch = q:sub(j, j)
            if ch == "=" or ch == "" then pad = pad + 1; n = n * 64 else n = n * 64 + (map[ch] or 0) end
        end
        local a, b, c = math.floor(n / 65536) % 256, math.floor(n / 256) % 256, n % 256
        out[#out + 1] = string.char(a)
        if pad < 2 then out[#out + 1] = string.char(b) end
        if pad < 1 then out[#out + 1] = string.char(c) end
    end
    return table.concat(out)
end

---------------------------------------------------------------------------
-- What is shared
---------------------------------------------------------------------------
local function copy(t, skip)
    if type(t) ~= "table" then return nil end
    local c = {}
    for k, v in pairs(t) do
        if not (skip and skip[k]) then c[k] = type(v) == "table" and copy(v) or v end
    end
    return c
end

-- Places, sizes and learned data stay with each player.
local SKIP_CORE = { dbWindow = true }
local SKIP_DBWINDOW = { displays = true, displaysBuild = true, size = true, point = true, inst = true, boss = true, tab = true, recent = true }

-- Encore-Professions' feature settings (one-button fishing, Train all); Encore-QoL's EncoreQoLProfDB before 0.2.11.
local function profRoot()
    local db = _G.EncoreProfessionsDB
    return type(db) == "table" and type(db.engine) == "table" and db.engine or nil
end

local function collect()
    local s = {}
    local core = EncoreEssentialsDB and EncoreEssentialsDB.settings
    s.core = copy(core, SKIP_CORE)
    if s.core and s.core.minimap then s.core.minimap.point = nil end
    s.dbWindow = copy(core and core.dbWindow, SKIP_DBWINDOW)
    local prof = profRoot()
    s.prof = prof and copy(prof.features)
    s.pvp = EncorePvPDB and copy(EncorePvPDB.features)
    s.stonks = EncoreStonksDB and copy(EncoreStonksDB.settings)
    return s
end

function Encore:ExportSettings()
    local out = {}
    pack({ v = 1, from = Encore.version, settings = collect() }, out, 0)
    return MAGIC .. encode(table.concat(out))
end

-- Returns the settings table, or nil and why not.
function Encore:ReadSettingsText(text)
    text = strtrim(text or "")
    if text:sub(1, #MAGIC) ~= MAGIC then return nil, L.SHARE_BAD end
    local ok, t = pcall(function()
        local data = decode(text:sub(#MAGIC + 1))
        local v, i = unpackAt(data, 1, 0)
        if i <= #data then error("extra") end
        return v
    end)
    if not ok or type(t) ~= "table" or type(t.settings) ~= "table" then return nil, L.SHARE_BAD end
    return t.settings
end

---------------------------------------------------------------------------
-- Checking a text before it is applied. A key is accepted when Encore knows it: it is in the lists below, it is a
-- declared option of an Encore-PvP / Encore-Professions feature, or this player's own saved settings already hold it with
-- the same type. Numbers must be finite (no inf or nan) and are clamped where a range is known.
---------------------------------------------------------------------------
local MAX_STRING = 500
local B, N, S, T = "boolean", "number", "string", "table"

local function finite(n) return type(n) == "number" and n == n and n > -math.huge and n < math.huge end

local function enumOf(list)
    local set = {}
    for _, v in ipairs(list) do set[type(v) == "table" and v[1] or v] = true end
    return set
end

-- rule: a type name, or { type, min =, max =, enum = set, each = rule, fields = { key = rule } }
local function rulesOf(r) if type(r) == "string" then return { r } end return r end

local clean
-- Any value this player already has, checked by its own type (tables one level at a time, up to depth 6).
local function cleanLike(v, have, depth)
    if depth > 6 or type(v) ~= type(have) then return nil end
    if type(v) == "number" then return finite(v) and v or nil end
    if type(v) == "string" then return #v <= MAX_STRING and v or nil end
    if type(v) == "boolean" then return v end
    if type(v) == "table" then
        local out = {}
        for k, x in pairs(v) do
            if have[k] ~= nil then out[k] = cleanLike(x, have[k], depth + 1)
            elseif type(k) == "number" and type(x) ~= "table" and (type(x) ~= "number" or finite(x)) and (type(x) ~= "string" or #x <= MAX_STRING) then
                out[k] = x -- list entries (item IDs, names) of a list the player already keeps
            end
        end
        return out
    end
end

clean = function(v, rule, have, depth)
    rule = rulesOf(rule)
    if type(v) ~= rule[1] then return nil end
    if rule[1] == N then
        if not finite(v) then return nil end
        if rule.enum then return rule.enum[v] and v or nil end
        if rule.min and v < rule.min then v = rule.min end
        if rule.max and v > rule.max then v = rule.max end
        return v
    elseif rule[1] == S then
        if #v > MAX_STRING then return nil end
        if rule.enum and not rule.enum[v] then return nil end
        return v
    elseif rule[1] == T then
        if depth > 8 then return nil end
        local out = {}
        for k, x in pairs(v) do
            local sub = rule.fields and rule.fields[k] or rule.each
            local mine = type(have) == "table" and have[k] or nil
            if sub then out[k] = clean(x, sub, mine, depth + 1)
            elseif mine ~= nil then out[k] = cleanLike(x, mine, depth + 1) end
        end
        return out
    end
    return v
end

local function cleanSection(src, fields, have)
    if type(src) ~= "table" then return nil end
    return clean(src, { T, fields = fields }, have, 0)
end

local UNIT = { N, min = 0, max = 1 }
local COLOR = { T, fields = { UNIT, UNIT, UNIT, UNIT } }

local function coreFields()
    local looks = Encore.UI and Encore.UI.LOOKS or { "encore", "modern" }
    local widgets = { "look" }
    for _, k in ipairs(looks) do widgets[#widgets + 1] = k end
    return {
        showLoginMessage = B,
        look = { S, enum = enumOf(looks) },
        widgetLook = { S, enum = enumOf(widgets) },
        wishAlerts = B,
        wishAlertOff = { T, each = B },
        minimap = { T, fields = { hide = B, detached = B, locked = B, square = B, size = { N, min = 24, max = 72 } } },
    }
end

local DB_FIELDS = {
    highlight = { N, enum = { [1] = true, [2] = true, [3] = true } },
    iconSize = { S, enum = enumOf({ "small", "normal", "large" }) },
    randomOpen = { T, each = B },
    ahPrices = B, tooltipSources = B, splitBRS = B,
}

local STONKS_FIELDS = {
    keepDays = { N, enum = { [7] = true, [14] = true, [30] = true } },
    useAuctionator = B, dockAH = B, dealsTab = B, tooltip = B,
    sync = { T, fields = { mode = { S, enum = enumOf({ "share", "receive", "off" }) }, v = { N, min = 0, max = 100 }, muted = { T, each = B } } },
    deals = { T, fields = {
        mode = { S, enum = enumOf({ "vendor", "market" }) }, pct = { N, min = 0, max = 100 },
        avg = { N, enum = { [3] = true, [7] = true, [14] = true } }, minDays = B, greys = B, gear = B,
        minProfit = { N, min = 0, max = 1e9 },
    } },
}
-- Window places and open tabs stay with each player.
local SKIP_STONKS = { window = true, tab = true }

-- Rules for one Encore-PvP / Encore-Professions feature: "on" plus each declared option, with its range or choices.
local function featureFields(f)
    local fields = { on = B }
    for _, o in ipairs(f.options or {}) do
        if o.key then
            if o.kind == "check" then fields[o.key] = B
            elseif o.kind == "slider" then fields[o.key] = { N, min = tonumber(o.min), max = tonumber(o.max) }
            elseif o.kind == "choice" and type(o.choices) == "table" then
                local set = enumOf(o.choices)
                local kind = type(o.choices[1]) == "table" and type(o.choices[1][1]) or type(o.choices[1])
                fields[o.key] = { kind == N and N or S, enum = set }
            elseif o.kind == "color" then fields[o.key] = COLOR
            elseif o.kind == "edit" then fields[o.key] = S end
        end
    end
    for k, v in pairs(f.defaults or {}) do
        if fields[k] == nil and type(v) ~= "table" then fields[k] = type(v) end
    end
    -- Per-battleground copies (Encore-PvP) use the same rules.
    local per = {}
    for k, r in pairs(fields) do if k ~= "on" then per[k] = r end end
    fields.bg = { T, each = { T, fields = per } }
    return fields
end

-- The Professions and PvP feature tables in the text, checked. Features of modules that aren't loaded keep the
-- player's own settings (they can't be checked, so they aren't imported). Texts from before 0.2.11 may carry an
-- Encore-QoL part ("qol"); only its PvP features (exported there before 0.2.9.3) are read.
local function partOf(f) return f.tab == "professions" and "prof" or f.tab == "pvp" and "pvp" or nil end
local function cleanFeatures(src, root, part)
    local Q = _G.EncoreQoL
    if type(src) ~= "table" or not (Q and Q.features) or type(root) ~= "table" then return nil end
    local out = {}
    for id, f in pairs(Q.features) do
        if partOf(f) == part then
            local t = src[id]
            local mine = type(root.features) == "table" and root.features[id] or nil
            out[id] = type(t) == "table" and cleanSection(t, featureFields(f), mine) or {}
        end
    end
    return out
end

-- Returns the checked settings ready to save, and the list of things it would switch on.
function Encore:CheckSettings(s)
    local core = EncoreEssentialsDB and EncoreEssentialsDB.settings or {}
    local out = {}
    out.core = cleanSection(s.core, coreFields(), core)
    if out.core then out.core.dbWindow = nil end
    out.dbWindow = cleanSection(s.dbWindow, DB_FIELDS, core.dbWindow)
    local stonks = type(s.stonks) == "table" and copy(s.stonks, SKIP_STONKS) or nil
    out.stonks = type(EncoreStonksDB) == "table" and cleanSection(stonks, STONKS_FIELDS, EncoreStonksDB.settings) or nil
    out.prof = cleanFeatures(s.prof, profRoot(), "prof")
    -- Before 0.2.9.3 the PvP features were exported with Encore-QoL's.
    out.pvp = cleanFeatures(type(s.pvp) == "table" and s.pvp or s.qol, EncorePvPDB, "pvp")

    local turnsOn = {}
    local Q = _G.EncoreQoL
    for _, part in ipairs({ { out.prof, profRoot() }, { out.pvp, EncorePvPDB } }) do
        local new, root = part[1], part[2]
        for id, t in pairs(new or {}) do
            local before = type(root) == "table" and type(root.features) == "table" and root.features[id]
            if t.on == true and not (type(before) == "table" and before.on == true) then
                turnsOn[#turnsOn + 1] = Q.features[id].name or id
            end
        end
    end
    table.sort(turnsOn)
    local nowSync = type(EncoreStonksDB) == "table" and type(EncoreStonksDB.settings) == "table" and type(EncoreStonksDB.settings.sync) == "table" and EncoreStonksDB.settings.sync.mode
    if out.stonks and out.stonks.sync and out.stonks.sync.mode == "share" and nowSync ~= "share" then
        turnsOn[#turnsOn + 1] = L.SHARE_ON_SYNC
    end
    return out, turnsOn
end

local function merge(target, source)
    for k, v in pairs(source) do
        if type(v) == "table" then
            if type(target[k]) ~= "table" then target[k] = {} end
            merge(target[k], v)
        else
            target[k] = v
        end
    end
end

-- What the text would switch on, or nil and why not.
function Encore:PreviewSettings(text)
    local s, err = self:ReadSettingsText(text)
    if not s then return nil, err end
    local _, turnsOn = self:CheckSettings(s)
    return turnsOn
end

function Encore:ImportSettings(text)
    local raw, err = self:ReadSettingsText(text)
    if not raw then return false, err end
    local s = self:CheckSettings(raw)
    if s.core then merge(EncoreEssentialsDB.settings, s.core) end -- keeps your own minimap button position
    if s.dbWindow then
        if type(EncoreEssentialsDB.settings.dbWindow) ~= "table" then EncoreEssentialsDB.settings.dbWindow = {} end
        merge(EncoreEssentialsDB.settings.dbWindow, s.dbWindow)
    end
    for _, part in ipairs({ { s.prof, profRoot() }, { s.pvp, EncorePvPDB } }) do
        local new, root = part[1], part[2]
        if new and type(root) == "table" then
            if type(root.features) ~= "table" then root.features = {} end
            for id, t in pairs(new) do root.features[id] = t end
        end
    end
    if s.stonks then
        if type(EncoreStonksDB.settings) ~= "table" then EncoreStonksDB.settings = {} end
        merge(EncoreStonksDB.settings, s.stonks)
    end
    return true
end

---------------------------------------------------------------------------
-- Window: one text box; Export fills it, Import reads it
---------------------------------------------------------------------------
local win
local function window()
    if win then return win end
    local UI = Encore.UI
    win = UI.Window({ name = "EncoreEssentialsShare", title = L.SHARE_TITLE, width = 520, height = 320 })
    win.info = UI.Text(win.content, "GameFontHighlightSmall", "")
    win.info:SetPoint("TOPLEFT", 0, 0)
    win.info:SetPoint("RIGHT", 0, 0)
    win.info:SetWordWrap(true)
    local box = CreateFrame("Frame", nil, win.content)
    box:SetPoint("TOPLEFT", 0, -36)
    box:SetPoint("BOTTOMRIGHT", 0, 32)
    UI.Border(box, UI.COPPER, 0.35)
    win.scroll = UI.ScrollText(box, true)
    win.scroll:SetPoint("TOPLEFT", 6, -6)
    win.scroll:SetPoint("BOTTOMRIGHT", -26, 6)
    win.apply = UI.Button(win.content, L.SHARE_APPLY, function()
        local text = win.scroll.box:GetText()
        -- First press: show what the text switches on. Second press with the same text: apply it.
        if win.checked ~= text then
            local turnsOn, why = Encore:PreviewSettings(text)
            if not turnsOn then
                win.info:SetText(why)
                UI.Color(win.info, UI.RED)
                return
            end
            win.checked = text
            win.info:SetText(#turnsOn > 0 and L.SHARE_TURNS_ON:format(table.concat(turnsOn, ", ")) or L.SHARE_TURNS_ON_NONE)
            UI.Color(win.info, #turnsOn > 0 and UI.GOLD or UI.INK)
            win.apply:SetText(L.SHARE_APPLY_NOW)
            return
        end
        local ok, err = Encore:ImportSettings(text)
        if ok then
            win.info:SetText(L.SHARE_DONE)
            UI.Color(win.info, UI.GREEN)
            win.apply:Hide()
            win.reload:Show()
        else
            win.info:SetText(err)
            UI.Color(win.info, UI.RED)
        end
    end, 140)
    win.apply:SetPoint("BOTTOMLEFT", 0, 0)
    win.reload = UI.Button(win.content, L.SHARE_RELOAD, function() ReloadUI() end, 140)
    win.reload:SetPoint("BOTTOMLEFT", 0, 0)
    return win
end

function Encore:ShowExport()
    local w = window()
    w.title:SetText(L.SHARE_TITLE_EXPORT)
    w.info:SetText(L.SHARE_EXPORT_INFO)
    Encore.UI.Color(w.info, Encore.UI.INK)
    w.scroll:SetText(self:ExportSettings())
    w.apply:Hide()
    w.reload:Hide()
    w:Show()
    w.scroll.box:SetFocus()
    w.scroll.box:HighlightText()
end

function Encore:ShowImport()
    local w = window()
    w.title:SetText(L.SHARE_TITLE_IMPORT)
    w.info:SetText(L.SHARE_IMPORT_INFO)
    Encore.UI.Color(w.info, Encore.UI.INK)
    w.scroll:SetText("")
    w.checked = nil
    w.apply:SetText(L.SHARE_APPLY)
    w.apply:Show()
    w.reload:Hide()
    w:Show()
    w.scroll.box:SetFocus()
end
