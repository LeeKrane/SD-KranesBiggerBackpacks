local plan = require("plan")
local layouts = require("layouts")
local cfg = require("config")
local L = require("log")
L.verbose = cfg.debug == true

local ASSET = "/Game/Inventory/Widgets/Equipment/Backpacks/"
local CLASS = "/Game/JigSInventory/Jigsaw/Widgets/JSIContainer.JSIContainer_C"

local plans, daBag, vanilla = {}, {}, {}
for bag, L in pairs(layouts) do
    plans[bag] = plan.plan(L.tree)
    daBag[L.da] = bag
    vanilla[bag] = {}
    for _, l in ipairs(plan.leaves(L.tree)) do vanilla[bag][l.g] = l end
end

local sigs = {}
for bag, L in pairs(layouts) do
    local d, targets = {}, {}
    for _, l in ipairs(plan.leaves(L.tree)) do
        d[#d + 1] = l.c .. "x" .. l.r
        targets[l.c .. "x" .. l.r] = plans[bag][l.g]
    end
    table.sort(d)
    sigs[table.concat(d, ",")] = { bag = bag, targets = targets }
end

local migrate = require("migrate")
local stopped = false

local warned = {}

local log = L.info

local function warnOnce(key, m)
    if not warned[key] then warned[key] = true; log(m) end
end

local function patchBag(bag, grids)
    local L, p = layouts[bag], plans[bag]
    local nVanilla, nPlanned, n = 0, 0, 0
    for g, v in pairs(vanilla[bag]) do
        n = n + 1
        local w = grids[g]
        if not w then return end
        local c, r = w.NumberOfColumns, w.NumberOfRows
        if c == v.c and r == v.r then nVanilla = nVanilla + 1
        elseif c == p[g].c and r == p[g].r then nPlanned = nPlanned + 1 end
    end
    if nPlanned == n then return end
    if nVanilla ~= n then warnOnce("w" .. bag, "skip " .. bag .. ": grids are neither all vanilla nor all planned, left unchanged"); return end
    for g, w in pairs(grids) do w.NumberOfColumns, w.NumberOfRows = p[g].c, p[g].r end
    local back = {}
    for g, w in pairs(grids) do back[#back + 1] = string.format("%s=%sx%s", g, w.NumberOfColumns, w.NumberOfRows) end
    table.sort(back)
    log(bag .. " -> " .. table.concat(back, " "))
end

local function patchDA(da)
    local dn = da:GetFullName():match("/(DA_[%w_]+)%.DA_")
    local bag = dn and daBag[dn]
    if not bag then return end
    local dims, list = da.ContainerDimensions, {}
    for i = 1, #dims do list[i] = { c = dims[i].X, r = dims[i].Y } end
    if plan.isPlanned(layouts[bag].tree, plans[bag], list) then return end
    local t = plan.daTargets(layouts[bag].tree, plans[bag], list)
    if not t then warnOnce("d" .. dn, "skip " .. dn .. ": dimensions do not match the layout table, left unchanged"); return end
    for i = 1, #t do dims[i].X, dims[i].Y = t[i].c, t[i].r end
    local back = {}
    for i = 1, #t do back[i] = da.ContainerDimensions[i].X .. "x" .. da.ContainerDimensions[i].Y end
    log(dn .. " -> " .. table.concat(back, ","))
end

local function guarded(f, ...)
    local ok, e = pcall(f, ...)
    if not ok then log("error: " .. tostring(e)) end
end

local function scan(withMigrate)
    local groups = {}
    for _, w in ipairs(FindAllOf("JSIContainer_C") or {}) do
        if w:IsValid() then
            local name = w:GetFullName()
            if name:find(ASSET, 1, true) then
                local bag, grid = name:match("(SC_[%w_]+)%.SC_[%w_]+_C:WidgetTree%.([%w_]+)$")
                if bag and vanilla[bag] and vanilla[bag][grid] then
                    groups[bag] = groups[bag] or {}
                    groups[bag][grid] = w
                end
            end
        end
    end
    for bag, grids in pairs(groups) do guarded(patchBag, bag, grids) end
    for _, da in ipairs(FindAllOf("JigsawItem_DataAsset_C") or {}) do
        if da:IsValid() then guarded(patchDA, da) end
    end
    if withMigrate and not stopped then
        local ok, r = pcall(migrate.run, sigs)
        if not ok then log("error: " .. tostring(r)) elseif r == "stop" then stopped = true; log("migration stopped: restart the game and restore your save") end
    end
end

NotifyOnNewObject(CLASS, function(w)
    local name = w:GetFullName()
    if name:find(ASSET, 1, true) then L.debug("new bag widget " .. name); guarded(scan) end
end)

LoopAsync(cfg.ScanMs, function()
    ExecuteInGameThread(function() guarded(scan, true) end)
    return false
end)

pcall(require, "check")
log("loaded" .. (L.verbose and ", debug logging on" or ""))
