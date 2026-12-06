local _, ns = ...

local function SetOrOff(key, arg)
    if arg == "on" then
        ns.SetToggle(key, true)
    elseif arg == "off" then
        ns.SetToggle(key, false)
    else
        ns.SetToggle(key, not ns.db[key])
    end
end

local function Toggle3Way(key, arg)
    if arg == "on" then
        ns.SetToggle(key, true)
    elseif arg == "off" then
        ns.SetToggle(key, false)
    else
        ns.SetToggle(key, not ns.db[key])
    end
end

local COMMANDS = {
    help = function()
        ns.Print("/ah help 帮助 /ah panel 设置面板 /ah check 反和谐检测 /ah debug 卖灰诊断 /ah tune CVar优化 /ah reset 恢复默认")
        ns.Print("/ah repair|sell|spellqueue|harmony|combat on|off 开关对应功能（不写 on|off 则切换）")
        ns.Print("/ah repair now 立即修理 | /ah sell now 立即出售灰色物品 | /ah fps 开关 FPS/耐久面板")
        ns.Print("/ah ring 开关耐久光环 | /ah boost [1-3|on|off] 帧数优化档位")
        ns.Print("/ah sharp on|off 画面锐利 | /ah fx on|off 技能特效增强")
        ns.Print("/ah ilvl 装等报告（背包装备清单） | /ah ilvl on|off 装备等级显示开关")
    end,
    panel = function()
        ns.OpenSettings()
    end,
    check = function()
        ns.PrintHarmonyStatus()
    end,
    debug = function()
        ns.PrintDebug()
    end,
    tune = function()
        local failed = ns.ApplyTune()
        if failed and #failed > 0 then
            ns.Print("CVar 优化已应用，但以下项被客户端拒绝：" .. table.concat(failed, ", "))
        else
            ns.Print("CVar 优化已应用")
        end
    end,
    reset = function()
        ns.ResetDB()
        ns.Print("设置已恢复默认")
    end,
    repair = function(arg)
        if arg == "now" then
            ns.RepairAllItems(true)
        else
            SetOrOff("autoRepair", arg)
        end
    end,
    sell = function(arg)
        if arg == "now" then
            ns.SellJunkItems(true)
        else
            SetOrOff("autoSell", arg)
        end
    end,
    spellqueue = function(arg) SetOrOff("spellQueue", arg) end,
    combat = function(arg) SetOrOff("combatIcon", arg) end,
    fps = function(arg) Toggle3Way("showStatus", arg) end,
    ring = function(arg) Toggle3Way("durabilityRing", arg) end,
    harmony = function(arg)
        SetOrOff("harmony", arg)
        ns.PrintHarmonyStatus()
    end,
    boost = function(arg)
        local labels = ns.FPS_PRESETS
        if arg == "off" then
            ns.SetFpsBoost(false)
            ns.Print("帧数优化已关闭，恢复原画质")
        elseif arg == "on" then
            ns.SetFpsBoost(true)
            ns.Print(string.format("帧数优化已开启（档位：%s）", labels[ns.db.fpsLevel].label))
        elseif tonumber(arg) then
            ns.SetFpsBoost(true, tonumber(arg))
            ns.Print(string.format("帧数优化已开启（档位：%s）", labels[ns.db.fpsLevel].label))
        else
            ns.SetFpsBoost(not ns.db.fpsBoost)
            if ns.db.fpsBoost then
                ns.Print(string.format("帧数优化已开启（档位：%s）", labels[ns.db.fpsLevel].label))
            else
                ns.Print("帧数优化已关闭，恢复原画质")
            end
        end
        if ns.RefreshPanel then
            ns.RefreshPanel()
        end
    end,
    sharp = function(arg) Toggle3Way("sharpRender", arg) end,
    fx = function(arg) Toggle3Way("spellFx", arg) end,
    ilvl = function(arg)
        if arg == "on" or arg == "off" then
            ns.SetToggle("itemLevelOverlay", arg == "on")
        else
            ns.PrintItemLevelReport()
        end
    end,
}

local function Handle(msg)
    local cmd, arg = strsplit(" ", msg, 2)
    cmd = strlower(cmd or "")
    arg = strlower(arg or "")
    local fn = COMMANDS[cmd]
    if fn then
        fn(arg)
    else
        COMMANDS.help()
    end
end

SLASH_ANTIHARMONY1 = "/ah"
SlashCmdList["ANTIHARMONY"] = Handle