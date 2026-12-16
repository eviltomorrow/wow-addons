local _, ns = ...

local HARMONY_CVAR = "overrideArchive"

function ns.IsCN()
    return GetLocale() == "zhCN"
end

-- 12.2.0 PTR（build 71330 起）起，客户端 CVar 列表中已没有 overrideArchive：
-- GetCVar 返回 nil、SetCVar 会被拒绝。这里区分“未开启”和“客户端已移除/不提供”。
function ns.IsHarmonyCVarMissing()
    if type(C_CVar) ~= "table" or type(C_CVar.GetCVar) ~= "function" then
        return false
    end
    local ok, value = pcall(C_CVar.GetCVar, HARMONY_CVAR)
    if not ok then
        return false
    end
    if value ~= nil then
        return false
    end
    -- 有 GetCVarInfo 时再确认一次：CVar 存在但不可读时不算移除
    if type(C_CVar.GetCVarInfo) == "function" then
        local okInfo, infoValue = pcall(C_CVar.GetCVarInfo, HARMONY_CVAR)
        if okInfo and infoValue ~= nil then
            return false
        end
    end
    return true
end

function ns.GetHarmonyState()
    if not ns.IsCN() then
        return "notCN"
    end
    if type(C_CVar) ~= "table" or type(C_CVar.GetCVar) ~= "function" then
        return "unknown"
    end
    local ok, value = pcall(C_CVar.GetCVar, HARMONY_CVAR)
    if not ok then
        return "unknown"
    end
    if value == nil then
        return ns.IsHarmonyCVarMissing() and "unavailable" or "unknown"
    end
    if value == "0" then
        return "applied"
    end
    return "missing"
end

function ns.GetHarmonyStateText(state)
    state = state or ns.GetHarmonyState()
    if state == "applied" then
        return "|cff00ff00已开启|r：overrideArchive=0（重启游戏后当前会话生效）"
    elseif state == "missing" then
        return "|cffffff00未开启|r：overrideArchive 未写入 0（启动器可能重置了 Config.wtf），可在设置面板开启，由插件登录时自动写入、重启生效"
    elseif state == "unavailable" then
        return "|cffff5555不可用|r：当前客户端已移除/不提供 overrideArchive（12.2.0 起移除），CVar 反和谐已失效"
    elseif state == "unknown" then
        return "|cff888888未知|r：无法读取 overrideArchive（客户端未提供 C_CVar 接口）"
    end
    return "|cff888888非国服|r：无需模型反和谐"
end

function ns.PrintHarmonyStatus()
    local state = ns.GetHarmonyState()
    ns.Print(ns.GetHarmonyStateText(state))
    if state == "missing" then
        ns.Print("输入 /ah harmony on 或打开设置面板勾选，重启游戏生效")
        ns.Print("若每次进游戏都被重置：确认开关已开（登录时会自动重写），或完全退出战网后再检查")
    elseif state == "unavailable" then
        ns.Print("该客户端不再支持 CVar 反和谐，手动改 Config.wtf 也不会生效；需要反和谐只能考虑文件替换类方案")
    end
end
