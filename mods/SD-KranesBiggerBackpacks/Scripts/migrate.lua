local M = {}

local regrid = require("regrid")
local L = require("log")

local ZERO = "0:0:0:0"
local DA_PATTERN = "/(DA_[%w_]+)%.DA_"

local S = {}

M.log = L.info
local function g4(g) return string.format("%s:%s:%s:%s", g.A, g.B, g.C, g.D) end

local function propName(st, prefix)
    local r
    st:ForEachProperty(function(p) local n = p:GetFName():ToString(); if n:find("^" .. prefix) then r = n end end)
    return r
end

function M.names(cp)
    local n = {}
    cp:GetClass():ForEachProperty(function(p)
        if p:GetFName():ToString() ~= "MainJigContainers" then return end
        local gst = p:GetInner():GetStruct()
        n.cols = propName(gst, "Columns")
        n.rows = propName(gst, "Rows")
        n.ruid = propName(gst, "ReplicationUID")
        n.items = propName(gst, "ContainerItems")
        n.slots = propName(gst, "ContainerSlots")
        gst:ForEachProperty(function(q)
            local qn = q:GetFName():ToString()
            if qn == n.items then
                local ist = q:GetInner():GetStruct()
                n.uid = propName(ist, "UniqueServerID")
                n.slot = propName(ist, "SlotIndex")
                n.isc = propName(ist, "IsContainer")
                n.sub = propName(ist, "SubContainers")
                n.info = propName(ist, "ItemInfo_")
                n.rot = propName(ist, "Rotated_")
                ist:ForEachProperty(function(s)
                    local sn = s:GetFName():ToString()
                    if sn == n.sub then n.subuid = propName(s:GetInner():GetStruct(), "UniqueID")
                    elseif sn == n.info then n.id = propName(s:GetStruct(), "ItemID_") end
                end)
            elseif qn == n.slots then
                local sst = q:GetInner():GetStruct()
                n.host = propName(sst, "HostingUID")
                n.cidx = propName(sst, "Index")
                n.ccol = propName(sst, "Column")
                n.crow = propName(sst, "Row")
            end
        end)
    end)
    for _, k in ipairs({ "cols", "rows", "ruid", "items", "slots", "uid", "slot", "isc", "sub", "subuid", "host", "info", "id", "cidx", "ccol", "crow" }) do
        if not n[k] then return nil, k end
    end
    return n
end

local function find(live, n, key)
    for j = 1, #live do if g4(live[j][n.ruid]) == key then return j end end
end

local function order(cp, n)
    local r, live = {}, cp.MainJigContainers
    for j = 1, #live do r[j] = g4(live[j][n.ruid]) end
    return table.concat(r, ",")
end

local function daName(it, n)
    local ok, name = pcall(function() return it[n.info][n.id]:GetFullName() end)
    if not ok then return nil, tostring(name) end
    return name and name:match(DA_PATTERN)
end

local function prepare(c, n, tc, tr)
    local oc, orr = c[n.cols], c[n.rows]
    local arr = c[n.slots]
    local hosts = {}
    for i = 1, #arr do hosts[i - 1] = g4(arr[i][n.host]) end
    local its, raw = {}, {}
    local items = c[n.items]
    for k = 1, #items do
        local u = items[k][n.uid]
        its[k] = { uid = g4(u), slot = items[k][n.slot] }
        raw[its[k].uid] = { A = u.A, B = u.B, C = u.C, D = u.D }
    end
    local p, err = regrid.plan(oc, orr, hosts, its, tc, tr)
    if not p then return nil, err end
    return { key = g4(c[n.ruid]), oc = oc, orr = orr, tc = tc, tr = tr, its = its, raw = raw, p = p }
end

local function write(c, n, s, cells)
    local arr = c[n.slots]
    for i = 1, #arr do
        local cell = arr[i]
        if cells then cell[n.cidx] = i - 1; cell[n.ccol] = (i - 1) % s.tc; cell[n.crow] = (i - 1) // s.tc end
        local h, want = cell[n.host], s.p.hosts[i - 1]
        local r = s.raw[want]
        if r then h.A, h.B, h.C, h.D = r.A, r.B, r.C, r.D else h.A, h.B, h.C, h.D = 0, 0, 0, 0 end
    end
    local items = c[n.items]
    for k = 1, #s.its do items[k][n.slot] = s.p.slots[k] end
    local bad = 0
    for i = 1, #arr do if g4(arr[i][n.host]) ~= s.p.hosts[i - 1] then bad = bad + 1 end end
    for k = 1, #s.its do if items[k][n.slot] ~= s.p.slots[k] then bad = bad + 1 end end
    return bad
end

