-- Encore-Professions: the levelling route of a crafting profession. Recipes come only from trainers and from
-- vendors that sell them for gold (no drops, quests, reputation or Merchant's Favor), as What's Training? lists
-- them. For every skill point the planner takes the recipe with the lowest expected cost: reagents less what the
-- crafted items sell back for (P.SellBack: vendor, or the auction house for Waylaid Crate items that sell steadily),
-- divided by the skill-up chance, plus a share of the price of learning it; then it tries other shares and leaving
-- recipes out, and keeps the lowest total. Cheapest possible (mode "vendor") does the same with no auction house sales.
-- Fewest crafts takes the highest chance first.
-- Reagents the same profession makes (Blasting Powder for Dynamite, Bronze Tubes, Mithril Casings) are bought or
-- crafted, whichever levels cheaper: crafting them costs their own reagents but their crafts give skill-ups too, so a
-- step can be "make the powder, then the dynamite". Two levels deep at most (a trigger's powder).
-- Skill-up chance: orange 100%; yellow and green (grey - skill) / (grey - yellow), plus Working Overtime.
local _, ns = ...
local P = ns.P

local UNKNOWN = 5000 -- copper planned for one reagent with no price at all (no vendor, no scan): keeps it last

local function chance(r, s, bonus)
    local yellow, grey = r[4], r[6]
    if s < yellow then return 1 end
    if s >= grey then return 0 end
    return math.min(1, (grey - s) / math.max(1, grey - yellow) + bonus)
end
P.Chance = chance

local function colour(r, s)
    if s < r[4] then return "o" end
    if s < r[5] then return "y" end
    if s < r[6] then return "g" end
    return "x"
end
P.Colour = colour

-- The price used for planning: the reagent's own price, or what making it costs when it is made by this
-- profession (a bolt of cloth, a leather) and nobody sells it.
local function priceFor(item, madeBy, cache, depth)
    if cache[item] ~= nil then return cache[item] or nil, cache[item .. "s"] end
    local p, source = P.Price(item)
    if not p and madeBy[item] and (depth or 0) < 2 then
        local r = madeBy[item]
        local total = 0
        for i = 1, #r[9], 2 do
            local q = priceFor(r[9][i], madeBy, cache, (depth or 0) + 1)
            if not q then total = nil break end
            total = total + q * r[9][i + 1]
        end
        if total then p, source = total / math.max(1, r[8] or 1), "craft" end
    end
    cache[item] = p or false
    cache[item .. "s"] = source
    return p, source
end

local function reagentCost(r, madeBy, cache)
    local total, unknown = 0, false
    for i = 1, #r[9], 2 do
        local p = priceFor(r[9][i], madeBy, cache)
        if not p then p, unknown = UNKNOWN, true end
        total = total + p * r[9][i + 1]
    end
    return total, unknown
end

-- What one craft of r costs in reagents (made-here reagents at their own crafting cost when nobody sells them).
-- cache: a table kept for one pass, so each price is read once. Returns copper, and true when a price was missing.
local madeByOf = {}
function P.ReagentCost(prof, r, cache)
    local madeBy = madeByOf[prof]
    if not madeBy then
        madeBy = {}
        for _, x in ipairs(ns.Recipes[prof] or {}) do if x[7] and not madeBy[x[7]] then madeBy[x[7]] = x end end
        madeByOf[prof] = madeBy
    end
    return reagentCost(r, madeBy, cache or {})
end

-- Crafted reagents: for each recipe, the reagents this profession makes, as a tree { item, n (per craft of the
-- parent), q (the recipe that makes it), parent, kids }, and the same nodes as one list, parents first.
local SUB_DEPTH = 2
local function nodesOf(r, madeBy, depth, parent, flat, seen)
    local list = {}
    if depth >= SUB_DEPTH then return list end
    for i = 1, #r[9], 2 do
        local q = madeBy[r[9][i]]
        if q and q ~= r and not seen[q] then
            local node = { item = r[9][i], n = r[9][i + 1], q = q, parent = parent }
            list[#list + 1] = node
            flat[#flat + 1] = node
        end
    end
    for _, node in ipairs(list) do
        seen[node.q] = true
        node.kids = nodesOf(node.q, madeBy, depth + 1, node, flat, seen)
        seen[node.q] = nil
    end
    return list
end

-- What crafting the reagents of a route step takes, for the shopping list and the Now card (the step's crafted
-- reagents are st.made). crafts: how many of the step's own crafts. pool: { item = count } of items already there,
-- used (and taken from the pool) before crafting or buying more: with all = true for every reagent, otherwise only
-- for crafted ones (P.BagPool() makes one from the bags). With no pool, the items the route keeps for this step from
-- earlier steps (st.uses) are the pool. want, when given, adds up every reagent the step asks for.
-- Returns buy { item = n } and buyOrder, subs { spell = crafts } and subOrder ({ spell, name, item, count }).
function P.StepNeeds(st, crafts, pool, all, want)
    if pool == nil and st.uses then
        pool, all = {}, true
        local f = crafts / math.max(1, st.crafts or crafts)
        for item, n in pairs(st.uses) do pool[item] = n * f end
    end
    local buy, buyOrder, subs, subOrder = {}, {}, {}, {}
    local function walk(reag, made, mult)
        for k = 1, #reag, 2 do
            local item, n = reag[k], reag[k + 1] * mult
            local m
            for _, x in ipairs(made or {}) do if x.item == item then m = x break end end
            if want then want[item] = (want[item] or 0) + n end
            if pool and (m or all) then
                local take = math.min(math.max(0, pool[item] or 0), n)
                pool[item] = (pool[item] or 0) - take
                n = n - take
            end
            if m then
                local c = math.ceil(n / math.max(1, m.count or 1) - 1e-9)
                if c > 0 then
                    if not subs[m.spell] then subOrder[#subOrder + 1] = m end
                    subs[m.spell] = (subs[m.spell] or 0) + c
                    walk(m.reag, m.made, c)
                end
            elseif n > 1e-9 then
                if not buy[item] then buyOrder[#buyOrder + 1] = item end
                buy[item] = (buy[item] or 0) + n
            end
        end
    end
    walk(st.reag, st.made, crafts)
    return buy, buyOrder, subs, subOrder
end

-- What the bags and bank hold, read once per item: the pool for P.StepNeeds.
function P.BagPool()
    return setmetatable({}, { __index = function(t, item)
        local n = P.Have and P.Have(item) or 0
        rawset(t, item, n)
        return n
    end })
end

-- The recipes a step needs learned: its own, then those of the reagents it crafts. { spell, name, how, learn }.
function P.StepLearns(st)
    local list = {}
    if (st.learn or 0) > 0 then list[1] = st end
    local function walk(made)
        for _, m in ipairs(made or {}) do
            if (m.learn or 0) > 0 then list[#list + 1] = m end
            walk(m.made)
        end
    end
    walk(st.made)
    return list
end

-- Plan from `start` to the last rank's cap. o = { mode = "cheap"|"vendor"|"fast", bonus, cap (current), known(spell),
-- extra (items to expect on top of each craft, from Master Chef) }.
function P.Plan(prof, start, o)
    local recipes = ns.Recipes[prof] or {}
    local ranks = ns.Ranks[prof] or {}
    local bonus, mode, extra = o.bonus or 0, o.mode or "cheap", o.extra or 0
    local known = o.known or P.Knows
    local top = 75
    for _, r in ipairs(ranks) do top = math.max(top, r.cap) end

    local madeBy, cache, sellMissing = {}, {}, 0
    for _, r in ipairs(recipes) do if r[7] and not madeBy[r[7]] then madeBy[r[7]] = r end end
    local cost, unknown, learnCost, isKnown, back, backHow, flatOf, kidsOf = {}, {}, {}, {}, {}, {}, {}, {}
    for _, r in ipairs(recipes) do
        cost[r], unknown[r] = reagentCost(r, madeBy, cache)
        local b, how
        if r[7] and P.SellBack then
            b, how = P.SellBack(r[7], mode == "vendor")
            if not b and not P.SellPrice(r[7]) then sellMissing = sellMissing + 1 end
        end
        back[r] = b and b * (math.max(1, r[8] or 1) + extra) or 0
        backHow[r] = b and how or nil
        isKnown[r] = r[10] == "a" or known(r[1])
        learnCost[r] = isKnown[r] and 0 or (r[11] or 0)
        local flat = {}
        local kids = nodesOf(r, madeBy, 0, nil, flat, { [r] = true })
        if #flat > 0 then flatOf[r], kidsOf[r] = flat, kids end
    end
    local planned, credit, produced = {}, nil, {}
    -- learnShare: the part of a recipe's price counted against one skill point. banned: recipes left out.
    local learnShare, banned = 1 / 3, {}

    -- Items later steps need from earlier ones (credit: item -> units) are worth what they save there: the price
    -- of buying one, or what crafting one costs, whichever is less. Until that many are made, a step making them
    -- counts its items at that worth instead of a vendor's price ("craft and save" in the levelling guides).
    local worthOf = {}
    local function worth(x)
        if worthOf[x] == nil then
            local w = priceFor(x, madeBy, cache)
            local mr = madeBy[x]
            if mr and not unknown[mr] then
                local c = cost[mr] / math.max(1, mr[8] or 1)
                w = w and math.min(w, c) or c
            end
            worthOf[x] = w or 0
        end
        return worthOf[x]
    end
    local function backNow(r)
        local x = r[7]
        local d = credit and x and credit[x]
        if d and (produced[x] or 0) < d then return math.max(back[r], worth(x) * math.max(1, r[8] or 1)) end
        return back[r]
    end

    -- One craft of r at skill s with the crafted reagents in `choice` (node -> true): reagent copper, true when a
    -- price is missing, skill-ups to expect, crafts, and recipes to learn (copper).
    local choice, counted = {}, {}
    local mat, miss, points, crafts, learn
    local function walk(x, kids, mult, s)
        for i = 1, #x[9], 2 do
            local item, n = x[9][i], x[9][i + 1] * mult
            local node
            for _, k in ipairs(kids) do if k.item == item then node = k break end end
            if node and choice[node] then
                local q = node.q
                local k = n / math.max(1, q[8] or 1)
                crafts = crafts + k
                points = points + k * chance(q, s, bonus)
                if not (isKnown[q] or planned[q] or counted[q]) then
                    counted[q] = true
                    learn = learn + learnCost[q]
                end
                walk(q, node.kids, k, s)
            else
                local p = priceFor(item, madeBy, cache)
                if not p then p, miss = UNKNOWN, true end
                mat = mat + p * n
            end
        end
    end
    local function bundle(r, s, c, kids, flat)
        mat, miss, points, crafts = 0, false, c, 1
        learn = (isKnown[r] or planned[r]) and 0 or learnCost[r]
        walk(r, kids, 1, s)
        for _, node in ipairs(flat) do counted[node.q] = nil end
        return mat, miss, points, crafts, learn
    end
    -- The expected cost of one skill point (cheap, vendor) or the crafts for one (fast), and the other as a tie-break.
    local function keys(r, m, p, k, l)
        local exp = (m - backNow(r)) / p + l * learnShare
        if mode == "fast" then return k / p, exp end
        return exp, 0
    end
    -- The best choice of crafted reagents for r at skill s: start by buying all, then craft each reagent (parents
    -- first) when that lowers the key. Returns key, key2, skill-ups per craft, and the chosen nodes (a set) or nil.
    local function bestBundle(r, s, c)
        local flat, kids = flatOf[r], kidsOf[r]
        local m, _, p, k, l = bundle(r, s, c, kids, flat)
        local key, key2 = keys(r, m, p, k, l)
        local bestP, any = p, false
        for _, node in ipairs(flat) do
            if node.q[3] <= s and not banned[node.q] and (not node.parent or choice[node.parent]) then
                choice[node] = true
                local m2, _, p2, k2, l2 = bundle(r, s, c, kids, flat)
                local key3, key4 = keys(r, m2, p2, k2, l2)
                -- Cheaper with at least as many skill-ups always wins (recipes to learn counted as the key counts
                -- them); a cost per point can't judge that when the step sells back
                -- for more than it costs.
                local e, e2 = m + l * learnShare * p, m2 + l2 * learnShare * p2
                local dominates = mode ~= "fast" and e2 <= e and p2 >= p and (e2 < e or p2 > p)
                if dominates or key3 < key or (key3 == key and key4 < key2) then
                    m, p, l = m2, p2, l2
                    key, key2, bestP, any = key3, key4, p2, true
                else
                    choice[node] = nil
                end
            end
        end
        local chosen
        if any then
            chosen = {}
            for _, node in ipairs(flat) do if choice[node] then chosen[node] = true end end
        end
        for _, node in ipairs(flat) do choice[node] = nil end
        return key, key2, bestP, chosen
    end

    -- The step's crafted reagents as saved with the route: { item, spell, name, count, reag, how, learn, learnAt, made }.
    local function madeList(kids, chosenSet, s)
        local list
        for _, node in ipairs(kids) do
            if chosenSet[node] then
                local q = node.q
                list = list or {}
                list[#list + 1] = { item = node.item, spell = q[1], name = q[2], count = q[8], reag = q[9], how = q[10],
                    learn = (isKnown[q] or planned[q]) and 0 or learnCost[q], learnAt = s,
                    made = madeList(node.kids, chosenSet, s) }
                planned[q] = true
            end
        end
        return list
    end

    local function run(bundles)
        planned, produced = {}, {}
        local cap = o.cap or 75
        local steps, s, nextRank = {}, start, 1
        while nextRank <= #ranks and ranks[nextRank].cap <= cap do nextRank = nextRank + 1 end
        while s < top do
            -- Train the next rank once the skill allows it, or when the cap stops the route.
            local rank = ranks[nextRank]
            if rank and (s >= rank.skill and rank.cap > cap) then
                steps[#steps + 1] = { kind = "rank", at = s, rank = rank, name = rank.name, cost = rank.cost or 0 }
                cap = rank.cap
                nextRank = nextRank + 1
            end
            if s >= cap then break end
            local best, bestKey, bestKey2, bestPoints, bestChosen
            for _, r in ipairs(recipes) do
                if r[3] <= s and not banned[r] then
                    local c = chance(r, s, bonus)
                    if c > 0 then
                        local key, key2, p, chosen
                        if bundles and flatOf[r] then
                            key, key2, p, chosen = bestBundle(r, s, c)
                        else
                            local learnNow = (isKnown[r] or planned[r]) and 0 or learnCost[r]
                            key, key2 = keys(r, cost[r], c, 1, learnNow)
                            p = c
                        end
                        if not best or key < bestKey or (key == bestKey and key2 < bestKey2) then
                            best, bestKey, bestKey2, bestPoints, bestChosen = r, key, key2, p, chosen
                        end
                    end
                end
            end
            if not best then
                steps[#steps + 1] = { kind = "gap", from = s, to = cap }
                break
            end
            local sig = ""
            if bestChosen then
                local parts = {}
                for _, node in ipairs(flatOf[best]) do if bestChosen[node] then parts[#parts + 1] = node.q[1] end end
                sig = table.concat(parts, ",")
            end
            local last = steps[#steps]
            if not (last and last.kind == "craft" and last.spell == best[1] and (last.sig or "") == sig) then
                local m, stepMiss = cost[best], unknown[best]
                if bestChosen then
                    for node in pairs(bestChosen) do choice[node] = true end
                    m, stepMiss = bundle(best, s, 1, kidsOf[best], flatOf[best])
                    for node in pairs(bestChosen) do choice[node] = nil end
                end
                last = { kind = "craft", spell = best[1], name = best[2], from = s, to = s, expect = 0, mat = m,
                    unknown = stepMiss or nil, reag = best[9], makes = best[7], how = best[10],
                    back = back[best] > 0 and back[best] or nil, sellTo = backHow[best], count = math.max(1, best[8] or 1) + extra,
                    learn = planned[best] and 0 or learnCost[best], learnAt = s, colours = {},
                    sig = sig ~= "" and sig or nil }
                planned[best] = true
                if bestChosen then last.made = madeList(kidsOf[best], bestChosen, s) end
                steps[#steps + 1] = last
            end
            last.expect = last.expect + 1 / bestPoints
            last.to = s + 1
            if best[7] then produced[best[7]] = (produced[best[7]] or 0) + math.max(1, best[8] or 1) / bestPoints end
            local col = colour(best, s)
            last.colours[col] = (last.colours[col] or 0) + 1
            s = s + 1
        end
        for _, st in ipairs(steps) do
            if st.kind == "craft" then
                st.crafts = math.max(1, math.ceil(st.expect - 0.05))
                local most, n = "o", -1
                for c, k in pairs(st.colours) do if k > n then most, n = c, k end end
                st.colour, st.colours, st.expect = most, nil, nil
            end
        end
        return steps
    end

    -- What later steps ask for of items earlier steps make (item -> units).
    local function demandOf(steps)
        local d, madeSoFar, any = {}, {}, false
        for _, st in ipairs(steps) do
            if st.kind == "craft" then
                local want = {}
                P.StepNeeds(st, st.crafts, nil, nil, want)
                for item, n in pairs(want) do
                    if madeSoFar[item] then d[item], any = (d[item] or 0) + n, true end
                end
                if st.makes then madeSoFar[st.makes] = true end
            end
        end
        return any and d or nil
    end

    -- Totals, with what each step keeps for later steps: later steps take items earlier steps made (first made,
    -- first used) before they craft or buy more; the earlier step sells back only the rest.
    local function account(steps)
        local producers = {}
        local total, allCrafts, prices, returned = 0, 0, {}, 0
        for _, st in ipairs(steps) do
            if st.kind == "craft" then
                local avail, pool = {}, {}
                for item, list in pairs(producers) do
                    local n = 0
                    for _, pr in ipairs(list) do n = n + pr.left end
                    if n > 0 then avail[item], pool[item] = n, n end
                end
                local buy, buyOrder, subs, subOrder = P.StepNeeds(st, st.crafts, pool, true)
                for item, n in pairs(avail) do
                    local taken = math.floor(n - (pool[item] or 0) + 0.5)
                    if taken > 0 then
                        st.uses = st.uses or {}
                        st.uses[item] = taken
                        for _, pr in ipairs(producers[item]) do
                            local x = math.min(pr.left, taken)
                            if x > 0 then
                                pr.left, taken = pr.left - x, taken - x
                                pr.st.keep = (pr.st.keep or 0) + x
                                if not pr.st.keepFor then
                                    pr.st.keepFor, pr.st.keepAt = st.name, st.from
                                elseif pr.st.keepLast ~= st then
                                    pr.st.keepMore = (pr.st.keepMore or 0) + 1
                                end
                                pr.st.keepLast = st
                                st.usesFrom = st.usesFrom or {}
                                st.usesFrom[item] = st.usesFrom[item] or pr.st.from
                            end
                            if taken <= 0 then break end
                        end
                    end
                end
                local spent, noPrice = 0, false
                for _, item in ipairs(buyOrder) do
                    local p = priceFor(item, madeBy, cache)
                    if p then prices[item] = math.floor(p + 0.5) else p, noPrice = UNKNOWN, true end
                    spent = spent + p * buy[item]
                end
                st.total, st.mat, st.unknown = spent, spent / st.crafts, noPrice or nil
                st.subCrafts = 0
                for _, sub in ipairs(subOrder) do st.subCrafts = st.subCrafts + subs[sub.spell] end
                if st.subCrafts == 0 then st.subCrafts = nil end
                st.subLearn = nil
                for _, l in ipairs(P.StepLearns(st)) do if l ~= st then st.subLearn = (st.subLearn or 0) + l.learn end end
                total = total + st.total + (st.learn or 0) + (st.subLearn or 0)
                allCrafts = allCrafts + st.crafts + (st.subCrafts or 0)
                if st.makes then
                    producers[st.makes] = producers[st.makes] or {}
                    local list = producers[st.makes]
                    list[#list + 1] = { st = st, left = st.crafts * math.max(1, st.count or 1) }
                end
            elseif st.kind == "rank" then
                total = total + (st.cost or 0)
            end
        end
        for _, st in ipairs(steps) do
            if st.kind == "craft" then
                st.keepLast = nil
                if st.keepMore then st.keepFor = ("%s and %d more step%s"):format(st.keepFor, st.keepMore, st.keepMore > 1 and "s" or "") end
                local made = st.crafts * math.max(1, st.count or 1)
                local rest = math.max(0, made - (st.keep or 0))
                st.backTotal = st.back and rest > 0 and st.back / math.max(1, st.count or 1) * rest or nil
                returned = returned + (st.backTotal or 0)
            end
        end
        return total, allCrafts, prices, returned
    end

    -- Plan without crafting reagents (the route before they were added), then with them, then again with what
    -- later steps take from earlier ones counted; keep the best. The greedy choice of one skill point at a time can
    -- miss a cheaper whole, so the plain route stays a candidate and the result is never worse than it.
    local best
    local function consider(steps) -- true when this route is the best so far
        local total, allCrafts, prices, returned = account(steps)
        local score, score2 = total - returned, allCrafts
        if mode == "fast" then score, score2 = allCrafts, total - returned end
        if not best or score < best.score or (score == best.score and score2 < best.score2) then
            best = { steps = steps, total = total, crafts = allCrafts, prices = prices, back = returned,
                score = score, score2 = score2 }
            return true
        end
    end
    for pass = 0, 3 do
        local steps = run(pass > 0)
        consider(steps)
        local d = pass > 0 and demandOf(steps)
        if pass > 0 and not d then break end
        local same = credit ~= nil
        if same then
            for k, v in pairs(d) do if math.abs((credit[k] or 0) - v) > 0.5 then same = false break end end
            for k in pairs(credit) do if not d[k] then same = false break end end
        end
        if same then break end
        credit = d or nil
    end
    -- One skill point at a time can't tell whether a recipe pays for its training over the whole route. Try other
    -- shares of that price, then drop each recipe in turn, as long as the total falls.
    -- shortcut: not a proof of the lowest total. A 20 times slower search found at most 1.5% less, on made-up prices.
    if mode ~= "fast" then
        for _, share in ipairs({ 1, 1 / 10, 1 / 30, 0 }) do
            local old = learnShare
            learnShare = share
            if not consider(run(true)) then learnShare = old end
        end
        local better = true
        while better do
            better = false
            local used = {}
            for _, st in ipairs(best.steps) do
                if st.spell then used[st.spell] = true end
                for _, m in ipairs(st.made or {}) do used[m.spell] = true end
            end
            for _, r in ipairs(recipes) do
                if used[r[1]] then
                    banned[r] = true
                    if consider(run(true)) then better = true else banned[r] = nil end
                end
            end
        end
    end
    return { made = time(), prof = prof, mode = mode, bonus = bonus, extra = extra, start = start, top = top, steps = best.steps,
        total = best.total, crafts = best.crafts, prices = best.prices, back = best.back, sellMissing = sellMissing }
end

-- Where the player is on a route: the index of the first step not done yet.
function P.Progress(route, skill, cap)
    for i, st in ipairs(route.steps) do
        if st.kind == "craft" and skill < st.to then return i end
        if st.kind == "rank" and (cap or 0) < st.rank.cap then return i end
        if st.kind == "gap" then return i end
    end
    return #route.steps + 1
end

-- Crafts still to do in a step at this skill.
function P.CraftsLeft(st, skill)
    if skill <= st.from then return st.crafts end
    if skill >= st.to then return 0 end
    return math.max(1, math.ceil(st.crafts * (st.to - skill) / math.max(1, st.to - st.from)))
end

-- How much the remaining reagents' prices moved since the route was made (0.2 = 20% dearer).
function P.Drift(route, from)
    local thenSum, nowSum = 0, 0
    for i = from or 1, #route.steps do
        local st = route.steps[i]
        if st.kind == "craft" then
            local buy, order = P.StepNeeds(st, st.crafts)
            for _, item in ipairs(order) do
                local n = buy[item]
                local was = route.prices[item]
                local now = was and P.Price(item)
                if was and now then thenSum, nowSum = thenSum + was * n, nowSum + now * n end
            end
        end
    end
    if thenSum <= 0 then return 0 end
    return nowSum / thenSum - 1
end

-- Why a route should be planned again, or nil.
function P.Stale(route, from)
    if not route then return nil end
    local days = (time() - (route.made or 0)) / 86400
    if days > P.ROUTE_OLD_DAYS then return ("Route is %d days old."):format(math.floor(days)) end
    if math.abs((route.extra or 0) - P:ExtraItems(route.prof)) > 0.01 then
        return "Master Chef points changed since this route was made."
    end
    local d = P.Drift(route, from)
    if math.abs(d) > P.PRICE_DRIFT then
        return ("Reagent prices moved %d%% since this route was made."):format(math.floor(math.abs(d) * 100 + 0.5))
    end
end
