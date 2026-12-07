-- Encore-Stonks: the Farm history page of the Stonks window (Det, 2026-12-07). Picked from the tree on the left
-- (under Watchlist), it takes the item list's place: every saved Gold per hour session (Gph.lua), newest first, with
-- when, where, who, how long, Raw profit and Potential profit per hour and in total. All columns sort. Hover a
-- session for its money and best items; right-click to delete it. Sessions are saved when you reset the tracker
-- (option) or with Save current session at the bottom.
local _, ns = ...
local Stonks = ns.Stonks
local U = ns.UI
local G = Stonks.Gph
local UI = _G.EncoreEssentials.UI
local View = {}
ns.FarmView = View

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

function View.Create(frame)
    local pane = U.well(frame)
    local tableWidth, tbl
    local empty = pane:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    empty:SetPoint("TOPLEFT", 30, -70)
    empty:SetPoint("TOPRIGHT", -30, -70)
    empty:SetJustifyH("CENTER")
    empty:SetSpacing(4)
    U.setColor(empty, U.DIM)
    empty:SetText("No farm sessions saved yet.\n\nStart the Gold per hour tracker (/stonks gold or its minimap button). When you reset it, the session is saved here; or use Save current session below.")

    local function build()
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
        tbl:SetPoint("TOPLEFT", 6, -6)
        tbl:SetPoint("BOTTOMRIGHT", -4, 4)
    end

    -- Footer, where the item list has its credit line and page arrows
    local footer = CreateFrame("Frame", nil, frame)
    footer:SetPoint("BOTTOMLEFT", 12, 3)
    footer:SetPoint("BOTTOMRIGHT", -14, 3)
    footer:SetHeight(24)
    local save = UI.Button(footer, "Save current session", function()
        if not G.SaveSession() then print("|cffd9a066Encore-Stonks|r: the Gold per hour session is empty, nothing to save.") end
    end, 150)
    save:SetPoint("LEFT", 4, 0)
    UI.Tooltip(save, "Save current session", "Adds the running Gold per hour session to Farm history as it is now. The session keeps going.")
    local open = UI.Button(footer, "Open Gold per hour", function() G.Show() end, 140)
    open:SetPoint("LEFT", save, "RIGHT", 6, 0)
    local sum = footer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sum:SetPoint("LEFT", open, "RIGHT", 10, 0)
    sum:SetPoint("RIGHT", -4, 0)
    sum:SetJustifyH("LEFT")
    sum:SetWordWrap(false)
    U.setColor(sum, U.DIM)
    pane.footer = footer

    -- Returns the text for the window's count line.
    function pane:Render(search)
        build()
        local rows = {}
        local needle = search and search ~= "" and search:lower() or nil
        local secs, full = 0, 0
        for _, r in ipairs(G.FarmHistory()) do
            if type(r) == "table" and (not needle or (tostring(r.zone or ""):lower():find(needle, 1, true))) then
                r.zone = r.zone or "?"
                rows[#rows + 1] = r
                secs, full = secs + (r.secs or 0), full + (r.full or 0)
            end
        end
        if tbl then tbl:SetRows(rows, cellText, cellValue) end
        empty:SetShown(#G.FarmHistory() == 0)
        sum:SetText(#rows > 0 and (("%d sessions, %s farmed, %s /h Potential profit on average"):format(#rows, duration(secs),
            UI.Coins(perHour(full, secs), true))) or "")
        return #rows == 1 and "1 session" or (#rows .. " sessions")
    end
    pane:SetScript("OnSizeChanged", function(self) if self:IsShown() then self:Render() end end)
    return pane
end
