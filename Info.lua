local _, ns = ...

local frame
local text
local lastFps
local lastDurability
local monitor
local durability = 100

local UPDATE_INTERVAL = 0.5
local PAD_X = 14
local PAD_Y = 6
local MIN_W = 40

local function GetAverageDurability()
    local total = 0
    local count = 0
    for slot = 1, 18 do
        local current, max = GetInventoryItemDurability(slot)
        -- max 为 0 的项会算出 -nan，直接跳过
        if current and max and max > 0 then
            total = total + current / max
            count = count + 1
        end
    end
    -- 读不到任何数据（资料未载入/身上无耐久装备）时返回 nil，
    -- 让调用方沿用上次数值，而不是显示假的 100%
    if count == 0 then
        return nil
    end
    return total / count * 100
end

-- 重新读取耐久；数值有变化时返回 true
local function SyncDurability()
    local d = GetAverageDurability()
    if d == nil or d == durability then
        return false
    end
    durability = d
    return true
end

local lastW, lastH

local function AutoSize()
    local w = math.max(text:GetStringWidth(), MIN_W) + PAD_X * 2
    local h = text:GetHeight() + PAD_Y * 2
    if w ~= lastW or h ~= lastH then
        lastW, lastH = w, h
        frame:SetSize(w, h)
    end
end

local function Refresh()
    if not text then
        return
    end
    local fps = GetFramerate()
    if fps == lastFps and durability == lastDurability then
        return
    end
    lastFps = fps
    lastDurability = durability
    local color = durability >= 50 and "|cff00ff00" or (durability >= 25 and "|cffffff00" or "|cffff0000")
    local str = string.format("FPS: |cffffffff%d|r   耐久: %s%.0f%%|r", fps, color, durability)
    text:SetText(str)
    AutoSize()
end

local ringFrame
local ringFill
local ringSupported
local RING_RIM = 12

local function RingSupported()
    if ringSupported == nil then
        local probe = UIParent:CreateTexture()
        ringSupported = probe.SetRadialProgressBarPercent ~= nil
    end
    return ringSupported
end

local function GetRingColor(dur)
    if dur >= 50 then
        return 0, 1, 0
    elseif dur >= 25 then
        return 1, 1, 0
    end
    return 1, 0, 0
end

local function UpdateRing()
    if not ringFrame or not ringFill or not ns.db.durabilityRing then
        return
    end
    local p = math.max(0, math.min(1, durability / 100))
    ringFill:SetRadialProgressBarPercent(p)
    ringFill:SetVertexColor(GetRingColor(durability))
end

local function PanelShown()
    return frame ~= nil and frame:IsShown()
end

local function RingShown()
    return ringFrame ~= nil and ringFrame:IsShown()
end

-- 周期性复算：事件只在变化那一刻触发，且可能读到旧数据，
-- 若无后续重算数值会永久停住，所以面板/光环任一显示时都按固定间隔重读
local function MonitorTick()
    local changed = SyncDurability()
    if PanelShown() then
        Refresh()
    end
    if changed and RingShown() then
        UpdateRing()
    end
end

local function UpdateMonitor()
    if PanelShown() or RingShown() then
        if not monitor then
            monitor = C_Timer.NewTicker(UPDATE_INTERVAL, MonitorTick)
        end
    elseif monitor then
        C_Timer.CancelTimer(monitor)
        monitor = nil
    end
end

function ns.SetDurabilityRingVisible(on)
    if not on then
        if ringFrame then
            ringFrame:Hide()
        end
        UpdateMonitor()
        return
    end
    if not ringFrame then
        if not RingSupported() then
            return
        end
        local minimapSize = Minimap and Minimap:GetWidth() or 130
        ringFrame = CreateFrame("Frame", nil, UIParent)
        ringFrame:SetSize(minimapSize + RING_RIM * 2, minimapSize + RING_RIM * 2)
        ringFrame:SetPoint("CENTER", Minimap, "CENTER", 0, 0)
        ringFrame:SetFrameStrata("BACKGROUND")

        ringFill = ringFrame:CreateTexture(nil, "ARTWORK")
        ringFill:SetAllPoints(ringFrame)
        ringFill:SetTexture("Interface\\Buttons\\WHITE8x8")
        ringFill:SetRadialProgressBarStartOffset(0)
        ringFill:SetRadialProgressBarEndOffset(1)
        ringFill:SetRadialProgressBarReverse(false)
        ringFill:SetRadialProgressBarFeather(0.1)
    end
    ringFrame:Show()
    SyncDurability()
    UpdateRing()
    UpdateMonitor()
end

local function OnDurabilityChange()
    if not PanelShown() and not RingShown() then
        return
    end
    local changed = SyncDurability()
    if PanelShown() then
        Refresh()
    end
    if changed and RingShown() then
        UpdateRing()
    end
end

local function GetAnchorName(anchor)
    if anchor == UIParent then
        return "UIParent"
    elseif type(anchor) == "string" then
        return anchor
    elseif anchor and anchor.GetName then
        return anchor:GetName() or "UIParent"
    end
    return "UIParent"
end

local function ApplySavedPos()
    local p = ns.db.statusPos
    if not p then
        frame:SetPoint("TOPRIGHT", Minimap, "TOPLEFT", -8, 0)
        return
    end
    local anchor = p[2] == "UIParent" and UIParent or _G[p[2]] or UIParent
    frame:SetPoint(p[1], anchor, p[3], p[4], p[5])
end

local function CreateStatusFrame()
    if frame then
        return
    end
    frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    frame:SetSize(MIN_W + PAD_X * 2, 24)
    frame:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
        tile = true,
        tileSize = 12,
    })
    frame:SetBackdropColor(0, 0, 0, 0.6)
    frame:SetBackdropBorderColor(1, 1, 1, 0.4)
    ApplySavedPos()
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function()
        frame:StartMoving()
    end)
    frame:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        local point, relativeTo, relPoint, x, y = frame:GetPoint(1)
        ns.db.statusPos = { point, GetAnchorName(relativeTo), relPoint, x, y }
    end)

    text = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    text:SetPoint("CENTER", 0, 0)
end

function ns.SetStatusVisible(show)
    ns.db.showStatus = show
    if not show then
        if frame then
            frame:Hide()
        end
        UpdateMonitor()
        return
    end
    CreateStatusFrame()
    frame:Show()
    OnDurabilityChange()
    UpdateMonitor()
end

local init = CreateFrame("Frame")
init:RegisterEvent("PLAYER_LOGIN")
init:RegisterEvent("UPDATE_INVENTORY_DURABILITY")
init:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
init:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        if ns.db.showStatus then
            ns.SetStatusVisible(true)
        end
        if ns.db.durabilityRing then
            ns.SetDurabilityRingVisible(true)
        end
    elseif event == "UPDATE_INVENTORY_DURABILITY" or event == "PLAYER_EQUIPMENT_CHANGED" then
        OnDurabilityChange()
    end
end)