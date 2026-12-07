local M = {}

local ZERO = "0:0:0:0"

function M.plan(oc, orr, hosts, items, tc, tr)
    if tc < oc or tr < orr then return nil, "target smaller than current" end
    local n = 0
    for _ in pairs(hosts) do n = n + 1 end
    if n ~= oc * orr then return nil, "cells " .. n .. " vs " .. oc * orr end
    local owned, out, slots = {}, {}, {}
    for i = 0, tc * tr - 1 do out[i] = ZERO end
    for k, it in ipairs(items) do
        local col, row = it.slot % oc, it.slot // oc
        local any = false
        for idx = 0, oc * orr - 1 do
            if hosts[idx] == it.uid then
                any = true
                owned[idx] = true
                out[(idx // oc) * tc + idx % oc] = it.uid
            end
        end
        if not any then return nil, "item without cells" end
        slots[k] = col + row * tc
    end
    for idx = 0, oc * orr - 1 do
        if hosts[idx] ~= ZERO and not owned[idx] then return nil, "orphan cell" end
    end
    return { slots = slots, hosts = out }
end

function M.targets(tree, planned)
    local m = {}
    local function walk(node)
        if node.g then m[node.c .. "x" .. node.r] = planned[node.g]
        else for _, ch in ipairs(node.h or node.v) do walk(ch) end end
    end
    walk(tree)
    return m
end

return M
