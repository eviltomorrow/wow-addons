local _, ns = ...

-- 12.x 起 C_Container.UseContainerItem 是受限接口（受保护/污染校验），
-- 逐件“右键使用”在商人处已不再可靠；官方改为一次性出售所有灰色物品。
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

-- 旧版客户端兼容路径（仅在缺少 C_MerchantFrame.SellAllJunkItems 时使用）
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
        local ok = pcall(sellAll)
        -- 旧客户端接口失效时才退回逐件出售，且必须在商人界面内
        if not ok and IsMerchantOpen() then
            SellJunkItemsLegacy()
        end
    elseif IsMerchantOpen() then
        SellJunkItemsLegacy()
    end

    if announce then
        if count > 0 then
            ns.Print(string.format("正在出售 %d 件灰色物品", count))
        else
            ns.Print("背包里没有灰色物品")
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
        ns.SellJunkItems(false)
    end
end)
