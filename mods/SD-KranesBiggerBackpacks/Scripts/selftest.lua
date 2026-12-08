package.path = "./?.lua;" .. package.path
local plan = require("plan")
local layouts = require("layouts")

local n = 0
for bag, L in pairs(layouts) do
    n = n + 1
    local p = plan.plan(L.tree)
    local newDims = {}
    for _, l in ipairs(plan.leaves(L.tree)) do
        assert(p[l.g].c >= l.c and p[l.g].r >= l.r, bag .. " " .. l.g .. " shrank")
        newDims[l.g] = p[l.g]
    end
    assert(plan.width(L.tree, newDims) <= 11, bag .. " too wide")
    local before, after = plan.totals(L.tree, p)
    assert(after >= 2 * before and after <= 2.4 * before, string.format("%s total %d -> %d", bag, before, after))
end
assert(n == 13)

local h = plan.plan(layouts.SC_HikingBackpack3.tree)
assert(h.JSIContainer.c == 7 and h.JSIContainer.r == 10)
assert(h.JSIContainer_1.c == 2 and h.JSIContainer_1.r == 4)
local d = plan.plan(layouts.SC_DuffleBag.tree)
assert(d.JSIContainer_Main.c == 10 and d.JSIContainer_Main.r == 8)
local function asList(...) local t = {} for _, v in ipairs({ ... }) do t[#t + 1] = { c = v[1], r = v[2] } end return t end
local hk = layouts.SC_HikingBackpack3
local t = plan.daTargets(hk.tree, plan.plan(hk.tree), asList({ 5, 7 }, { 2, 2 }, { 2, 2 }, { 2, 2 }))
assert(t and #t == 4 and t[1].c == 7 and t[1].r == 10 and t[2].c == 2 and t[2].r == 4 and t[4].r == 4)
local lab = layouts.SC_LaboratoryBackpack
local tl = plan.daTargets(lab.tree, plan.plan(lab.tree), asList({ 5, 6 }, { 5, 3 }, { 2, 3 }, { 2, 2 }, { 2, 3 }, { 2, 2 }))
assert(tl and #tl == 6)
assert(plan.daTargets(hk.tree, plan.plan(hk.tree), asList({ 7, 10 }, { 2, 4 }, { 2, 4 }, { 2, 4 })) == nil)
assert(plan.daTargets(hk.tree, plan.plan(hk.tree), asList({ 5, 7 })) == nil)
assert(plan.isPlanned(hk.tree, plan.plan(hk.tree), asList({ 7, 10 }, { 2, 4 }, { 2, 4 }, { 2, 4 })))
assert(not plan.isPlanned(hk.tree, plan.plan(hk.tree), asList({ 5, 7 }, { 2, 2 }, { 2, 2 }, { 2, 2 })))
local function widthOf(bag, planned)
    local L = layouts[bag]
    local p = planned and plan.plan(L.tree) or {}
    if not planned then for _, l in ipairs(plan.leaves(L.tree)) do p[l.g] = { c = l.c, r = l.r } end end
    return plan.width(L.tree, p)
end
assert(widthOf("SC_HikingBackpack3", false) == 9 and widthOf("SC_HikingBackpack3", true) == 11)
assert(widthOf("SC_AliceBackpack", false) == 6 and widthOf("SC_AliceBackpack", true) == 11)
assert(widthOf("SC_DuffleBag", true) == 10 and widthOf("SC_SchoolBackpack", true) == 8)
assert(tl[1].c == 7 and tl[1].r == 9 and tl[2].c == 7 and tl[2].r == 5 and tl[3].c == 2 and tl[3].r == 6 and tl[4].c == 2 and tl[4].r == 4)
assert(plan.isPlanned(hk.tree, plan.plan(hk.tree), asList({ 7.0, 10.0 }, { 2.0, 4.0 }, { 2.0, 4.0 }, { 2.0, 4.0 })))

do
    assert(require("config").debug == false, "debug off by default")
    local log = require("log")
    local out, realPrint = {}, print
    print = function(s) out[#out + 1] = s end
    log.debug("hidden")
    log.verbose = true
    log.debug("shown")
    log.info("info")
    log.verbose = false
    print = realPrint
    local all = table.concat(out)
    assert(not all:find("hidden", 1, true), "debug quiet when off")
    assert(all:find("[SD-KranesBiggerBackpacks] debug: shown", 1, true), "debug printed when on")
    assert(all:find("[SD-KranesBiggerBackpacks] info", 1, true), "info printed")
end
do
    local regrid = require("regrid")
    local Z = "0:0:0:0"
    local function grid(c, r, items)
        local hosts = {}
        for i = 0, c * r - 1 do hosts[i] = Z end
        for _, it in ipairs(items) do
            for dy = 0, it.h - 1 do for dx = 0, it.w - 1 do hosts[(it.slot // c + dy) * c + it.slot % c + dx] = it.uid end end
        end
        return hosts
    end
    local items = { { uid = "A", slot = 0, w = 3, h = 4 }, { uid = "B", slot = 3, w = 3, h = 4 }, { uid = "S", slot = 24, w = 3, h = 4 } }
    local p = assert(regrid.plan(6, 8, grid(6, 8, items), items, 7, 14))
    assert(p.slots[1] == 0 and p.slots[2] == 3 and p.slots[3] == 28, "slots keep column and row")
    local want = grid(7, 14, { { uid = "A", slot = 0, w = 3, h = 4 }, { uid = "B", slot = 3, w = 3, h = 4 }, { uid = "S", slot = 28, w = 3, h = 4 } })
    for i = 0, 7 * 14 - 1 do assert(p.hosts[i] == want[i], "cell " .. i) end
    assert(p.hosts[98] == nil)

    assert(select(2, regrid.plan(6, 8, grid(6, 8, items), items, 5, 14)) == "target smaller than current")
    local orphan = grid(6, 8, items); orphan[47] = "X"
    assert(select(2, regrid.plan(6, 8, orphan, items, 7, 14)) == "orphan cell")
    local ghost = { { uid = "G", slot = 40, w = 1, h = 1 } }
    assert(select(2, regrid.plan(6, 8, grid(6, 8, {}), ghost, 7, 14)) == "item without cells")
    local short = grid(6, 8, items); short[47] = nil
    assert(select(2, regrid.plan(6, 8, short, items, 7, 14)) == "cells 47 vs 48")

    for bag, L in pairs(layouts) do
        local m = regrid.targets(L.tree, plan.plan(L.tree))
        for _, l in ipairs(plan.leaves(L.tree)) do
            local t = m[l.c .. "x" .. l.r]
            assert(t, bag .. " " .. l.g .. " has a target")
            local back = m[t.c .. "x" .. t.r]
            assert(not back or (back.c == t.c and back.r == t.r), bag .. " target " .. t.c .. "x" .. t.r .. " is another grid's vanilla size")
        end
    end
    local mil = regrid.targets(layouts.SC_MilitaryBackpack.tree, plan.plan(layouts.SC_MilitaryBackpack.tree))
    assert(mil["5x6"].c == 10 and mil["5x6"].r == 6 and mil["4x2"].c == 8 and mil["4x2"].r == 2)
end
for _, f in ipairs({ "main.lua", "migrate.lua" }) do
    local i = 0
    for line in io.lines(f) do
        i = i + 1
        local rebind = line:match("local%s+[%w_,%s]*%f[%w_]L%f[^%w_]") or line:match("for%s+[%w_,%s]*%f[%w_]L%f[^%w_][%w_,%s]*%sin%s")
        assert(not rebind or line == 'local L = require("log")', f .. ":" .. i .. " rebinds L, the log module")
    end
end
for _, n in ipairs({ "main.lua", "check.lua" }) do
    local f = assert(io.open(n, "rb"))
    local s = f:read("*a")
    f:close()
    for _, p in ipairs({ "LoopAsync", "ExecuteWithDelay", "ExecuteInGameThread%(%s*function" }) do
        assert(not s:find(p), n .. " runs Lua off the game thread or passes an inline callback: " .. p)
    end
end

print("selftest ok")
