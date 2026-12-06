local _, ns = ...

-- 12.x 起 C_Container.UseContainerItem 是受限接口（受保护/污染校验），
-- 逐件“右键使用”在商人处已不再可靠；官方改为一次性出售所有灰色物品：
-- C_MerchantFrame.SellAllJunkItems()（商人界面“出售所有垃圾”按钮走的就是它）。
local function CountJunkItems()
    if C_MerchantFrame and C_MerchantFrame.GetNumJunkItems then
        local ok, count = pcall(C_MerchantFrame.GetNumJunkItems)
        if ok and type(count) == "number" then
            return count
        end
    end

    local count = 0
    for bag = 0, NUM_BAG_SLOTS do
        local numSlots = C_Container.GetContainerNumSlots(bag) or 0
        for slot = 1, numSlots do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.quality == Enum.ItemQuality.Poor then
                count = count + (info.stackCount or 1)
            end
        end
    end
    return count
end

-- 仅在客户端没有新接口时才走的旧路径
local function SellJunkItemsLegacy()
    for bag = 0, NUM_BAG_SLOTS do
        local numSlots = C_Container.GetContainerNumSlots(bag) or 0
        for slot = 1, numSlots do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.quality == Enum.ItemQuality.Poor and not info.isLocked then
                pcall(C_Container.UseContainerItem, bag, slot)
            end
        end
    end
end

local function IsMerchantOpen()
    return MerchantFrame ~= nil and MerchantFrame:IsShown()
end

-- 返回出售前的灰色物品数量
function ns.SellJunkItems(announce)
    if announce and not IsMerchantOpen() then
        ns.Print("没有打开商人界面，无法出售")
        return 0
    end

    local count = CountJunkItems()

    local sellAll = C_MerchantFrame and C_MerchantFrame.SellAllJunkItems
    if sellAll then
        local ok, err = pcall(sellAll)
        if not ok and announce then
            ns.Print("调用出售接口失败：" .. tostring(err))
        end
    elseif IsMerchantOpen() then
        -- 接口不存在时才逐件出售；不能因为报错就退回旧接口，避免污染商人界面
        SellJunkItemsLegacy()
    end

    if announce then
        if count > 0 then
            ns.Print(string.format("已请求出售 %d 件灰色物品", count))
        else
            ns.Print("没有发现灰色物品（或商人数据尚未就绪）")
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

-- 自动卖灰。商人面板刚弹出时商人数据可能还没就绪（“出售所有垃圾”按钮此时还是灰的），
-- 所以打开后先立刻试一次，再延迟补两次；卖过之后再调用是无害的空操作。
local function AutoSellTick(verbose)
    if not ns.db or not ns.db.autoSell then
        return
    end
    local count = CountJunkItems()
    ns.SellJunkItems(false)
    if count > 0 then
        ns.Print(string.format("自动出售：%d 件灰色物品", count))
    elseif verbose then
        ns.Print("自动出售：没有发现灰色物品")
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("MERCHANT_SHOW")
frame:SetScript("OnEvent", function(_, event)
    if event ~= "MERCHANT_SHOW" or not ns.db then
        return
    end
    if ns.db.autoRepair then
        ns.RepairAllItems(false)
    end
    if ns.db.autoSell then
        AutoSellTick(true)
        C_Timer.After(0.25, function() AutoSellTick(false) end)
        C_Timer.After(1.2, function() AutoSellTick(false) end)
    end
end)
