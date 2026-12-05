local M = { MAX_COLS = 11, FACTOR = 2 }

local function leaves(node, out)
    if node.g then out[#out + 1] = node
    else for _, ch in ipairs(node.h or node.v) do leaves(ch, out) end end
    return out
end

local function width(node, dims)
    if node.g then return dims[node.g].c end
    local w = 0
    if node.h then for _, ch in ipairs(node.h) do w = w + width(ch, dims) end
    else for _, ch in ipairs(node.v) do w = math.max(w, width(ch, dims)) end end
    return w
end
M.width = width

function M.plan(tree)
    local ls = leaves(tree, {})
    local dims, groups, byKey = {}, {}, {}
    for _, l in ipairs(ls) do
        dims[l.g] = { c = l.c, r = l.r }
        local k = l.c .. "x" .. l.r
        if not byKey[k] then byKey[k] = { cells = l.c * l.r, c0 = l.c, names = {} }; groups[#groups + 1] = byKey[k] end
        table.insert(byKey[k].names, l.g)
    end
    table.sort(groups, function(a, b) if a.cells ~= b.cells then return a.cells > b.cells end return a.names[1] < b.names[1] end)
    local progressed = true
    while progressed do
        progressed = false
        for _, gr in ipairs(groups) do
            if dims[gr.names[1]].c + 1 <= gr.c0 * M.FACTOR then
                for _, n in ipairs(gr.names) do dims[n].c = dims[n].c + 1 end
                if width(tree, dims) <= M.MAX_COLS then progressed = true
                else for _, n in ipairs(gr.names) do dims[n].c = dims[n].c - 1 end end
            end
        end
    end
    local out = {}
    for _, l in ipairs(ls) do
        local d = dims[l.g]
        out[l.g] = { c = d.c, r = math.max(l.r, math.ceil(M.FACTOR * l.c * l.r / d.c)) }
    end
    return out
end

function M.totals(tree, plan)
    local before, after = 0, 0
    for _, l in ipairs(leaves(tree, {})) do
        before = before + l.c * l.r
        after = after + plan[l.g].c * plan[l.g].r
    end
    return before, after
end

M.leaves = function(tree) return leaves(tree, {}) end

function M.isPlanned(tree, planned, list)
    local want, got = {}, {}
    for _, l in ipairs(leaves(tree, {})) do want[#want + 1] = string.format("%dx%d", planned[l.g].c, planned[l.g].r) end
    for _, e in ipairs(list) do got[#got + 1] = string.format("%dx%d", e.c, e.r) end
    if #want ~= #got then return false end
    table.sort(want); table.sort(got)
    for i = 1, #want do if want[i] ~= got[i] then return false end end
    return true
end

function M.daTargets(tree, planned, list)
    local free = leaves(tree, {})
    if #list ~= #free then return nil end
    local out = {}
    for i, e in ipairs(list) do
        local hit
        for j, l in ipairs(free) do
            if l.c == e.c and l.r == e.r then hit = j; break end
        end
        if not hit then return nil end
        local p = planned[free[hit].g]
        out[i] = { c = p.c, r = p.r }
        table.remove(free, hit)
    end
    return out
end
return M
