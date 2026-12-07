local M = {}

local ZERO = "0:0:0:0"
local seen = {}

local L = require("log")
local log = L.info
local function g4(g) return string.format("%s:%s:%s:%s", g.A, g.B, g.C, g.D) end

local function propName(st, prefix)
    local r
    st:ForEachProperty(function(p) local n = p:GetFName():ToString(); if n:find("^" .. prefix) then r = n end end)
    return r
end

local function names(cp)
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
                ist:ForEachProperty(function(s)
                    if s:GetFName():ToString() == n.sub then n.subuid = propName(s:GetInner():GetStruct(), "UniqueID") end
                end)
            elseif qn == n.slots then
                n.host = propName(q:GetInner():GetStruct(), "HostingUID")
            end
        end)
    end)
    for _, k in ipairs({ "cols", "rows", "ruid", "items", "slots", "uid", "slot", "isc", "sub", "subuid", "host" }) do
        if not n[k] then return nil, k end
    end
    return n
end

local function find(cp, n, key)
    local live = cp.MainJigContainers
    for j = 1, #live do if g4(live[j][n.ruid]) == key then return j end end
end

local function prepare(cp, n, j, tc, tr)
    local c = cp.MainJigContainers[j]
    local oc, orr = c[n.cols], c[n.rows]
    if tc < oc or tr < orr then return nil, "target smaller than current" end
    local arr = c[n.slots]
    if #arr ~= oc * orr then return nil, "cells " .. #arr .. " vs " .. oc * orr end
    local old = {}
    for i = 1, #arr do old[i - 1] = g4(arr[i][n.host]) end
    local its, owned, nonzero = {}, {}, 0
    local items = c[n.items]
    for k = 1, #items do
        local u = items[k][n.uid]
        local it = { uid = g4(u), a = u.A, b = u.B, c = u.C, d = u.D, slot = items[k][n.slot], fp = {} }
        for idx = 0, oc * orr - 1 do
            if old[idx] == it.uid then
                it.fp[#it.fp + 1] = { idx % oc - it.slot % oc, idx // oc - it.slot // oc }
                owned[idx] = true
            end
        end
        if #it.fp == 0 then return nil, "item without cells" end
        its[k] = it
    end
    for idx = 0, oc * orr - 1 do
        if old[idx] ~= ZERO then
            nonzero = nonzero + 1
            if not owned[idx] then return nil, "orphan cell" end
        end
    end
    return { key = g4(c[n.ruid]), oc = oc, orr = orr, tc = tc, tr = tr, old = old, its = its, nonzero = nonzero }
end

local function apply(cp, n, s)
    local j = find(cp, n, s.key)
    if not j then return false, "grid vanished" end
    local g = cp.MainJigContainers[j][n.ruid]
    local ok, err = pcall(function() cp:ServerFuncExpandContainer({ A = g.A, B = g.B, C = g.C, D = g.D }, s.tc - s.oc, s.tr - s.orr) end)
    j = find(cp, n, s.key)
    if not j then return false, "grid vanished after expand", true end
    local c = cp.MainJigContainers[j]
    local arr = c[n.slots]
    local nc, nr = c[n.cols], c[n.rows]
    if not ok or nc ~= s.tc or nr ~= s.tr or #arr ~= nc * nr then
        return false, string.format("expand failed (ok=%s %s) now %dx%d cells=%d", tostring(ok), tostring(err or ""), nc, nr, #arr), true
    end
    local newItems = c[n.items]
    if #newItems ~= #s.its then return false, "item count changed by expand", true end
    for i = 1, #arr do local h = arr[i][n.host]; h.A = 0; h.B = 0; h.C = 0; h.D = 0 end
    for k = 1, #s.its do
        local it = s.its[k]
        if g4(newItems[k][n.uid]) ~= it.uid then return false, "item order changed by expand", true end
        local col, row = it.slot % s.oc, it.slot // s.oc
        newItems[k][n.slot] = col + row * nc
        for _, o in ipairs(it.fp) do
            local h = arr[(row + o[2]) * nc + (col + o[1]) + 1][n.host]
            h.A = it.a; h.B = it.b; h.C = it.c; h.D = it.d
        end
    end
    local bad, nnz = 0, 0
    for idx = 0, s.oc * s.orr - 1 do
        if g4(arr[(idx // s.oc) * nc + idx % s.oc + 1][n.host]) ~= s.old[idx] then bad = bad + 1 end
    end
    for i = 1, #arr do if g4(arr[i][n.host]) ~= ZERO then nnz = nnz + 1 end end
    for k = 1, #s.its do
        local want = (s.its[k].slot % s.oc) + (s.its[k].slot // s.oc) * nc
        if newItems[k][n.slot] ~= want then bad = bad + 1 end
    end
    if bad > 0 or nnz ~= s.nonzero then return false, string.format("verify failed mismatches=%d nonzero %d vs %d", bad, nnz, s.nonzero), true end
    return true, string.format("%dx%d -> %dx%d items=%d", s.oc, s.orr, nc, nr, #newItems)
end

local function once(key, msg)
    if not seen[key] then seen[key] = true; log(msg) end
end

function M.run(sigs)
    for _, cp in ipairs(FindAllOf("BP_JigComponent_C") or {}) do
        local o = cp:IsValid() and cp:GetOwner()
        if o and o:IsValid() and o:GetFullName():find("BP_PlayerCharacter_C", 1, true) and not o:GetFullName():find("Default__", 1, true) then
            local okA, auth = pcall(function() return o:HasAuthority() end)
            if not okA then once("auth", "migrate: HasAuthority unavailable, migration disabled: " .. tostring(auth)); return end
            if auth == true then
                local n, missing = names(cp)
                if not n then once("field" .. tostring(missing), "migrate: field not found: " .. tostring(missing)); return end
                local live = cp.MainJigContainers
                local byUid = {}
                for j = 1, #live do byUid[g4(live[j][n.ruid])] = j end
                local todo = {}
                for j = 1, #live do
                    local items = live[j][n.items]
                    for k = 1, #items do
                        local it = items[k]
                        local subs = it[n.sub]
                        if it[n.isc] and #subs > 0 then
                            local js, dims, dims0, okAll = {}, {}, {}, true
                            for s = 1, #subs do
                                local sj = byUid[g4(subs[s][n.subuid])]
                                if not sj then okAll = false; break end
                                js[#js + 1] = sj
                                dims[#dims + 1] = live[sj][n.cols] .. "x" .. live[sj][n.rows]
                                dims0[#dims0 + 1] = dims[#dims]
                            end
                            if okAll then
                                table.sort(dims)
                                local sig = sigs[table.concat(dims, ",")]
                                if sig then
                                    todo[#todo + 1] = { sig = sig, js = js, dims = dims0 }
                                    local ck = "c" .. sig.bag .. table.concat(dims0, ",")
                                    if not seen[ck] then seen[ck] = true; L.debug("candidate " .. sig.bag .. " grids " .. table.concat(dims0, ",")) end
                                end
                            end
                        end
                    end
                end
                for _, t in ipairs(todo) do
                    local states, failed = {}, nil
                    for i, sj in ipairs(t.js) do
                        local tgt = t.sig.targets[t.dims[i]]
                        if not tgt then failed = "no target for " .. t.dims[i]; break end
                        local okp, s, msg = pcall(prepare, cp, n, sj, tgt.c, tgt.r)
                        if not okp then failed = tostring(s); break end
                        if not s then failed = msg; break end
                        states[#states + 1] = s
                    end
                    if failed then
                        once(t.sig.bag .. failed, "migrate " .. t.sig.bag .. ": SKIP " .. failed)
                    else
                        for _, s in ipairs(states) do
                            local okp, ok, msg, fatal = pcall(apply, cp, n, s)
                            if not okp then ok, msg, fatal = false, tostring(ok), true end
                            log(string.format("migrate %s: %s %s", t.sig.bag, ok and "ok" or "FAILED", msg))
                            if fatal then return "stop" end
                        end
                    end
                end
            end
        end
    end
end

return M
