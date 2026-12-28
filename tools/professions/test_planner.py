#!/usr/bin/env python3
"""Runs Encore-Professions' planner and farm picks outside the game (Lua 5.1 through lupa) and prints the routes.

    pip install lupa
    python3 tools/professions/test_planner.py [profession ...]

Auction prices are made up (one fixed price per item, from its ID), vendor prices are the addon's own. Fails with
exit code 1 when a route is empty, a step goes backwards, or the planner raises.
"""
import os
import sys

from lupa import lua51

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ADDON = os.path.join(ROOT, "EncoreEssentials_Professions")

STUBS = r"""
time = os.time
C_AddOns = { GetAddOnMetadata = function() return "dev" end }
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) print(m) end }
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
SlashCmdList = {}
function UnitName() return "Test" end
function GetRealmName() return "Realm" end
function UnitFactionGroup() return "Alliance" end
C_Map = { GetBestMapForUnit = function() return 1453 end, GetMapInfo = function(m) return { name = "Map " .. m, mapType = 3, parentMapID = 0 } end }
Enum = { UIMapType = { Continent = 2 } }
function GetCoinTextureString(c) return c .. "c" end
function IsPlayerSpell() return false end
C_Item = { GetItemCount = function() return 0 end, GetItemNameByID = function(id) return "Item " .. id end,
  -- made-up vendor sell prices (11th value): 5c to 5s, stable per item
  GetItemInfo = function(id) return "Item " .. id, nil, nil, nil, id % 61, nil, nil, nil, nil, nil, 5 + (id * 104729) % 500 end }
function CreateFrame() return { RegisterEvent = function() end, SetScript = function() end } end
function geterrorhandler() return function(e) error(e) end end
-- made-up auction prices: 20c to 20s, stable per item
Auctionator = { API = { v1 = {
  GetAuctionPriceByItemID = function(_, id) return 20 + (id * 7919) % 2000 end,
  GetAuctionAgeByItemID = function() return 0 end } } }
"""


def run(profs):
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    lua.execute(STUBS)
    ns = lua.eval("{}")
    for f in ("Data/Recipes.lua", "Data/World.lua", "Data/Selling.lua", "Core.lua", "Prices.lua", "Planner.lua", "Gather.lua"):
        chunk = lua.eval("function(src, name) return assert(loadstring(src, name)) end")(
            open(os.path.join(ADDON, f), encoding="utf-8").read(), f)
        chunk("EncoreEssentials_Professions", ns)
    P = ns.P
    bad = 0
    for prof in profs:
        if prof not in ("Mining", "Herbalism", "Skinning", "Fishing"):
            for mode in ("cheap", "vendor", "fast"):
                for bonus in (0, 0.2):
                    r = lua.eval("""function(P, prof, mode, bonus)
                        return P.Plan(prof, 1, { mode = mode, bonus = bonus, cap = 75, known = function() return false end }) end""")(P, prof, mode, bonus)
                    steps = [r.steps[i] for i in range(1, len(r.steps) + 1)]
                    crafts = [s for s in steps if s.kind == "craft"]
                    print("%-14s %-6s WO %2d%%: %3d steps, %4d crafts, %8.2fg, %7.2fg back, ends %s" % (
                        prof, mode, bonus * 100, len(steps), r.crafts, r.total / 10000, (r.back or 0) / 10000,
                        steps[-1].kind + " " + str(steps[-1]["from"] or steps[-1].at)))
                    if not crafts:
                        bad += 1
                        print("  no crafts")
                    if mode == "vendor" and any(s.sellTo == "ah" for s in crafts):
                        bad += 1
                        print("  vendor route sells on the auction house")
                    last = 0
                    for s in crafts:
                        if s["from"] < last:
                            bad += 1
                            print("  step goes backwards", s.name)
                        last = s.to
                    if mode == "cheap" and bonus == 0:
                        for s in steps:
                            if s.kind == "craft":
                                print("    %3d-%-3d %3dx %-34s %s %8.2fg%s" % (s["from"], s.to, s.crafts, s.name, s.colour,
                                      (s.total + (s.learn or 0)) / 10000, "  (no price)" if s.unknown else ""))
                                if s.made:
                                    _, _, subs, order = P.StepNeeds(s, s.crafts)
                                    for i in range(1, len(order) + 1):
                                        m = order[i]
                                        print("              + craft %3dx %s first" % (subs[m.spell], m.name))
                            elif s.kind == "rank":
                                print("    %3d     train %s (%s)" % (s.at, s.name, s.rank.how))
                            else:
                                print("    %3d     no trainer or vendor recipe" % s["from"])
        else:
            for skill in (1, 80, 160, 240):
                res = lua.eval("function(P, p, s) return P.FarmPicks(p, s) end")(P, prof, skill)
                picks = [res.picks[i] for i in range(1, len(res.picks) + 1)] if res else []
                print("%-10s at %3d: %s" % (prof, skill, ", ".join("%d (%.0f)" % (p.map, p.score) for p in picks) or "none"))
    return bad


