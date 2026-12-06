local _, ns = ...

SLASH_RELOADUI1 = "/rl"
SlashCmdList["RELOADUI"] = function()
    ReloadUI()
end

SLASH_FS1 = "/fs"
SlashCmdList["FS"] = function()
    pcall(C_CVar.SetCVar, "ToggleWindowMode", "1")
    pcall(C_CVar.SetCVar, "gxMaximize", "0")
    ns.Print("已请求切换窗口化/全屏（引擎 ToggleWindowMode）")
end

SLASH_TURNIN1 = "/qg"
SlashCmdList["TURNIN"] = function()
    if InCombatLockdown() then
        ns.Print("战斗状态，无法交接")
        return
    end
    if QuestFrame and QuestFrame:IsShown() then
        -- 交任务（奖励选择面板）
        local complete = QuestFrameCompleteQuestButton
        if complete and complete:IsVisible() then
            complete:Click()
            return
        end
        -- 任务进度面板的“继续/完成”（12.x 起原名 QuestFrameProgressButton 已被移除）
        local progress = QuestFrameCompleteButton
        if progress and progress:IsVisible() then
            progress:Click()
            return
        end
        -- 接任务
        local accept = QuestFrameAcceptButton
        if accept and accept:IsVisible() then
            accept:Click()
            return
        end
    end
    ns.Print("当前没有可交接的任务")
end