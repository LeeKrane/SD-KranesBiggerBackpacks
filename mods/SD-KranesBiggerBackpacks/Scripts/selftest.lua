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
print("selftest ok")
