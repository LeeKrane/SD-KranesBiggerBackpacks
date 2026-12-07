local plan = require("plan")
local regrid = require("regrid")
local layouts = require("layouts")
local cfg = require("config")
local L = require("log")
L.verbose = cfg.debug == true

local ASSET = "/Game/Inventory/Widgets/Equipment/Backpacks/"
local CLASS = "/Game/JigSInventory/Jigsaw/Widgets/JSIContainer.JSIContainer_C"

local plans, daBag, vanilla = {}, {}, {}
for bag, lay in pairs(layouts) do
    plans[bag] = plan.plan(lay.tree)
    daBag[lay.da] = bag
    vanilla[bag] = {}
    for _, l in ipairs(plan.leaves(lay.tree)) do vanilla[bag][l.g] = l end
end

local bags = {}
for bag, lay in pairs(layouts) do bags[lay.da] = regrid.targets(lay.tree, plans[bag]) end

local migrate = require("migrate")
local stopped = false

local warned = {}

local log = L.info

local function warnOnce(key, m)
    if not warned[key] then warned[key] = true; log(m) end
end

local function patchBag(bag, grids)
    local p = plans[bag]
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
    if nVanilla ~= n then L.debug("skip " .. bag .. ": grids are neither all vanilla nor all planned, retry"); return end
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
    if not t then L.debug("skip " .. dn .. ": dimensions do not match the layout table, retry"); return end
    for i = 1, #t do dims[i].X, dims[i].Y = t[i].c, t[i].r end
    local back = {}
    for i = 1, #t do back[i] = da.ContainerDimensions[i].X .. "x" .. da.ContainerDimensions[i].Y end
    log(dn .. " -> " .. table.concat(back, ","))
end

local function guarded(f, ...)
    local ok, e = pcall(f, ...)
    if not ok then log("error: " .. tostring(e)) end
end

local function scan()
    local groups = {}
    for _, w in ipairs(FindAllOf("JSIContainer_C") or {}) do
        if w:IsValid() then
            local name = w:GetFullName()
            if type(name) == "string" and name:find(ASSET, 1, true) then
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
end

local DA_PATH = "/Game/Inventory/Items/DataAssets/Equipment/Backpacks/"

local function readyDAs()
    local ready = {}
    for bag, lay in pairs(layouts) do
        local path = DA_PATH .. lay.da .. "." .. lay.da
        local ok, da = pcall(function()
            local o = StaticFindObject(path)
            if not (o and o:IsValid()) then o = LoadAsset(path) end
            return o and o:IsValid() and o or nil
        end)
        if ok and da then
            guarded(patchDA, da)
            local okD, list = pcall(function()
                local dims, t = da.ContainerDimensions, {}
                for i = 1, #dims do t[i] = { c = dims[i].X, r = dims[i].Y } end
                return t
            end)
            ready[lay.da] = okD and plan.isPlanned(lay.tree, plans[bag], list) or nil
        end
        if not ready[lay.da] then warnOnce("r" .. lay.da, "load: " .. lay.da .. " not patched, its saved bags are left unchanged") end
    end
    return function(da) return ready[da] == true end
end

local function remapLoad(arrays)
    local n = migrate.names(arrays.cp)
    if not n then warnOnce("lnames", "load: inventory fields not found, saved bags are left unchanged"); return end
    local ready = readyDAs()
    local total = 0
    for _, arr in ipairs(arrays) do total = total + migrate.remap(arr, n, bags, ready, log, L.debug) end
    if total > 0 then log("load: resized " .. total .. " bag grids in " .. #arrays .. " saves") end
end

local JIG = "/Game/JigSInventory/Jigsaw/Components/BP_JigComponent.BP_JigComponent_C"
local hooked = false

local function hookLoad()
    if hooked then return end
    local ok1 = pcall(RegisterHook, JIG .. ":InitNoStartingItems", function(ctx)
        guarded(function()
            local cp = ctx:get()
            local o = cp:GetOwner()
            if not (o and o:IsValid() and o:GetFullName():find("BP_PlayerCharacter_C", 1, true)) then return end
            local arrays = { cp = cp }
            for _, s in ipairs(FindAllOf("Save_Player_C") or {}) do
                if s:IsValid() then arrays[#arrays + 1] = s.MainJigContainers end
            end
            remapLoad(arrays)
        end)
    end)
    local ok2 = pcall(RegisterHook, JIG .. ":SERVER_LoadSaveDataFromClientSide", function(ctx, conts)
        guarded(function() remapLoad({ cp = ctx:get(), conts:get() }) end)
    end)
    hooked = ok1 and ok2
    if hooked then L.debug("load hooks registered") end
end

NotifyOnNewObject(CLASS, function(w)
    local name = w:GetFullName()
    if type(name) == "string" and name:find(ASSET, 1, true) then L.debug("new bag widget " .. name); guarded(scan) end
end)

LoopAsync(cfg.ScanMs, function()
    ExecuteInGameThread(function() guarded(scan); guarded(hookLoad) end)
    return false
end)

local st = { added = {} }
local pawns = {}
local jig
pcall(NotifyOnNewObject, "/Game/Blueprints/BP_PlayerCharacter.BP_PlayerCharacter_C", function(o)
    pawns[#pawns + 1] = o
end)

local watch = pcall(NotifyOnNewObject, JIG, function(o)
    st.added[#st.added + 1] = o
end)

if not pcall(RegisterLoadMapPreHook, function()
    st, pawns, jig = { added = {} }, {}, nil
end) then
    log("load-map hook unavailable, loading another save can crash")
end

LoopAsync(250, function()
    ExecuteInGameThread(function()
        if stopped then return end
        if #pawns > 0 and not jig then
            local ok, c = pcall(function()
                local c = StaticFindObject(JIG)
                return c and c:IsValid() and c or nil
            end)
            if ok and c then jig = c else pawns = {} end
        end
        local ok, r = pcall(migrate.step, { state = st, watch = watch, pawns = pawns, jig = jig, bags = bags, debug = L.verbose })
        if not ok then warnOnce("step" .. tostring(r), "error: " .. tostring(r))
        elseif r == "stop" then stopped = true; log("migration stopped: restart the game and restore your save") end
    end)
    return stopped
end)

pcall(require, "check")
log("loaded" .. (L.verbose and ", debug logging on" or ""))
