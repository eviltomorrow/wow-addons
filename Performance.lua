local _, ns = ...

local FPS_PRESETS = {
    [1] = {
        label = "轻度",
        RenderScale = "0.9",
        graphicsShadowQuality = "3",
        graphicsParticleDensity = "3",
        graphicsSpellDensity = "3",
        graphicsSSAO = "2",
        graphicsComputeEffects = "1",
        graphicsProjectedTextures = "1",
        graphicsViewDistance = "7",
    },
    [2] = {
        label = "标准",
        RenderScale = "0.8",
        graphicsShadowQuality = "2",
        graphicsParticleDensity = "2",
        graphicsSpellDensity = "2",
        graphicsSSAO = "1",
        graphicsComputeEffects = "0",
        graphicsProjectedTextures = "0",
        graphicsViewDistance = "6",
    },
    [3] = {
        label = "激进",
        RenderScale = "0.65",
        graphicsShadowQuality = "1",
        graphicsParticleDensity = "1",
        graphicsSpellDensity = "1",
        graphicsSSAO = "0",
        graphicsComputeEffects = "0",
        graphicsProjectedTextures = "0",
        graphicsViewDistance = "4",
    },
}
ns.FPS_PRESETS = FPS_PRESETS
ns.FPS_DEFAULT_LEVEL = 2

function ns.SetFpsBoost(on, level)
    ns.db.fpsBoost = on and true or false
    if level ~= nil then
        level = math.max(1, math.min(3, math.floor(level)))
        ns.db.fpsLevel = level
    end
    local preset = FPS_PRESETS[ns.db.fpsLevel or ns.FPS_DEFAULT_LEVEL]
    if ns.db.fpsBoost then
        if not ns.db.fpsBackup then
            ns.db.fpsBackup = {}
            for cvar in pairs(preset) do
                if cvar ~= "label" then
                    local ok, value = pcall(C_CVar.GetCVar, cvar)
                    if ok then
                        ns.db.fpsBackup[cvar] = value
                    end
                end
            end
        end
        for cvar, value in pairs(preset) do
            if cvar ~= "label" then
                pcall(C_CVar.SetCVar, cvar, value)
            end
        end
    elseif ns.db.fpsBackup then
        for cvar, value in pairs(ns.db.fpsBackup) do
            pcall(C_CVar.SetCVar, cvar, value)
        end
        ns.db.fpsBackup = nil
    end
end

local SHARP_CVARS = {
    RenderScale = "1.0",
    DynamicRenderScale = "0",
    ResampleAlwaysSharpen = "1",
    ResampleSharpness = "0.15",
    ffxAntiAliasingMode = "4",
    CMAA2ExtraSharpness = "1",
}

local SPELL_FX_CVARS = {
    graphicsParticleDensity = "3",
    graphicsSpellDensity = "5",
    graphicsProjectedTextures = "1",
}

local function ApplyCVarSet(preset, on, backupKey)
    if on then
        if not ns.db[backupKey] then
            ns.db[backupKey] = {}
            for cvar in pairs(preset) do
                local ok, value = pcall(C_CVar.GetCVar, cvar)
                if ok then
                    ns.db[backupKey][cvar] = value
                end
            end
        end
        for cvar, value in pairs(preset) do
            pcall(C_CVar.SetCVar, cvar, value)
        end
    elseif ns.db[backupKey] then
        for cvar, value in pairs(ns.db[backupKey]) do
            pcall(C_CVar.SetCVar, cvar, value)
        end
        ns.db[backupKey] = nil
    end
end

function ns.SetSharpRender(on)
    ns.db.sharpRender = on and true or false
    ApplyCVarSet(SHARP_CVARS, ns.db.sharpRender, "sharpBackup")
end

function ns.SetSpellFx(on)
    ns.db.spellFx = on and true or false
    ApplyCVarSet(SPELL_FX_CVARS, ns.db.spellFx, "spellFxBak")
end

local init = CreateFrame("Frame")
init:RegisterEvent("PLAYER_LOGIN")
init:SetScript("OnEvent", function()
    if not ns.db then
        return
    end
    if ns.db.fpsBoost then
        ns.SetFpsBoost(true)
    end
    if ns.db.sharpRender then
        ns.SetSharpRender(true)
    end
    if ns.db.spellFx then
        ns.SetSpellFx(true)
    end
end)