UI_STUBS = r"""
local function mock(name)
  local o = { _name = name, _shown = false, _text = "" }
  return setmetatable(o, { __index = function(t, k)
    if k == "IsShown" or k == "IsVisible" then return function(self) return self._shown end end
    if k == "Show" then return function(self) self._shown = true end end
    if k == "Hide" then return function(self) self._shown = false end end
    if k == "SetShown" then return function(self, v) self._shown = v and true or false end end
    if k == "SetText" then return function(self, v) self._text = v end end
    if k == "GetText" then return function(self) return self._text end end
    if k == "GetStringHeight" or k == "GetFrameLevel" or k == "GetWidth" or k == "GetHeight" or k == "GetStringWidth" then return function() return 12 end end
    if k == "GetEffectiveScale" then return function() return 1 end end
    if k == "GetChecked" then return function() return true end end
    if k == "SetScript" then return function(self, ev, fn) rawset(self, "_" .. ev, fn) end end
    if k == "HookScript" then return function(self, ev, fn) rawset(self, "_" .. ev, fn) end end
    if k:match("^Create") then return function() return mock(k) end end
    if k == "NineSlice" or k == "CloseButton" or k == "TitleContainer" or k == "TitleText" or k == "RecipeList"
      or k == "ScrollBox" or k == "SearchBox" or k == "ScrollBar" then
      local child = mock(k); rawset(t, k, child); return child
    end
    if k:match("^%l") then return nil end -- fields (portrait, title ...) the frame doesn't have
    if k == "GetRegions" then return function() end end
    if k:match("^Get") then return function() return nil end end
    return function() end
  end })
end
UIMOCK = mock
function CreateFrame(kind, name) local f = mock(kind); if name then _G[name] = f end; return f end
UIParent = mock("UIParent"); GameTooltip = mock("GameTooltip"); UISpecialFrames = {}
C_Timer = { After = function(_, fn) fn() end }
function tinsert(t, v) table.insert(t, v) end
GameFontNormalLarge = {}
-- the profession window's recipes: every Tailoring and Mining recipe in Encore's data counts as learned, plus one
-- recipe only the client knows (a made-up Mining smelt)
TRADE = {}
C_TradeSkillUI = {
  GetAllRecipeIDs = function() return TRADE end,
  GetRecipeInfo = function(id) return { recipeID = id, learned = true, name = "Recipe " .. id } end,
  GetRecipeSchematic = function() return { recipeID = 999001, outputItemID = 2840, quantityMin = 1,
    reagentSlotSchematics = { { reagents = { { itemID = 2770 } }, quantityRequired = 1 } } } end,
}
ProfessionsFrame = mock("ProfessionsFrame"); ProfessionsFrame._shown = true
ProfessionsFrame.CraftingPage = mock("CraftingPage"); ProfessionsFrame.CraftingPage.RankBar = mock("RankBar")
PROF = nil
function hooksecurefunc() end
Professions = { GetProfessionInfo = function() return PROF end }
-- Encore core's UI kit, loaded for real
EncoreEssentials = { modules = {}, FullName = UnitName, RegisterModule = function(self, n, m) self.modules[n] = m end }
"""


