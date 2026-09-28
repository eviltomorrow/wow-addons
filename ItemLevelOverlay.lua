local _, ns = ...

local ENABLE_KEY = "itemLevelOverlay"

local WEAPON_CLASS = (Enum and Enum.ItemClass and Enum.ItemClass.Weapon) or 2
local ARMOR_CLASS = (Enum and Enum.ItemClass and Enum.ItemClass.Armor) or 4
local LAST_BAG = (Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag) or 5

-- 刷新节流参数：所有工作按帧分摊，避免开包瞬间的单帧尖峰
local CHUNK = 10              -- 单帧最多处理的刷新项
local LOAD_PER_FRAME = 2      -- 单帧最多发起的物品资料异步请求
local TICK = 0.1              -- 背包显隐巡检间隔
local OPEN_SETTLE_DELAY = 0.35 -- 开包后先让暴雪完成动画/布局，再开始刷新
local FULL_PASS_INTERVAL = 2  -- 背包打开期间的兜底全量刷新间隔（秒）
local LOAD_RETRY_INTERVAL = 0.3 -- 物品资料加载结果的重试节流（秒）
local CACHE_LIMIT = 5000      -- 链接缓存上限，超过则整体重建

-- 人物装备槽：Button 全局名 -> InventorySlotId（跳过衬衣/战袍，装等恒为 0）
local EQUIP_SLOTS = {
    CharacterHeadSlot = 1,
    CharacterNeckSlot = 2,
    CharacterShoulderSlot = 3,
    CharacterChestSlot = 5,
    CharacterWaistSlot = 6,
    CharacterLegsSlot = 7,
    CharacterFeetSlot = 8,
    CharacterWristSlot = 9,
    CharacterHandsSlot = 10,
    CharacterFinger0Slot = 11,
    CharacterFinger1Slot = 12,
    CharacterTrinket0Slot = 13,
    CharacterTrinket1Slot = 14,
    CharacterBackSlot = 15,
    CharacterMainHandSlot = 16,
    CharacterSecondaryHandSlot = 17,
}

local overlays = {}       -- 已创建的 FontString，关闭开关时统一隐藏
local ilvlCache = {}      -- itemLink -> 装等
local ilvlCacheCount = 0
local equipCache = {}     -- itemLink -> 是否为武器/护甲
local equipCacheCount = 0
local stackableLinks = {} -- itemLink -> 曾出现数量 > 1（这类要持续重读数量）
local loadRequested = {}  -- itemLink -> 已发起过资料加载
local loadQueue = {}      -- 待发起的 ItemLocation（驱动器每帧限量取用）
local queue = {}          -- 待处理的刷新记录（驱动器每帧限量处理）
local queued = {}         -- 记录去重键 -> true
local pendingRecords = {} -- 记录键 -> 记录（装等未就绪、等待资料加载的项）
local fullPassPending = false
local lastLoadRetry = 0
local driver
local ticker

-- 物品是否为可装备的武器/护甲（衬衣/战袍装等恒为 0，跳过）
local function IsEquipmentLink(link)
    if not link or link == "" then
        return false
    end
    local cached = equipCache[link]
    if cached ~= nil then
        return cached
    end
    -- GetItemInfoInstant: itemID, itemType, itemSubType, itemEquipLoc, icon, classID, subClassID
    -- 经 pcall 后整体后移一位，因此 equipLoc 是第 5 个、classID 是第 7 个返回值
    local ok, _, _, _, equipLoc, _, classID = pcall(C_Item.GetItemInfoInstant, link)
    local result = false
    if ok and equipLoc and equipLoc ~= "" and equipLoc ~= "INVTYPE_BODY" and equipLoc ~= "INVTYPE_TABARD" then
        result = classID == WEAPON_CLASS or classID == ARMOR_CLASS
    end
    equipCache[link] = result
    equipCacheCount = equipCacheCount + 1
    if equipCacheCount > CACHE_LIMIT then
        equipCache = {}
        equipCacheCount = 0
    end
    return result
end

-- ItemLocation 对象；客户端不提供时退回最小表结构
local function BagLocation(bag, slot)
    if ItemLocation and ItemLocation.CreateFromBagAndSlot then
        return ItemLocation:CreateFromBagAndSlot(bag, slot)
    end
    return { bagID = bag, slotIndex = slot }
end

local function EquipLocation(slotID)
    if ItemLocation and ItemLocation.CreateFromEquipmentSlot then
        return ItemLocation:CreateFromEquipmentSlot(slotID)
    end
    return { equipmentSlotIndex = slotID }
