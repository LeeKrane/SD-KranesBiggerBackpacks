local F_COLS = "Columns_4_1D84448048078D988999ABA138CE1809"
local F_ROWS = "Rows_6_78B4BC5B449017D63758E79844375AE9"
local F_RUID = "ReplicationUID_23_EB27D09649B6E02591DCA98708B06332"
local F_ITEMS = "ContainerItems_16_16E3D87B4C0AC5D6C9C861B96B5ABA8B"

local L = require("log")
local function log(m) L.info("check: " .. m) end
local function g4(g) return string.format("%s:%s:%s:%s", g.A, g.B, g.C, g.D) end

local function dump()
    local comp
    for _, cp in ipairs(FindAllOf("BP_JigComponent_C") or {}) do
        local o = cp:IsValid() and cp:GetOwner()
        if o and o:IsValid() and o:GetFullName():find("BP_PlayerCharacter_C", 1, true) and not o:GetFullName():find("Default__", 1, true) then comp = cp; break end
    end
    if not comp then log("no player component"); return end
    local live = comp.MainJigContainers
    local n = 0
    for _, sc in ipairs(FindAllOf("BP_MainSpecialContainer_C") or {}) do
        local name = sc:IsValid() and sc:GetFullName() or ""
        if name:find(".CBackpack.", 1, true) and name:find("BP_Inventory_C", 1, true) then
            local all = sc.AllContainers
            for i = 1, #all do
                local w = all[i]
                if not w:IsValid() then goto continue end
                local key = g4(w.ContainerID)
                for j = 1, #live do
                    if g4(live[j][F_RUID]) == key then
                        n = n + 1
                        local c = live[j]
                        log(string.format("%s widget %sx%s server %sx%s items=%d %s", w:GetFName():ToString(), w.NumberOfColumns, w.NumberOfRows, c[F_COLS], c[F_ROWS], #c[F_ITEMS],
                            (w.NumberOfColumns == c[F_COLS] and w.NumberOfRows == c[F_ROWS]) and "MATCH" or "MISMATCH"))
                    end
                end
                ::continue::
            end
        end
    end
    log("grids checked: " .. n)
end

local function dumpGuarded() local ok, e = pcall(dump); if not ok then log("error: " .. tostring(e)) end end
local function onDumpKey() ExecuteInGameThread(dumpGuarded) end
RegisterKeyBind(Key.F8, { ModifierKey.CONTROL }, onDumpKey)