def ui_check():
    """Loads the panel with stand-in frames and shows every profession once; any Lua error fails."""
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    lua.execute(STUBS)
    lua.execute(UI_STUBS)
    load = lua.eval("function(src, name, ...) return assert(loadstring(src, name))(...) end")
    kit = open(os.path.join(ROOT, "EncoreEssentials", "UI", "Kit.lua"), encoding="utf-8").read()
    load(kit, "Kit.lua", "EncoreEssentials", lua.eval("{ Encore = EncoreEssentials }"))
    ns = lua.eval("{}")
    for f in ("Data/Recipes.lua", "Data/World.lua", "Data/Selling.lua", "Core.lua", "Prices.lua", "Planner.lua",
              "RecipeList.lua", "Shopping.lua", "Gather.lua", "Selling.lua", "Panel.lua"):
        load(open(os.path.join(ADDON, f), encoding="utf-8").read(), f, "EncoreEssentials_Professions", ns)
    P = ns.P
    lua.eval("function(P) P:DB(); P.Attach() end")(P)
    errors = 0
    for prof, skill, mx in (("Tailoring", 112, 150), ("Engineering", 75, 150), ("First Aid", 150, 225), ("Cooking", 75, 150), ("Mining", 112, 150),
                            ("Herbalism", 40, 75), ("Skinning", 200, 225), ("Fishing", 112, 150), (None, 0, 0)):
        lua.eval("""function(name, skill, max)
            if name then PROF = { professionName = name, skillLevel = skill, maxSkillLevel = max, skillModifier = 0 }
            else PROF = nil end
        end""")(prof, skill, mx)
        for tab in ("level", "sell"):
            try:
                lua.eval("""function(P, ns, name, tab)
                    TRADE = {}
                    for _, r in ipairs(ns.Recipes[name or ""] or {}) do TRADE[#TRADE + 1] = r[1] end
                    if name == "Mining" then TRADE[#TRADE + 1] = 999001 end
                    P:DB().tab = tab
                    return P:Refresh()
                end""")(P, ns, prof, tab)
            except Exception as e:  # noqa: BLE001
                errors += 1
                print("UI error for", prof, tab, e)
    errors += select_check(lua, ns)
    errors += selling_check(lua, ns)
    errors += chef_check(lua, ns)
    return errors


def select_check(lua, ns):
    """Clicks every step of an Engineering route in turn (the right pane shows it), then Back to now."""
    try:
        n = lua.eval("""function(P, ns)
            TRADE = {}
            PROF = { professionName = "Engineering", skillLevel = 75, maxSkillLevel = 150, skillModifier = 0 }
            P:DB().tab = "level"
            P:Refresh()
            local v = P.routeView
            local route = P:Route(P:Open())
            local n = 0
            for i = 1, #route.steps do
                v.sel = route.steps[i]
                P:Refresh()
                if v.sel then n = n + 1 end
            end
            v.sel = route.steps[#route.steps]
            P:Refresh()
            v.now.back2._OnClick(v.now.back2)
            assert(v.sel == nil, "Back to now left a step selected")
            return n
        end""")(ns.P, ns)
        print("Route step selection: %d steps shown" % n)
        return 0 if n > 0 else 1
    except Exception as e:  # noqa: BLE001
        print("Route step selection error:", e)
        return 1


def chef_check(lua, ns):
    """Master Chef 5/5 adds half an item to every Cooking craft and nothing elsewhere; the level range hides the rest."""
    try:
        lua.eval("""function(P, ns)
            TRADE = {}
            for _, r in ipairs(ns.Recipes.Cooking) do TRADE[#TRADE + 1] = r[1] end
            PROF = { professionName = "Cooking", skillLevel = 75, maxSkillLevel = 150, skillModifier = 0 }
            local s = P.SellingDB()
            local function all()
                local by = {}
                local out = P.SellingRows("Cooking", "last")
                for _, k in ipairs({ "ah", "ven" }) do for _, r in ipairs(out[k]) do by[r.id] = r end end
                return by, out
            end
            assert(P:ExtraItems("Cooking") == 0)
            local before = all()
            local route = P:MakeRoute(P:Open())
            P:SetMasterChef(9)
            assert(P:MasterChef() == 5 and P:ExtraItems("Cooking") == 0.5 and P:ExtraItems("Tailoring") == 0)
            assert(P.Stale(route, 1):find("Master Chef"), "old route not flagged")
            local after, n = all(), 0
            for id, r in pairs(before) do
                local gain = 0.5 * r.each * (r.kind == "ah" and 0.95 or 1)
                assert(math.abs(after[id].net - r.net - gain) < 0.01, id)
                n = n + 1
            end
            assert(n > 0, "no Cooking rows")
            local info = { recipeID = 2540 }
            local _, _, p0 = P.RowValues("Cooking", info, 1, 0, {}, 0)
            local _, _, p5 = P.RowValues("Cooking", info, 1, 0, {}, 0.5)
            assert(math.abs(p5 - p0 - 0.5 * P.Worth(2681)) < 0.01)
            for _, st in ipairs(P:MakeRoute(P:Open()).steps) do
                if st.back then assert(math.abs(st.back - st.count * P.SellBack(st.makes)) < 0.01 and st.count % 1 == 0.5) end
            end
            local range = P.SellingLevels("Cooking")
            range.lo, range.hi = 45, 50
            assert(P.SellingLevels("Tailoring").lo == nil and not P.SellingLevels("Mining") and not P.SellingLevels("Fishing"))
            local _, out = all()
            local shown = 0
            for _, k in ipairs({ "ah", "ven", "crate", "writ" }) do
                for _, r in ipairs(out[k]) do
                    assert(r.item % 61 >= 45 and r.item % 61 <= 50, r.name)
                    shown = shown + 1
                end
            end
            assert(shown > 0, "level range hid everything")
            s.open = { ah = true, ven = true, crate = true, writ = true }
            for _, tab in ipairs({ "sell", "level" }) do P:DB().tab = tab; P:Refresh() end
            -- the boxes show each profession's own range, and typing saves it for that profession
            local boxes = EncoreProfessionsPanel.levels
            local function open(name) PROF.professionName = name; P:Refresh(); P:DB().tab = "sell"; P:Refresh() end
            open("Tailoring")
            assert(boxes.lo:GetText() == "")
            boxes.lo:SetText("30"); boxes.lo._OnTextChanged(boxes.lo, true)
            open("Cooking")
            assert(boxes.lo:GetText() == "45" and boxes.hi:GetText() == "50")
            assert(P.SellingLevels("Tailoring").lo == 30 and range.lo == 45)
            open("Mining")
            assert(not boxes:IsShown())
            open("Cooking")
            for _, r in ipairs(P.sellingView.rows) do if r.data then r._OnClick(r) end end
            range.lo, range.hi = nil, nil
            P.SellingLevels("Tailoring").lo = nil
            P:SetMasterChef(0)
            assert(P:Char().chef == nil, "the tree's own number should not be saved")
            print(("Master Chef: %d rows gain, %d rows for levels 45-50"):format(n, shown))
        end""")(ns.P, ns)
        return 0
    except Exception as e:  # noqa: BLE001
        print("Master Chef check error:", e)
        return 1