local function apply(cp, n, s)
    local j = find(cp.MainJigContainers, n, s.key)
    if not j then return false, "grid vanished" end
    local g = cp.MainJigContainers[j][n.ruid]
    local ok, err = pcall(function() cp:ServerFuncExpandContainer({ A = g.A, B = g.B, C = g.C, D = g.D }, s.tc - s.oc, s.tr - s.orr) end)
    j = find(cp.MainJigContainers, n, s.key)
    if not j then return false, "grid vanished after expand", true end
    local c = cp.MainJigContainers[j]
    local arr = c[n.slots]
    local nc, nr = c[n.cols], c[n.rows]
    if not ok or nc ~= s.tc or nr ~= s.tr or #arr ~= nc * nr then
        return false, string.format("expand failed (ok=%s %s) now %dx%d cells=%d", tostring(ok), tostring(err or ""), nc, nr, #arr), true
    end
    local items = c[n.items]
    if #items ~= #s.its then return false, "item count changed by expand", true end
    for k = 1, #s.its do
        if g4(items[k][n.uid]) ~= s.its[k].uid then return false, "item order changed by expand", true end
    end
    local bad = write(c, n, s, false)
    if bad > 0 then return false, "verify failed mismatches=" .. bad, true end
    s.uids = {}
    for k = 1, #items do s.uids[k] = s.its[k].uid end
    return true, string.format("%dx%d -> %dx%d items=%d", s.oc, s.orr, nc, nr, #items)
end

function M.remap(arr, n, bags, ready, log, dbg)
    local done, by = 0, {}
    for j = 1, #arr do by[g4(arr[j][n.ruid])] = j end
    for j = 1, #arr do
        local items = arr[j][n.items]
        for k = 1, #items do
            local it = items[k]
            local da = it[n.isc] and daName(it, n)
            local m = da and bags[da]
            if m and ready(da) then
                local subs = it[n.sub]
                for q = 1, #subs do
                    local key = g4(subs[q][n.subuid])
                    local gj = by[key]
                    local c = gj and arr[gj]
                    local t = c and m[c[n.cols] .. "x" .. c[n.rows]]
                    if t and (t.c ~= c[n.cols] or t.r ~= c[n.rows]) then
                        local s, err = prepare(c, n, t.c, t.r)
                        if not s then
                            log("load " .. da .. " grid " .. key .. " left unchanged: " .. err)
                        else
                            local cells = c[n.slots]
                            for i = #cells + 1, t.c * t.r do cells[i] = {} end
                            if #cells ~= t.c * t.r then
                                log("load " .. da .. " grid " .. key .. " could not grow, left unchanged")
                            else
                                c[n.cols], c[n.rows] = t.c, t.r
                                local bad = write(c, n, s, true)
                                done = done + 1
                                local msg = "load " .. da .. " " .. s.oc .. "x" .. s.orr .. " -> " .. t.c .. "x" .. t.r
                                if bad > 0 then log(msg .. " verify mismatches=" .. bad) else dbg(msg) end
                            end
                        end
                    end
                end
            end
        end
    end
    return done
end

local function component(cx, cp, n, full)
    local log, once = cx.log, cx.once
    local class = full:match("^(%S+)")
    local pending = false
    local live = cp.MainJigContainers
    local todo = {}
    for j = 1, #live do
        local items = live[j][n.items]
        for k = 1, #items do
            local it = items[k]
            if it[n.isc] and #it[n.sub] > 0 then
                local da, err = daName(it, n)
                if err then
                    pending = true
                    once("unreadable" .. err, "item data asset unreadable: " .. err)
                elseif da and cx.bags[da] then
                    local subs = it[n.sub]
                    for q = 1, #subs do todo[#todo + 1] = { da = da, m = cx.bags[da], key = g4(subs[q][n.subuid]) } end
                end
            end
        end
    end
    cx.tracked = cx.tracked + #todo
    if cx.debug then cx.dbg("visit " .. class .. " grids=" .. #live .. " tracked=" .. #todo .. " pending=" .. tostring(pending)) end
    for _, t in ipairs(todo) do
        local tag = " owner=" .. class .. " grid=" .. t.key
        local j = find(cp.MainJigContainers, n, t.key)
        if not j then
            pending = true
            once("missing" .. t.key, "grid missing for " .. t.da .. tag)
        else
            local c = cp.MainJigContainers[j]
            local cc, cr = c[n.cols], c[n.rows]
            local tg = t.m[cc .. "x" .. cr]
            local done = false
            for _, v in pairs(t.m) do if v.c == cc and v.r == cr then done = true end end
            if done then
            elseif not tg then
                once("skip" .. t.da .. cc .. "x" .. cr, "skip " .. t.da .. " " .. cc .. "x" .. cr .. tag)
            elseif cx.one and cx.migrated and not (cx.till and os.clock() < cx.till) then
                pending = true
            else
                local before = order(cp, n)
                local okp, s, msg = pcall(prepare, c, n, tg.c, tg.r)
                if not okp then s, msg = nil, tostring(s) end
                if not s then
                    pending = true
                    once("fail" .. t.key, "migrate " .. t.da .. " FAILED " .. tostring(msg) .. tag)
                else
                    cx.migrated = true
                    if cx.extra and not cx.till then cx.till = os.clock() + cx.extra / 1000 end
                    local okA, ok, m, fatal = pcall(apply, cp, n, s)
                    if not okA then ok, m, fatal = false, tostring(ok), true end
                    if ok then
                        log("migrate " .. t.da .. " ok " .. m .. tag)
                    else
                        cx.failed = true
                        once("applyfail" .. t.key .. m, "migrate " .. t.da .. " FAILED " .. m .. tag)
                    end
                    if ok and not n.rot then once("norot", "rotation field not found, open windows refresh on reload") end
                    if ok and s.uids and n.rot then cx.st.q[#cx.st.q + 1] = { cp = cp, n = n, key = t.key, uids = s.uids, pass = 1, k = 1 } end
                    if fatal then return "stop" end
                    if not ok then pending = true end
                    if ok then cx.dbg("order " .. (order(cp, n) == before and "kept" or "changed") .. " in " .. class) end
                end
            end
        end
    end
    return pending
end

local function sig(cp, n)
    local live, t = cp.MainJigContainers, 0
    local u = 0
    for j = 1, #live do local c = live[j]; t = t + c[n.cols] * c[n.rows]; u = u + c[n.ruid].A end
    return #live .. ":" .. t .. ":" .. u
end

local function ctx(opts)
    local st = opts.state or S
    st.seen = st.seen or {}
    st.clean = st.clean or {}
    local log = opts.log or M.log
    st.q = st.q or {}
    local cx = { st = st, log = log, comps = 0, tracked = 0, names = opts.names or M.names, bags = opts.bags or {} }
    function cx.once(key, msg) if not st.seen[key] then st.seen[key] = true; log(msg) end end
    cx.debug = opts.debug == true
    function cx.dbg(msg) if cx.debug then log("debug: " .. msg) end end
    return cx
end

local function visit(cx, cp)
    if not cp:IsValid() then return "gone" end
    local st = cx.st
    local n, missing = st.n, nil
    if not n then
        n, missing = cx.names(cp)
        st.n = n
    end
    if not n then cx.once("field" .. tostring(missing), "field not found: " .. tostring(missing)); return "halt" end
    local addr = cp:GetAddress()
    local s = sig(cp, n)
    if st.clean[addr] == s then return end
    st.clean[addr] = nil
    local o = cp:GetOwner()
    if not (o and o:IsValid()) then return end
    local full = o:GetFullName()
    if full:find("Default__", 1, true) or full:find("REINST_", 1, true) or full:find("SKEL_", 1, true) then st.clean[addr] = s; return end
    local okA, auth = pcall(function() return o:HasAuthority() end)
    if not okA then cx.once("auth", "HasAuthority unavailable, migration disabled: " .. tostring(auth)); return "halt" end
    if auth ~= true then st.clean[addr] = s; return end
    cx.comps = cx.comps + 1
    local okC, r = pcall(component, cx, cp, n, full)
    if not okC then cx.once("err" .. tostring(r), "error: " .. tostring(r)); return end
    if r == "stop" then return "stop" end
    if not r then st.clean[addr] = sig(cp, n) end
end

local function drain(cx, ms)
    local st = cx.st
    local t0 = os.clock()
    while #st.q > 0 do
        local e = st.q[1]
        local n = e.n
        local ok, done = pcall(function()
            if not e.cp:IsValid() then return true end
            local j = find(e.cp.MainJigContainers, n, e.key)
            if not j then return true end
            local c = e.cp.MainJigContainers[j]
            local items, want = c[n.items], e.uids[e.k]
            for k = 1, #items do
                local it = items[k]
                local u = it[n.uid]
                if g4(u) == want then
                    local g = c[n.ruid]
                    e.cp:HandleClientMoveItemToIndex({ A = u.A, B = u.B, C = u.C, D = u.D }, { A = g.A, B = g.B, C = g.C, D = g.D }, it[n.slot], n.rot ~= nil and it[n.rot] == true)
                    break
                end
            end
            e.k = e.k + 1
            if e.k > #e.uids then e.k, e.pass = 1, e.pass + 1 end
            return e.pass > 2
        end)
        if not ok then cx.once("drain" .. tostring(done), "window refresh failed: " .. tostring(done)) end
        if not ok or done then
            table.remove(st.q, 1)
            cx.dbg("window refresh done grid=" .. e.key .. " items=" .. #e.uids .. " ok=" .. tostring(ok) .. " queue=" .. #st.q)
        end
        if ms and (os.clock() - t0) * 1000 >= ms then return end
    end
end

local function summary(cx)
    cx.dbg("cycle done: " .. cx.comps .. " components visited, " .. cx.tracked .. " tracked grids")
    if cx.tracked > 0 then cx.once("scan", "scan: " .. cx.comps .. " components, " .. cx.tracked .. " tracked grids") end
end

local function early(cx, opts, now)
    local st = cx.st
    st.pw = st.pw or {}
    for _, pawn in ipairs(opts.pawns or {}) do
        local p = st.pw[pawn]
        if not p then
            p = { first = now }
            st.pw[pawn] = p
        end
        if not p.cp and now - p.first <= 120 then
            local ok, cp = pcall(function() return pawn:IsValid() and pawn:GetComponentByClass(opts.jig) end)
            p.cp = ok and cp and cp:IsValid() and cp or nil
            if cx.debug then cx.dbg("pawn component " .. (p.cp and "found" or "missing: " .. tostring(cp))) end
        end
        if p.cp and now - p.first <= 120 then
            local function psig()
                if not p.cp:IsValid() then p.first = -math.huge; error("pawn component gone") end
                local n = st.n or cx.names(p.cp)
                if not n then p.first = -math.huge; error("field names unresolved") end
                st.n = n
                local live, k = p.cp.MainJigContainers, 0
                for j = 1, #live do k = k + #live[j][n.items] end
                return sig(p.cp, n) .. ":" .. k
            end
            local ok, s = pcall(psig)
            if not ok then
                p.since = now
                cx.dbg("pawn data unreadable: " .. tostring(s))
            elseif s ~= p.sig then
                cx.dbg("pawn data changed " .. tostring(p.sig) .. " -> " .. s)
                p.sig, p.since, p.skip = s, now, nil
            elseif p.skip or (now - p.since >= 1 and p.done ~= s) then
                p.skip = nil
                cx.migrated = false
                cx.extra = opts.extra_ms or 8
                local okV, r = pcall(visit, cx, p.cp)
                cx.extra, cx.till = nil, nil
                if okV and r == "stop" then return "stop" end
                if cx.migrated then
                    local okS, s2 = pcall(psig)
                    p.sig, p.skip = okS and s2 or nil, (okS and not cx.failed) or nil
                    return true
                end
                local okA, a = pcall(function() return p.cp:GetAddress() end)
                if okV and okA and st.clean[a] then p.done = s else p.since = now end
                cx.dbg("pawn visit " .. (okV and tostring(r) or "error " .. tostring(r)) .. " clean=" .. tostring(p.done == s))
            end
        end
    end
end

function M.step(opts)
    local cx = ctx(opts)
    local st = cx.st
    local now = opts.now or os.time()
    st.added = st.added or {}
    drain(cx, opts.drain_ms or 12)
    cx.one = true
    local e = early(cx, opts, now)
    if e then return e == "stop" and "stop" or nil end
    if not st.list or st.i > #st.list then
        if st.at and now - st.at < (opts.interval or 15) then return end
        if not opts.watch or not st.known or now - (st.full_at or 0) >= (opts.full or 300) then
            st.known = (opts.find_all or FindAllOf)("BP_JigComponent_C") or {}
            st.full_at = now
            st.added = {}
        else
            local kept = {}
            for _, cp in ipairs(st.added) do kept[#kept + 1] = cp end
            for _, cp in ipairs(st.known) do if not st.gone or not st.gone[cp] then kept[#kept + 1] = cp end end
            st.known = kept
            st.added = {}
        end
        st.gone = {}
        st.list, st.i, st.at = st.known, 1, now
        cx.dbg("cycle start: " .. #st.known .. " components, queue=" .. #st.q)
        st.cx = { comps = 0, tracked = 0 }
    end
    cx.comps, cx.tracked = st.cx.comps, st.cx.tracked
    cx.one = true
    local last = math.min(#st.list, st.i + (opts.budget or 50) - 1)
    for i = st.i, last do
        local cp = st.list[i]
        local comps, tracked = cx.comps, cx.tracked
        local okV, r = pcall(visit, cx, cp)
        if cx.migrated and not (okV and r == "stop") then
            local okD, a = pcall(function() return cp:GetAddress() end)
            if okD and st.clean[a] then
                st.i = i + 1
                st.cx.comps, st.cx.tracked = cx.comps, cx.tracked
                if st.i > #st.list then summary(cx) end
            else
                st.i = i
                st.cx.comps, st.cx.tracked = comps, tracked
            end
            return
        end
        if okV and r == "gone" then st.gone[cp] = true end
        if okV and r == "stop" then return "stop" end
        if okV and r == "halt" then st.i = #st.list + 1; return end
    end
    st.i = last + 1
    st.cx.comps, st.cx.tracked = cx.comps, cx.tracked
    if st.i > #st.list then summary(cx) end
end

return M
