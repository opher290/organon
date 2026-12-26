-- Organon: sells the items on the "Marked for Vendor" list when a vendor window opens. FlareUI (and Blizzard's own
-- "Sell All Junk") sell only grey items, so anything else the player marked is sold here, in the same visit.
-- Hold Shift while opening the vendor to skip it. Blizzard's buyback keeps the last 12 sold items, so no more than 12
-- stacks are sold per visit; open the vendor again for the rest.
local _, ns = ...
local L = ns.L

local Vendor = {}
ns.JunkVendor = Vendor

local MAX_PER_VISIT = 12

function Vendor.Enabled()
    return ns.db ~= nil and ns.db.junk ~= nil and ns.db.junk.autoVendor == true
end

local function bagRange()
    local last = (NUM_BAG_SLOTS or 4)
    if Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag then last = math.max(last, Enum.BagIndex.ReagentBag) end
    return 0, last
end

-- { { bag, slot, link, value }, ... } every stack marked for the vendor that the vendor would buy
function Vendor.Stacks()
    local out = {}
    if not (ns.db and ns.db.junk) then return out end
    local first, last = bagRange()
    for bag = first, last do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and not info.isLocked and ns.JunkRules.GetMark(info.itemID) == "junk" then
                local price = select(11, C_Item.GetItemInfo(info.itemID))
                if type(price) == "number" and price > 0 then
                    out[#out + 1] = { bag = bag, slot = slot, link = info.hyperlink, value = price * (info.stackCount or 1) }
                end
            end
        end
    end
    return out
end

-- Sells up to one visit's worth. Returns how many stacks went and what they fetched, in copper.
function Vendor.Sell()
    local sold, total = 0, 0
    for _, stack in ipairs(Vendor.Stacks()) do
        if sold >= MAX_PER_VISIT then break end
        C_Container.UseContainerItem(stack.bag, stack.slot)
        sold, total = sold + 1, total + stack.value
    end
    if sold > 0 then
        local money = GetCoinTextureString and GetCoinTextureString(total) or tostring(total)
        ns:Print(string.format(L["Sold %d Marked for Vendor stacks for %s."], sold, money))
    end
    return sold, total
end

ns:RegisterEvent("MERCHANT_SHOW", function()
    if not Vendor.Enabled() then return end
    if IsShiftKeyDown and IsShiftKeyDown() then return end
    Vendor.Sell()
end)
