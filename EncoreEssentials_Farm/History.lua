-- Encore-Farm: the Farm history window (Det, 2026-12-07: its own window, not part of the Stonks window). Every
-- Gold per hour session the player kept with Save and stop (Counter.lua), newest first, with when, where, who, how
-- long, Raw profit and Potential profit per hour and in total. All columns sort. Hover a session for its money and
-- best items; right-click to delete it. Clear history empties it, after a "are you sure" question.
local _, ns = ...
local U = ns.UI
local G = ns.G
local UI = _G.EncoreEssentials.UI

local floor = math.floor
local GetItemInfo = C_Item and C_Item.GetItemInfo or _G.GetItemInfo

local function duration(secs)
    secs = floor(secs or 0)
    local h, m = floor(secs / 3600), floor(secs / 60) % 60
    if h > 0 then return ("%dh %02dm"):format(h, m) end
    return ("%dm"):format(m)
end
local function perHour(v, secs) return (secs and secs >= 60) and v * 3600 / secs or 0 end

local function sortState()
    local g = G.Settings()
    if type(g.farmSort) ~= "table" or not g.farmSort.key then g.farmSort = { key = "at", desc = true } end
    return g.farmSort
end

local function columns(w)
    local cols = {
        { key = "at", head = "When", w = 74 },
        { key = "zone", head = "Where", w = 100 },
        { key = "secs", head = "Time", w = 52, right = true },
        { key = "rawH", head = "Raw /h", w = 70, right = true },
        { key = "fullH", head = "Potential /h", w = 78, right = true },
        { key = "full", head = "Potential", w = 74, right = true },
    }
    local fixed = 0
    for _, c in ipairs(cols) do if c.key ~= "zone" then fixed = fixed + c.w + 6 end end
    cols[2].w = math.max(90, w - fixed - 36)
    return cols
end

local function cellText(r, key)
    if key == "at" then return date("%d %b %H:%M", r.at), UI.DIM
    elseif key == "zone" then return r.zone .. (r.char and ("  |cff9a8a72" .. r.char .. "|r") or "")
    elseif key == "secs" then return duration(r.secs)
    elseif key == "rawH" then return UI.Coins(perHour(r.raw, r.secs), true)
    elseif key == "fullH" then return UI.Coins(perHour(r.full, r.secs), true), U.TEAL_SOFT
    elseif key == "full" then return UI.Coins(r.full, true)
    end
end
local function cellValue(r, key)
    if key == "rawH" then return perHour(r.raw, r.secs) end
    if key == "fullH" then return perHour(r.full, r.secs) end
    return r[key]
end

local function rowTooltip(r, tip)
    tip:SetText(r.zone, UI.GOLD[1], UI.GOLD[2], UI.GOLD[3])
    tip:AddLine(date("%d %b %Y, %H:%M", r.started or r.at) .. " to " .. date("%H:%M", r.at) .. (r.char and ("  ·  " .. r.char) or ""), UI.DIM[1], UI.DIM[2], UI.DIM[3])
    tip:AddLine(" ")
    local function line(a, b, c) tip:AddDoubleLine(a, b, UI.INK[1], UI.INK[2], UI.INK[3], (c or UI.INK)[1], (c or UI.INK)[2], (c or UI.INK)[3]) end
    line("Time", duration(r.secs))
    line("Money", UI.Coins(r.money))
    line("Raw profit", UI.Coins(r.raw) .. "  (" .. UI.Coins(perHour(r.raw, r.secs), true) .. " /h)")
    line("Potential profit", UI.Coins(r.full) .. "  (" .. UI.Coins(perHour(r.full, r.secs), true) .. " /h)", U.TEAL_SOFT)
    line("Items", tostring(r.items or 0))
    if type(r.top) == "table" and #r.top > 0 then
        tip:AddLine(" ")
        tip:AddLine("Best items", UI.GOLD[1], UI.GOLD[2], UI.GOLD[3])
        for _, it in ipairs(r.top) do
            local id = G.SplitKey(it.key)
            local name = (it.link and it.link:match("%[(.-)%]")) or (id and GetItemInfo(id)) or ("Item " .. tostring(id))
            line(it.qty .. " x " .. name, UI.Coins(it.value, true) .. (it.ah and " AH" or ""), it.ah and U.TEAL_SOFT or nil)
        end
    end
    tip:AddLine(" ")
    tip:AddLine("Prices as they were when the session was saved. Right-click to delete.", UI.DIM[1], UI.DIM[2], UI.DIM[3], true)
