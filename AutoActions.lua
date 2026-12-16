local _, ns = ...

-- 12.x 起 C_Container.UseContainerItem 在商人界面打开时就等于“出售该物品”，
-- 官方的一次性出售仍是 C_MerchantFrame.SellAllJunkItems()，但它有个老毛病：
-- 只要背包里有一件商人拒收的灰色物品（任务物品等，hasNoValue = true），
-- 整个“出售所有垃圾”就会中断，表现就是“点了按钮没反应/没卖几件”。
-- 所以这里以官方接口为主，再用逐件出售兜底，保证能卖的都卖掉。

local SWEEP_DELAY = 0.05      -- 逐件出售的间隔，太快容易被服务器丢请求
local SWEEP_MAX_ITEMS = 200
local sweepQueue

local function IsMerchantOpen()
    return MerchantFrame ~= nil and MerchantFrame:IsShown()
end

-- 收集背包（含各背包栏）里的灰色物品
-- onlySellable 为真时跳过商人拒收的物品
local function CollectJunk(onlySellable)
    local list = {}
    for bag = 0, NUM_BAG_SLOTS do
        local slots = C_Container.GetContainerNumSlots(bag) or 0
        for slot = 1, slots do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.quality == Enum.ItemQuality.Poor and not info.isLocked then
                if not onlySellable or not info.hasNoValue then
                    list[#list + 1] = { bag = bag, slot = slot, info = info }
                end
            end
        end
    end
    return list
end

local function CountJunkItems()
    if C_MerchantFrame and C_MerchantFrame.GetNumJunkItems then
        local ok, count = pcall(C_MerchantFrame.GetNumJunkItems)
        if ok and type(count) == "number" then
            return count
        end
    end

    local count = 0
    for _, entry in ipairs(CollectJunk(false)) do
        count = count + (entry.info.stackCount or 1)
    end
    return count
end

local function SweepStep()
    if not sweepQueue then
        return
    end
    if not IsMerchantOpen() then
        sweepQueue = nil
        return
    end

    local entry = table.remove(sweepQueue, 1)
    if entry then
        local info = C_Container.GetContainerItemInfo(entry.bag, entry.slot)
        if info and info.quality == Enum.ItemQuality.Poor and not info.hasNoValue and not info.isLocked then
            -- 商人界面打开时，对背包物品使用 = 出售
            pcall(C_Container.UseContainerItem, entry.bag, entry.slot)
        end
    end

    if #sweepQueue > 0 then
        C_Timer.After(SWEEP_DELAY, SweepStep)
    else
        sweepQueue = nil
    end
end

-- 逐件补卖：跳过商人拒收的灰色物品，不会因为一件卖不掉就整体失败
local function SweepRemainingJunk()
    if sweepQueue or not IsMerchantOpen() then
        return
    end

    local list = CollectJunk(true)
    if #list == 0 then
        return
    end
    if #list > SWEEP_MAX_ITEMS then
        for i = #list, SWEEP_MAX_ITEMS + 1, -1 do
            list[i] = nil
        end
    end

    sweepQueue = list
    SweepStep()
end

-- 旧客户端（没有 SellAllJunkItems）才走这条：逐件出售
local function SellJunkItemsLegacy()
    for _, entry in ipairs(CollectJunk(true)) do
        pcall(C_Container.UseContainerItem, entry.bag, entry.slot)
    end
end

-- 返回出售前的灰色物品数量（knownCount 用于避免重复统计）
function ns.SellJunkItems(announce, knownCount)
    if not IsMerchantOpen() then
        if announce then
            ns.Print("没有打开商人界面，无法出售")
        end
        return 0
    end

    local count = knownCount or CountJunkItems()
    local sellAll = C_MerchantFrame and C_MerchantFrame.SellAllJunkItems

    if sellAll then
        local ok, err = pcall(sellAll)
        if not ok and announce then
            ns.Print("调用出售接口失败：" .. tostring(err))
        end
        -- 一键出售可能被拒收物品卡住，稍后补卖能卖的部分
        C_Timer.After(0.4, SweepRemainingJunk)
        C_Timer.After(1.5, SweepRemainingJunk)
    else
        -- 接口不存在时才退回旧方式；不能因为报错就退回，避免无谓的界面污染
        SellJunkItemsLegacy()
    end

    if announce then
        local blocked = 0
        for _, entry in ipairs(CollectJunk(false)) do
            if entry.info.hasNoValue then
                blocked = blocked + 1
            end
        end

        if count > 0 then
            ns.Print(string.format("已请求出售 %d 件灰色物品", count))
        else
            ns.Print("没有发现灰色物品（或商人数据尚未就绪）")
        end
        if blocked > 0 then
            ns.Print(string.format("注意：有 %d 件灰色物品商人拒收（多为任务物品），会自动跳过，需要手动处理", blocked))
        end
    end

    return count
end

function ns.RepairAllItems(announce)
    if type(CanMerchantRepair) ~= "function" or not CanMerchantRepair() then
        if announce then
            ns.Print(IsMerchantOpen() and "该商人无法修理" or "没有打开商人界面，无法修理")
        end
        return false
    end

    local useGuild = type(CanGuildBankRepair) == "function" and CanGuildBankRepair()
    local repairAll = _G.RepairAllItems
    if type(repairAll) ~= "function" then
        return false
    end

    local ok = pcall(repairAll, useGuild)
    if announce then
        if ok then
            ns.Print(useGuild and "已使用公会资金修理全部装备" or "已修理全部装备")
        else
            ns.Print("修理失败")
        end
    end
    return ok
end

-- 给 /ah debug 用：列出灰色物品，并标出商人不收的那些
function ns.GetJunkReport(limit)
    local lines = {}
    for _, entry in ipairs(CollectJunk(false)) do
        local info = entry.info
        local name = info.hyperlink or info.itemName or "?"
        if info.hasNoValue then
            lines[#lines + 1] = name .. " |cffff5555商人拒收|r"
        else
            lines[#lines + 1] = name .. " 可出售"
        end
        if limit and #lines >= limit then
            break
        end
    end
    return lines
end

-- 暴雪“出售所有垃圾”按钮：遇到拒收物品会整体失败，
-- 所以确认之后补一次逐件出售，让按钮真正做到“点了就卖”。
-- 只追加脚本，不改动按钮本身的外观与提示。
local hookedSellAllButton = false
local function HookMerchantSellAllButton()
    if hookedSellAllButton then
        return
    end
    local button = _G.MerchantSellAllJunkButton
    if not button or type(button.HookScript) ~= "function" then
        return
    end
    hookedSellAllButton = true

    -- 正常走确认弹窗时，确认后再补卖被拒收物品卡住的剩余部分
    if EventRegistry and EventRegistry.RegisterCallback then
        pcall(EventRegistry.RegisterCallback, EventRegistry,
            "MerchantFrame.SellAllJunkButtonConfirmed",
            function()
                C_Timer.After(0.2, SweepRemainingJunk)
            end,
            "AntiHarmonySellJunk")
    end

    -- 弹窗弹不出来（按钮表现为“点了没反应”）时，也把能卖的卖掉
    button:HookScript("OnClick", function()
        C_Timer.After(0.1, function()
            local popupShown = type(StaticPopup_IsCustomGenericConfirmationShown) == "function"
                and StaticPopup_IsCustomGenericConfirmationShown()
            if not popupShown then
                C_Timer.After(0.3, SweepRemainingJunk)
            end
        end)
    end)
end

local autoSellToken = 0

-- announceNoJunk 只在最后一次重试时为真：商人数据未就绪时先不打印“没有发现灰色物品”
local function AutoSellTick(announceNoJunk)
    if not ns.db or not ns.db.autoSell or not IsMerchantOpen() then
        return true
    end

    local count = CountJunkItems()
    if count > 0 then
        ns.SellJunkItems(false, count)
        ns.Print(string.format("自动出售：%d 件灰色物品", count))
        return true
    end
    if announceNoJunk then
        ns.Print("自动出售：没有发现灰色物品")
        return true
    end
    return false
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("MERCHANT_SHOW")
frame:SetScript("OnEvent", function(_, event)
    if event ~= "MERCHANT_SHOW" or not ns.db then
        return
    end

    HookMerchantSellAllButton()

    if ns.db.autoRepair then
        ns.RepairAllItems(false)
    end

    if ns.db.autoSell then
        -- 商人数据刚打开时可能还没就绪：先立即尝试，0.25s / 1.2s 再补两次；
        -- 一旦某次发现并请求出售，后续重试即停止，避免重复调用 SellAllJunkItems
        autoSellToken = autoSellToken + 1
        local token = autoSellToken
        local function Tick(announceNoJunk)
            if token ~= autoSellToken then
                return true
            end
            return AutoSellTick(announceNoJunk)
        end
        if not Tick(false) then
            C_Timer.After(0.25, function()
                if not Tick(false) then
                    C_Timer.After(0.95, function()
                        -- 仍未发现时，由最后一次重试给出“没有发现灰色物品”
                        Tick(true)
                    end)
                end
            end)
        end
    end
end)
