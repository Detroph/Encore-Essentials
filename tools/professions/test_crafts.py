#!/usr/bin/env python3
"""Checks Encore-Stonks' crafting costs (EncoreEssentials_Stonks/Craft.lua) outside the game. Needs: pip install lupa"""
import os

from lupa.lua51 import LuaRuntime

STONKS = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "EncoreEssentials_Stonks")
lua = LuaRuntime()
load = lua.eval('function(src, name, ns) assert(loadstring(src, "@" .. name))("EncoreEssentials_Stonks", ns) end')
ns = lua.eval("""(function()
    EncoreEssentials = { RecipeReagents = function() return LIVE end }
    local stats = { ["13463"] = { last = 3300, avg7 = 2592 }, ["13465"] = { last = 400, avg7 = 390 },
        ["13468"] = { last = 57000, avg7 = 54800 }, ["13512"] = { last = 154000 } }
    local series = { ["13463"] = { { t = 1, p = 3000 }, { t = 3, p = 3300 } }, ["13465"] = { { t = 1, p = 400 } },
        ["13468"] = { { t = 2, p = 57000 } }, ["13512"] = { { t = 1, p = 150000 }, { t = 3, p = 154000 } } }
    local S = {}
    function S:ItemStats(k) return stats[tostring(k)] end
    function S:ItemSeries(k) return series[tostring(k)] or {} end
    return { Stonks = S }
end)()""")
for f in ("Data/Crafts.lua", "Craft.lua"):
    with open(os.path.join(STONKS, f), encoding="utf-8") as src:
        load(src.read(), f, ns)
craft = ns.Stonks.Craft

flask = craft.Numbers("13512")  # 20 Dreamfoil, 6 Mountain Silversage, 1 Black Lotus, 1 Crystal Vial from a vendor
assert flask.cost.last == 20 * 3300 + 6 * 400 + 57000 + 500
assert flask.cost.avg7 == 20 * 2592 + 6 * 390 + 54800 + 500
assert round(flask.profit.last) == 154000 * 0.95 - flask.cost.last
assert flask.sale.avg7 is None and flask.profit.avg7 is None  # no 7-day price for the flask

points = [(p.t, p.cost, p.sale and round(p.sale)) for p in craft.Series("13512").values()]
assert points == [(1, None, 142500), (2, 60000 + 2400 + 57000 + 500, 142500), (3, 66000 + 2400 + 57000 + 500, 146300)], points

assert craft.Of("13463") is None and craft.Numbers("gr:1:x") is None
lua.execute("LIVE = { 13463, 10 }")  # the game's own amounts win over the bundled ones
assert craft.Numbers("13512").cost.last == 33000
print("ok")