PRICE_STUB = r"""
-- A made-up profession: Test Powder (from cheap stone) goes into Test Dynamite; buying the powder is dear.
local PRICES = { [90010] = 5, [90001] = 400, [90011] = 10, [90012] = 5000 }
Auctionator.API.v1.GetAuctionPriceByItemID = function(_, id) return PRICES[id] end
C_Item.GetItemInfo = function(id) return "Item " .. id, nil, nil, nil, nil, nil, nil, nil, nil, nil, 0 end
"""
TEST_RECIPES = r"""
local ns = ...
ns.Recipes.Testcraft = {
  { 9001, "Test Powder", 1, 30, 40, 50, 90001, 1, { 90010, 1 }, "a", 0 },
  { 9002, "Test Dynamite", 20, 60, 70, 80, 90002, 1, { 90001, 3, 90011, 1 }, "a", 0 },
  { 9003, "Test Filler", 1, 75, 75, 80, 90003, 1, { 90012, 1 }, "a", 0 },
}
ns.Ranks.Testcraft = {}
"""


def subcraft_check():
    """A made-up profession where the powder for the dynamite is dear to buy and cheap to make: every dynamite step
    crafts its powder or uses powder an earlier step kept, and no shopping list buys powder."""
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    lua.execute(STUBS)
    lua.execute(PRICE_STUB)
    ns = lua.eval("{}")
    for f in ("Data/Recipes.lua", "Data/World.lua", "Data/Selling.lua", "Core.lua", "Prices.lua", "Planner.lua", "Shopping.lua"):
        lua.eval("function(src, name) return assert(loadstring(src, name)) end")(
            open(os.path.join(ADDON, f), encoding="utf-8").read(), f)("EncoreEssentials_Professions", ns)
    lua.eval("function(src) return assert(loadstring(src)) end")(TEST_RECIPES)(ns)
    uses, covered, bought, kept = lua.eval("""function(P)
        local r = P.Plan("Testcraft", 1, { mode = "cheap", bonus = 0, cap = 75, known = function() return false end })
        local uses, covered, bought, kept = 0, 0, 0, 0
        for i, st in ipairs(r.steps) do
            if st.kind == "craft" then
                local _, _, subs = P.StepNeeds(st, st.crafts)
                print(("    %d-%d %dx %s%s%s%s"):format(st.from, st.to, st.crafts, st.name,
                    subs[9001] and (", craft " .. subs[9001] .. " powder") or "",
                    st.uses and st.uses[90001] and (", uses " .. st.uses[90001] .. " kept powder") or "",
                    st.keep and (", keep " .. st.keep .. " for " .. st.keepFor) or ""))
                if st.keep then kept = kept + 1 end
                if st.spell == 9002 then
                    uses = uses + 1
                    local need = 3 * st.crafts
                    local got = (subs[9001] or 0) + (st.uses and st.uses[90001] or 0)
                    if got >= need then covered = covered + 1 end
                end
                for _, e in ipairs(P.Missing(r, i, st.from)) do if e.item == 90001 then bought = bought + 1 end end
            end
        end
        return uses, covered, bought, kept
    end""")(ns.P)
    # Test Dear costs less per point but its training costs more than it saves: the vendor route never pays for it, and it
    # vendors a crate item that the AH route sells.
    ok = lua.eval("""function(P, ns)
        ns.Recipes.Testcraft = {
          { 9004, "Test Known", 1, 75, 75, 80, 90003, 1, { 90011, 1 }, "a", 0 },
          { 9005, "Test Dear", 1, 75, 75, 80, 90004, 1, { 90010, 1 }, "t", 1000 },
        }
        P.CrateItem = function(item) return item == 90003 end
        P.Steady = function() return true end
        P.MarketPrice = function() return 8 end
        P.SellPrice = function() return 2 end
        local function plan(mode) return P.Plan("Testcraft", 1, { mode = mode, bonus = 0, cap = 75, known = function() return false end }) end
        local v, a = plan("vendor"), plan("cheap")
        return #v.steps == 1 and v.steps[1].spell == 9004 and v.steps[1].sellTo == "vendor" and v.back == 2 * v.crafts
            and a.steps[1].sellTo == "ah" and a.back == 7 * a.crafts
    end""")(ns.P, ns)
    print("Vendor and AH resale:", "ok" if ok else "failed")
    if not ok:
        return 1
    print("Crafted reagents: %d dynamite steps, %d get all their powder made or kept, %d shopping lists buy powder, %d steps keep items"
          % (uses, covered, bought, kept))
    return 0 if uses > 0 and covered == uses and bought == 0 and kept > 0 else 1