end

-- 该物品实例的实际装等；资料未就绪时把请求排进队列（由驱动器每帧限量发出），返回 nil
local function GetItemLevel(loc, link)
    local cached = ilvlCache[link]
    if cached then
        return cached
    end
    local ok, value = pcall(C_Item.GetCurrentItemLevel, loc)
    if ok and type(value) == "number" and value > 0 then
        local rounded = math.floor(value + 0.5)
        ilvlCache[link] = rounded
        ilvlCacheCount = ilvlCacheCount + 1
        if ilvlCacheCount > CACHE_LIMIT then
            ilvlCache = {}
            ilvlCacheCount = 0
        end
        return rounded
    end
    if not loadRequested[link] then
        loadRequested[link] = true
        loadQueue[#loadQueue + 1] = loc
        if driver then
            driver:Show()
        end
    end
    return nil
end

local function GetQualityColor(quality)
    if type(quality) == "number" then
        local ok, r, g, b = pcall(C_Item.GetItemQualityColor, quality)
        if ok and type(r) == "number" then
            return r, g, b
        end
    end
    return 1, 1, 1
end

local function EnsureOverlay(parent, point, offsetX, offsetY)
    local fs = parent.__ahIlvlText
    if not fs then
        fs = parent:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        fs:SetShadowColor(0, 0, 0, 0.9)
        fs:SetShadowOffset(1, -1)
        fs:SetPoint(point, parent, point, offsetX, offsetY)
        parent.__ahIlvlText = fs
        overlays[#overlays + 1] = fs
    end
    return fs
end

local function HideOverlay(parent)
    local fs = parent.__ahIlvlText
    if fs and fs:IsShown() then
        fs:Hide()
    end
end

local function ShowIlvl(parent, point, offsetX, offsetY, ilvl, quality, count)
    local fs = EnsureOverlay(parent, point, offsetX, offsetY)
    local text = count and count > 1 and string.format("%dx%d", ilvl, count) or tostring(ilvl)
    local r, g, b = GetQualityColor(quality)
    fs:SetTextColor(r, g, b)
    if fs.__ahText ~= text then
        fs.__ahText = text
        fs:SetText(text)
    end
    if not fs:IsShown() then
        fs:Show()
    end
end

local function UpdateBag(rec)
    local btn = rec.btn
    if not btn.GetBagID or not btn.GetID then
        return
    end
    local bag, slot = btn:GetBagID(), btn:GetID()
    if not bag or not slot then
        return
    end
    -- 空槽位用布尔接口探测，避免无谓地构造超链接字符串
    if not C_Container.HasContainerItem(bag, slot) then
        btn.__ahLink = nil
        HideOverlay(btn)
        return
    end
    local link = C_Container.GetContainerItemLink(bag, slot)
    if not IsEquipmentLink(link) then
        btn.__ahLink = nil
        HideOverlay(btn)
        return
    end
    -- 快速路径：同一物品仍在原位、已经显示、且数量恒为 1，直接跳过
    local fs = btn.__ahIlvlText
    if fs and fs:IsShown() and btn.__ahLink == link and not stackableLinks[link] then
        return
    end
    local info = C_Container.GetContainerItemInfo(bag, slot)
    local count = (info and info.stackCount) or 1
    if count > 1 then
        stackableLinks[link] = true
    end
    local ilvl = GetItemLevel(BagLocation(bag, slot), link)
    if not ilvl then
        pendingRecords[rec.key] = rec
        HideOverlay(btn)
        return
    end
    pendingRecords[rec.key] = nil
    btn.__ahLink = link
    -- 原生数量文本在右下角，这里贴左下角，互不遮挡
    ShowIlvl(btn, "BOTTOMLEFT", 4, 3, ilvl, info and info.quality, count)
end

local function UpdateEquip(rec)
    local btn = _G[rec.name]
    if not btn then
        return
    end
    local link = GetInventoryItemLink("player", rec.slot)
    if not IsEquipmentLink(link) then
        btn.__ahLink = nil
        HideOverlay(btn)
        return
    end
    local fs = btn.__ahIlvlText
    if fs and fs:IsShown() and btn.__ahLink == link then
        return
    end
    local ilvl = GetItemLevel(EquipLocation(rec.slot), link)
    if not ilvl then
        pendingRecords[rec.key] = rec
        HideOverlay(btn)
        return
    end
    pendingRecords[rec.key] = nil
    local quality = select(3, C_Item.GetItemInfo(link))
    btn.__ahLink = link
    ShowIlvl(btn, "BOTTOM", 0, 3, ilvl, quality)
end

local function EachVisibleContainerButton(callback)
    if not ContainerFrameUtil_EnumerateContainerFrames then
        return
    end
    for _, frame in ContainerFrameUtil_EnumerateContainerFrames() do
        if frame:IsShown() then
            if frame.EnumerateValidItems then
                for _, btn in frame:EnumerateValidItems() do
                    callback(btn)
                end
            elseif frame.Items then
                for _, btn in ipairs(frame.Items) do
                    callback(btn)
                end
            end
        end
    end
end

local function AnyBagShown()
    if ContainerFrameCombinedBags and ContainerFrameCombinedBags:IsShown() then
        return true
    end
    if not ContainerFrameUtil_EnumerateContainerFrames then
        return false
    end
    for _, frame in ContainerFrameUtil_EnumerateContainerFrames() do
        if frame:IsShown() then
            return true
        end
    end
    return false
end

local function Enqueue(rec)
    if queued[rec.key] then
        return
    end
    queued[rec.key] = true
    queue[#queue + 1] = rec
    if driver then
        driver:Show()
    end
end

local function EnqueueAllEquipment()
    for name, slotID in pairs(EQUIP_SLOTS) do
        Enqueue({ key = "e" .. name, kind = "equip", name = name, slot = slotID })
    end
end

-- 一次全量刷新：先入队一条 pass 记录，由驱动器处理时再展开成各槽位记录
local function EnqueueAll()
    EachVisibleContainerButton(function(btn)
        Enqueue({ key = btn, kind = "bag", btn = btn })
    end)
    EnqueueAllEquipment()
end

-- 物品资料到达后，只重试当时没拿到装等的那几项，而不是整轮全量扫描
local function RetryPendingRecords()
    for _, rec in pairs(pendingRecords) do
        Enqueue(rec)
    end
end

local function RequestFullPass()
    if fullPassPending then
        return
    end
    fullPassPending = true
    Enqueue({ key = "__pass__", kind = "pass" })
end

local function EnqueueEquipSlot(slotID)
    if not slotID then
        return
    end
    for name, id in pairs(EQUIP_SLOTS) do
        if id == slotID then
            Enqueue({ key = "e" .. name, kind = "equip", name = name, slot = id })
        end
    end
end

-- 驱动器：把刷新与资料请求按帧摊开，队列清空后自动隐藏
driver = CreateFrame("Frame")
driver:Hide()
-- 队列刚被唤醒的那一帧不动手（通常正是开包/拾取最忙的一帧），下一帧再开始
local skipFirstFrame = false
driver:SetScript("OnShow", function()
    skipFirstFrame = true
end)
driver:SetScript("OnUpdate", function(self)
    if skipFirstFrame then
        skipFirstFrame = false
        return
    end
    local processed = 0
    while processed < CHUNK and #queue > 0 do
        local rec = table.remove(queue, 1)
        queued[rec.key] = nil
        if rec.kind == "pass" then
            fullPassPending = false
            EnqueueAll()
        elseif rec.kind == "bag" then
            UpdateBag(rec)
        else
            UpdateEquip(rec)
        end
        processed = processed + 1
    end

    local requested = 0
    while requested < LOAD_PER_FRAME and #loadQueue > 0 do
        local loc = table.remove(loadQueue, 1)
        pcall(C_Item.RequestLoadItemData, loc)
        requested = requested + 1
    end

    if #queue == 0 and #loadQueue == 0 then
        self:Hide()
    end
end)

local StopTicker -- 前向声明：StartTicker 的回调里要用到

local function StartTicker()
    if ticker then
        return
    end
    local sinceFullPass = 0
    local bagsWereShown = false
    local settleLeft = nil
    ticker = C_Timer.NewTicker(TICK, function()
        if not (ns.db and ns.db[ENABLE_KEY]) then
            StopTicker()
            return
        end
        local shown = AnyBagShown()
        if shown then
            if not bagsWereShown then
                -- 刚开包：先让暴雪完成开包动画与布局，再排我们的刷新
                bagsWereShown = true
                sinceFullPass = 0
                settleLeft = OPEN_SETTLE_DELAY
            end
            if settleLeft then
                settleLeft = settleLeft - TICK
                if settleLeft <= 0 then
                    settleLeft = nil
                    RequestFullPass()
                end
            else
                sinceFullPass = sinceFullPass + TICK
                if sinceFullPass >= FULL_PASS_INTERVAL then
                    sinceFullPass = 0
                    RequestFullPass()
                end
            end
        else
            bagsWereShown = false
            settleLeft = nil
        end
    end)
end

function StopTicker()
    if ticker then
        C_Timer.CancelTimer(ticker)
        ticker = nil
    end
end

function ns.SetItemLevelOverlay(on)
    if not ns.db then
        return
    end
    ns.db[ENABLE_KEY] = on and true or false
    if ns.db[ENABLE_KEY] then
        StartTicker()
        RequestFullPass()
    else
        StopTicker()
        queue = {}
        queued = {}
        pendingRecords = {}
        fullPassPending = false
        -- 不主动隐藏驱动器：loadQueue 可能还有未发出的请求，让它自行排空后隐藏
        for i = 1, #overlays do
            overlays[i]:Hide()
        end
    end
end

-- 背包内所有可装备物品（不依赖背包界面是否打开）
local function CollectBagEquipment()
    local list = {}
    local pending = 0
    for bag = 0, LAST_BAG do
        local numSlots = C_Container.GetContainerNumSlots(bag)
        for slot = 1, numSlots do
            local link = C_Container.GetContainerItemLink(bag, slot)
            if IsEquipmentLink(link) then
                local ilvl = GetItemLevel(BagLocation(bag, slot), link)
                if ilvl then
                    local info = C_Container.GetContainerItemInfo(bag, slot)
                    local name = C_Item.GetItemInfo(link) or link:match("%[(.-)%]") or link
                    list[#list + 1] = {
                        name = name,
                        ilvl = ilvl,
                        count = (info and info.stackCount) or 1,
                    }
                else
                    pending = pending + 1
                end
            end
        end
    end
    table.sort(list, function(a, b)
        return a.ilvl > b.ilvl
    end)
    return list, pending
end

function ns.PrintItemLevelReport()
    local avg, equipped = GetAverageItemLevel()
    if avg then
        ns.Print(string.format("人物装等：平均 %.1f ｜ 穿着 %.1f", avg, equipped or 0))
    else
        ns.Print("人物装等：暂不可用（未进入游戏世界）")
    end

    local list, pending = CollectBagEquipment()
    if #list == 0 then
        ns.Print("背包装备：0 件")
    else
        ns.Print(string.format("背包装备：%d 件，最高 %d", #list, list[1].ilvl))
        local shown = math.min(#list, 12)
        for i = 1, shown do
            local item = list[i]
            local suffix = item.count > 1 and string.format(" x%d", item.count) or ""
            ns.Print(string.format("  %d. %s  %d%s", i, item.name, item.ilvl, suffix))
        end
        if #list > shown then
            ns.Print(string.format("  ……还有 %d 件", #list - shown))
        end
    end
    if pending > 0 then
        ns.Print(string.format("（%d 件物品资料加载中，稍后再执行 /ah ilvl 可看到完整清单）", pending))
    end
end

local init = CreateFrame("Frame")
init:RegisterEvent("PLAYER_LOGIN")
init:RegisterEvent("BAG_UPDATE_DELAYED")
init:RegisterEvent("ITEM_DATA_LOAD_RESULT")
init:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
init:RegisterEvent("UNIT_INVENTORY_CHANGED")
init:SetScript("OnEvent", function(_, event, arg1, arg2)
    if not ns.db then
        return
    end
    if event == "PLAYER_LOGIN" then
        ns.SetItemLevelOverlay(ns.db[ENABLE_KEY])
        return
    end
    if not ns.db[ENABLE_KEY] then
        return
    end
    if event == "BAG_UPDATE_DELAYED" then
        RequestFullPass()
    elseif event == "ITEM_DATA_LOAD_RESULT" then
        if arg2 == false then
            -- 加载失败：清掉"已请求"标记，允许后续重试
            loadRequested = {}
        end
        -- 资料到达事件可能成批出现，按 LOAD_RETRY_INTERVAL 节流；
        -- 只重试拿不到装等的那几项，不做全量扫描
        local now = GetTime()
        if now - lastLoadRetry >= LOAD_RETRY_INTERVAL then
            lastLoadRetry = now
            RetryPendingRecords()
        end
    elseif event == "PLAYER_EQUIPMENT_CHANGED" then
        EnqueueEquipSlot(arg1)
    elseif event == "UNIT_INVENTORY_CHANGED" then
        if arg1 == "player" then
            EnqueueAllEquipment()
        end
    end
end)
