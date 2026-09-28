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
        local complete = QuestFrameCompleteQuestButton
        if complete and complete:IsVisible() then
            complete:Click()
            return
        end
        local accept = QuestFrameAcceptButton
        if accept and accept:IsVisible() then
            accept:Click()
            return
        end
        local progress = QuestFrameProgressButton
        if progress and progress:IsVisible() then
            progress:Click()
            return
        end
    end
    ns.Print("当前没有可交接的任务")
end