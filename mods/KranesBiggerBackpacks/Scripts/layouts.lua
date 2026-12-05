local function G(name, c, r) return { g = name, c = c, r = r } end
local function H(...) return { h = { ... } } end
local function V(...) return { v = { ... } } end

return {
    SC_SmallSurvivalBackpack = { da = "DA_SmallSurvivalBackpack", tree = H(V(G("JSIContainer_Main", 4, 4), G("JSIContainer_Main2", 4, 2)), G("JSIContainer_1", 2, 3), G("JSIContainer_2", 2, 2)) },
    SC_MilitaryBackpack = { da = "DA_MilitaryBackpack", tree = V(G("JSIContainer_Main", 5, 6), G("JSIContainer_Main2", 4, 2)) },
    SC_HikingBackpack = { da = "DA_HikingBackpack", tree = H(V(G("JSIContainer", 4, 6), G("JSIContainer_1", 4, 2)), V(G("JSIContainer_2", 2, 2), G("JSIContainer_3", 2, 2)), G("JSIContainer_4", 2, 3)) },
    SC_HikingBackpack2 = { da = "DA_HikingBackpack2", tree = H(V(G("JSIContainer", 5, 6), G("JSIContainer_1", 4, 2)), G("JSIContainer_2", 2, 2), G("JSIContainer_3", 2, 2)) },
    SC_HikingBackpack3 = { da = "DA_HikingBackpack3", tree = H(V(G("JSIContainer_1", 2, 2), G("JSIContainer_3", 2, 2)), G("JSIContainer", 5, 7), G("JSIContainer_2", 2, 2)) },
    SC_DuffleBag = { da = "DA_DuffleBag", tree = H(G("JSIContainer_Main", 5, 8)) },
    SC_DryBag = { da = "DA_DryBag", tree = H(V(G("JSIContainer_Main", 4, 6))) },
    SC_CoyoteBackpack = { da = "DA_CoyoteBackpack", tree = H(G("JSIContainer", 6, 8), G("JSIContainer_1", 2, 3), G("JSIContainer_2", 2, 3)) },
    SC_LargeCoyoteBackpack = { da = "DA_LargeCoyoteBackpack", tree = H(V(G("JSIContainer", 6, 8), G("JSIContainer_3", 6, 2)), G("JSIContainer_1", 2, 4), G("JSIContainer_2", 2, 4)) },
    SC_SchoolBackpack = { da = "DA_SchoolBackpack", tree = V(G("JSIContainer_1", 4, 5)) },
    SC_LargeBlackMilitaryBackpack = { da = "DA_LargeBlackMilitaryBackpack", tree = H(V(G("JSIContainer", 6, 6), G("JSIContainer_3", 6, 3)), G("JSIContainer_1", 2, 3), G("JSIContainer_2", 2, 3)) },
    SC_AliceBackpack = { da = "DA_AliceBackpack", tree = V(G("JSIContainer", 6, 6), H(G("JSIContainer_1", 2, 3), G("JSIContainer_2", 2, 3), G("JSIContainer_3", 2, 3))) },
    SC_LaboratoryBackpack = { da = "DA_LaboratoryBackpack", tree = H(V(G("JSIContainer", 5, 6), G("JSIContainer_3", 5, 3)), V(G("JSIContainer_1", 2, 3), G("JSIContainer_4", 2, 2)), V(G("JSIContainer_2", 2, 3), G("JSIContainer_5", 2, 2))) },
}