def selling_check(lua, ns):
    """The Selling guide's sections for Tailoring with every recipe learned, on both price bases."""
    bad = 0
    for basis in ("last", "avg"):
        out = lua.eval("""function(P, ns, basis)
            TRADE = {}
            for _, r in ipairs(ns.Recipes.Tailoring) do TRADE[#TRADE + 1] = r[1] end
            return P.SellingRows("Tailoring", basis)
        end""")(ns.P, ns, basis)
        counts = {k: len(out[k]) for k in ("ah", "ven", "crate", "writ")}
        print("Selling guide, Tailoring, %s: %d known, %s" % (basis, out.known, counts))
        for k in ("ah", "ven"):
            for i in range(1, len(out[k]) + 1):
                if not out[k][i].net > 0:
                    bad += 1
                    print("  %s row without profit: %s" % (k, out[k][i].name))
        for k in ("crate", "writ"):
            for i in range(1, min(len(out[k]), 4) + 1):
                r = out[k][i]
                print("  %-5s %-28s cost %s net %s" % (k, r.name, r.cost, r.net))
        if counts["crate"] == 0 or counts["writ"] == 0:
            bad += 1
            print("  expected Tailoring crate bundles (bolts) and writ items")
        # every section open, and every row's breakdown opened in turn
        n = lua.eval("""function(P, basis)
            local s = P.SellingDB()
            s.basis = basis
            s.open = { ah = true, ven = true, crate = true, writ = true }
            PROF = { professionName = "Tailoring", skillLevel = 225, maxSkillLevel = 300, skillModifier = 0 }
            P:DB().tab = "sell"
            P:Refresh()
            local v, n = P.sellingView, 0
            for i = 1, #v.rows do
                local r = v.rows[i]
                if r.data and r._OnClick then r._OnClick(r); n = n + 1 end
            end
            for _, key in ipairs({ "name", "net", "cost" }) do
                for i = 1, #v.colHeads do
                    local b = v.colHeads[i].buttons[1]
                    if b._OnClick then b._OnClick(b) end
                end
            end
            -- the breakdown pane's buttons
            v.pane.select._OnClick(v.pane.select)
            v.pane.shop._OnClick(v.pane.shop)
            for i = 1, #v.heads do v.heads[i]._OnClick(v.heads[i]) end
            return n
        end""")(ns.P, basis)
        print("  opened %d breakdowns" % n)
        if n == 0:
            bad += 1
    return bad


if __name__ == "__main__":
    profs = sys.argv[1:] or ["Tailoring", "First Aid", "Cooking", "Alchemy", "Blacksmithing", "Engineering",
                             "Leatherworking", "Enchanting", "Mining", "Herbalism", "Skinning", "Fishing"]
    bad = run(profs)
    bad += subcraft_check()
    bad += ui_check()
    print("UI check:", "ok" if not bad else "failed")
    sys.exit(1 if bad else 0)

