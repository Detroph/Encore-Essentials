-- Encore-Professions: the Auctionator shopping list "Encore: <profession>". It holds the auction reagents still
-- missing for the next 3 steps of the route (what the bags and bank don't have), and is written again when a step
-- is done, when the bags change and when the route is recalculated. Vendor reagents stay off it.
-- Uses Auctionator's public API the way SkillUp Forever does (cjber, GPL-3.0-or-later).
local _, ns = ...
local P = ns.P

local CALLER = "Encore-Professions"
local STEPS = 3

local function api()
    local a = Auctionator and Auctionator.API and Auctionator.API.v1
    return a and a.CreateShoppingList and a.ConvertToSearchString and a or nil
end
P.HasShoppingAPI = function() return api() ~= nil end

function P.ListName(prof) return "Encore: " .. prof end

-- { { item, count }, ... } for the next STEPS craft steps from index `from`. Reagents a step crafts itself (the
-- powder for dynamite) are not bought: their own reagents are. What the bags hold is used first, and so are the
-- items earlier steps in these three make and keep (powder made now for the bombs after it).
function P.Missing(route, from, skill)
    local need, order, n = {}, {}, 0
    local pool = P.BagPool()
    for i = from, #route.steps do
        local st = route.steps[i]
        if st.kind == "craft" then
            n = n + 1
            local left = P.CraftsLeft(st, skill)
            local buy, buyOrder = P.StepNeeds(st, left, pool, true)
            for _, item in ipairs(buyOrder) do
                if not need[item] then order[#order + 1] = item end
                need[item] = (need[item] or 0) + buy[item]
            end
            if st.makes then pool[st.makes] = pool[st.makes] + left * math.max(1, st.count or 1) end
            if n >= STEPS then break end
        elseif st.kind == "gap" then
            break
        end
    end
    local list = {}
    for _, item in ipairs(order) do
        local _, source = P.Price(item)
        local count = math.ceil(need[item] - 1e-9)
        if source ~= "vendor" and count > 0 then list[#list + 1] = { item = item, count = count } end
    end
    return list
end

local pendingNames = 0
function P:UpdateShopping(prof, route, from, skill)
    local a = api()
    if not (a and route and self:DB().shopping) then return end
    local list = P.Missing(route, from, skill)
    local searches, sig = {}, {}
    for _, e in ipairs(list) do
        local name = C_Item.GetItemNameByID(e.item)
        if not name then
            if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(e.item) end
            if pendingNames < 5 then
                pendingNames = pendingNames + 1
                C_Timer.After(1, function() pendingNames = pendingNames - 1; P:UpdateShopping(prof, route, from, skill) end)
            end
            return
        end
        local ok, s = pcall(a.ConvertToSearchString, CALLER, { searchString = name, isExact = true, quantity = e.count })
        if ok and s then searches[#searches + 1] = s; sig[#sig + 1] = e.item .. "x" .. e.count end
    end
    local name = P.ListName(prof)
    local key = table.concat(sig, ",")
    local lists = self:DB().lists
    if lists[name] == key then return end
    -- An empty list is only written over a list Encore made before, never created.
    if #searches == 0 and lists[name] == nil then return end
    local ok, err = pcall(a.CreateShoppingList, CALLER, name, searches)
    if ok then
        lists[name] = key
        self.shoppingCount = #searches
    else
        geterrorhandler()(err)
    end
end

-- Writes one Auctionator list from { { item, count }, ... } (the Selling guide's "Encore: Selling"). True when written.
function P.ShoppingListFor(name, list)
    local a = api()
    if not a then return false end
    local searches = {}
    for _, e in ipairs(list) do
        local item = C_Item.GetItemNameByID(e.item)
        if not item then
            if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(e.item) end
            P.Print("item names are still loading; try again in a moment.")
            return false
        end
        local ok, s = pcall(a.ConvertToSearchString, CALLER, { searchString = item, isExact = true, quantity = e.count })
        if ok and s then searches[#searches + 1] = s end
    end
    local ok, err = pcall(a.CreateShoppingList, CALLER, name, searches)
    if not ok then geterrorhandler()(err) end
    return ok
end
