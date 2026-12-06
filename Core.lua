local _, ns = ...

local function MergeDefaults(defaults, target)
    for k, v in pairs(defaults) do
        if target[k] == nil then
            target[k] = v
        end
    end
end

ns.defaults = {
    char = {
        autoRepair = false,
        autoSell = false,
        showStatus = true,
        spellQueue = true,
        harmony = false,
        combatIcon = true,
        itemLevelOverlay = true,
        durabilityRing = true,
        fpsBoost = false,
        fpsLevel = 2,
        sharpRender = false,
        spellFx = false,
    },
}

ns.TOGGLES = {
    harmony = { label = "模型/特效反和谐", cvar = "overrideArchive", cvarValue = "0", onlyCN = true, warnOnFailure = true },
    autoRepair = { label = "自动修理" },
    autoSell = { label = "自动出售灰色物品" },
    showStatus = { label = "FPS/耐久面板", apply = function(on) ns.SetStatusVisible(on) end },
    spellQueue = { label = "技能队列窗口 180ms", cvar = "SpellQueueWindow", cvarValue = "180" },
    combatIcon = { label = "战斗状态图标", apply = function(on) ns.SetCombatIconVisible(on) end },
    itemLevelOverlay = { label = "装备等级显示", apply = function(on) ns.SetItemLevelOverlay(on) end },
    durabilityRing = { label = "耐久度光环", apply = function(on) ns.SetDurabilityRingVisible(on) end },
    fpsBoost = { label = "帧数优化", apply = function(on) ns.SetFpsBoost(on) end },
    sharpRender = { label = "画面锐利", apply = function(on) ns.SetSharpRender(on) end },
    spellFx = { label = "技能特效增强", apply = function(on) ns.SetSpellFx(on) end },
}

ns.TUNE_CVARS = {
    cameraDistanceMaxZoomFactor = "2.6",
    lootUnderMouse = "1",
}

function ns.ApplyToggle(key)
    local spec = ns.TOGGLES[key]
    if not spec then
        return
    end
    if spec.onlyCN and not ns.IsCN() then
        return
    end
    if spec.cvar and ns.db[key] then
        -- 12.x 的 SetCVar 在 CVar 只读/受保护/不存在时不会报错，而是返回 nil 或 false
        local ok, success = pcall(C_CVar.SetCVar, spec.cvar, spec.cvarValue)
        if spec.warnOnFailure and (not ok or success ~= true) then
            ns.Print(string.format("|cffff5555警告|r：CVar %s 写入被客户端拒绝，请手动改 WTF/Config.wtf", spec.cvar))
        end
    end
    if spec.apply then
        spec.apply(ns.db[key])
    end
end

function ns.ApplyEnabledToggles()
    for key, spec in pairs(ns.TOGGLES) do
        if spec.cvar then
            ns.ApplyToggle(key)
        end
    end
end

function ns.SetToggle(key, value)
    ns.db[key] = value
    ns.ApplyToggle(key)
    if ns.RefreshPanel then
        ns.RefreshPanel()
    end
    local label = ns.TOGGLES[key] and ns.TOGGLES[key].label or key
    ns.Print(string.format("%s：%s", label, value and "开启" or "关闭"))
end

function ns.ResetDB()
    for k, v in pairs(ns.defaults.char) do
        ns.db[k] = v
    end
    for key, spec in pairs(ns.TOGGLES) do
        if spec.cvar or spec.apply then
            ns.ApplyToggle(key)
        end
    end
    if ns.RefreshPanel then
        ns.RefreshPanel()
    end
end

-- 返回写入失败的 CVar 列表（客户端不接受的名字/值）
function ns.ApplyTune()
    local failed = {}
    for name, value in pairs(ns.TUNE_CVARS) do
        local ok, success = pcall(C_CVar.SetCVar, name, value)
        if not ok or success ~= true then
            failed[#failed + 1] = name
        end
    end
    return failed
end

function ns.Print(...)
    local msg = strjoin(" ", ...)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99[AH]|r " .. msg)
    else
        print("[AH] " .. msg)
    end
end

local init = CreateFrame("Frame")
init:RegisterEvent("ADDON_LOADED")
init:SetScript("OnEvent", function(_, _, addonName)
    if addonName ~= "AntiHarmony" then
        return
    end
    if type(AntiHarmonyDB) ~= "table" then
        AntiHarmonyDB = {}
    end
    ns.db = AntiHarmonyDB
    MergeDefaults(ns.defaults.char, ns.db)
    ns.ApplyEnabledToggles()
end)