end

local win, tbl, tableWidth

local function build()
    local pane = win.content
    local w = floor((pane:GetWidth() or 0) + 0.5)
    if w < 50 or w == tableWidth then return end
    tableWidth = w
    if tbl then tbl:Hide() end
    tbl = UI.Table(pane, columns(w), {
        sort = sortState(), rowHeight = 20, tooltip = rowTooltip,
        onRowClick = function(r, button)
            if button ~= "RightButton" or not (MenuUtil and MenuUtil.CreateContextMenu) then return end
            MenuUtil.CreateContextMenu(pane, function(_, root)
                root:CreateTitle(r.zone .. ", " .. date("%d %b %H:%M", r.at))
                root:CreateButton("Delete this session", function()
                    for i, e in ipairs(G.FarmHistory()) do if e == r then G.DeleteFarm(i) break end end
                end)
            end)
        end,
    })
    tbl:SetAllPoints()
end

local function render()
    if not (win and win:IsShown()) then return end
    build()
    local rows, secs, full = {}, 0, 0
    for _, r in ipairs(G.FarmHistory()) do
        if type(r) == "table" then
            r.zone = r.zone or "?"
            rows[#rows + 1] = r
            secs, full = secs + (r.secs or 0), full + (r.full or 0)
        end
    end
    if tbl then tbl:SetRows(rows, cellText, cellValue) end
    win.empty:SetShown(#rows == 0)
    win.clear:SetEnabled(#rows > 0)
    win.sum:SetText(#rows > 0 and (("%d %s, %s farmed, %s /h Potential profit on average"):format(#rows,
        #rows == 1 and "session" or "sessions", duration(secs), UI.Coins(perHour(full, secs), true))) or "")
end

local function createWindow()
    local g = G.Settings()
    if type(g.historyWin) ~= "table" then g.historyWin = {} end
    win = UI.Window({
        name = "EncoreFarmHistory", title = "Farm history", icon = G.ICON, strata = "MEDIUM",
        width = 720, height = 420, minW = 560, minH = 260, saved = g.historyWin,
        onResized = function() render() end,
    })
    local h = win.header
    win.clear = UI.Button(h, "Clear history", function() StaticPopup_Show("ENCORE_FARM_CLEAR") end, 100)
    win.clear:SetPoint("RIGHT", 0, 0)
    UI.Tooltip(win.clear, "Clear history", "Deletes every saved session. You are asked first.")
    local open = UI.Button(h, "Gold per hour", function() G.Show() end, 100)
    open:SetPoint("RIGHT", win.clear, "LEFT", -4, 0)
    UI.Tooltip(open, "Gold per hour", "Opens the tracker. Its Save and stop button keeps a session here.")
    win.sum = UI.Text(h, "GameFontHighlightSmall", "", UI.DIM)
    win.sum:SetPoint("LEFT", 0, 0)
    win.sum:SetPoint("RIGHT", open, "LEFT", -8, 0)
    win.sum:SetJustifyH("LEFT")
    win.sum:SetWordWrap(false)
    win.empty = UI.Text(win.content, "GameFontHighlight", "No farm sessions saved yet.\n\nStart the Gold per hour tracker (/efarm or its minimap button) and press Save and stop when you are done: the session is kept here.", UI.DIM)
    win.empty:SetPoint("TOPLEFT", 30, -70)
    win.empty:SetPoint("TOPRIGHT", -30, -70)
    win.empty:SetJustifyH("CENTER")
    win.empty:SetSpacing(4)
    win.content:SetScript("OnSizeChanged", function() render() end)
    win:SetScript("OnShow", render)
end

StaticPopupDialogs.ENCORE_FARM_CLEAR = {
    text = "Clear Farm history? Every saved session is deleted.\n\nAre you sure?",
    -- No on the left, Yes on the right (Det); the right button is the "cancel" slot, so Yes only counts when clicked.
    button1 = NO, button2 = YES,
    OnCancel = function(_, _, reason) if reason == "clicked" then G.ClearFarm() end end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3, showAlert = true,
}

function G.ShowHistory()
    if not win then createWindow() end
    win:Show()
    render()
end
function G.ToggleHistory()
    if win and win:IsShown() then win:Hide() else G.ShowHistory() end
end
-- A session was saved or deleted (Counter.lua).
function G.OnHistory() render() end
