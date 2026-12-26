-- Organon: Junk rules. Which stacks in the bags may be offered for deleting, and the player's own marks.
-- Nothing here deletes anything; Window.lua does that, one deliberate click at a time.
--   marks:  OrganonDB.junk.marks[itemID] = "junk" | "keep" (account-wide, by item ID)
--   listed: a grey item, or one marked junk that is common (white) quality or worse
--   never:  a keep-marked item, a quest item or quest starter, an equipment-set item, a locked slot,
--           a bound keepsake with no vendor value (unless the player marked it), anything above common quality
local _, ns = ...

local Rules = {}
ns.JunkRules = Rules

local POOR = (Enum and Enum.ItemQuality and Enum.ItemQuality.Poor) or 0
local COMMON = (Enum and Enum.ItemQuality and Enum.ItemQuality.Common) or 1
local MAX_BAG = (NUM_BAG_SLOTS or 4)

local function settings() return ns.db and ns.db.junk end

-- Marks ----------------------------------------------------------------------
local NEXT = { [false] = "junk", junk = "keep", keep = false }

function Rules.GetMark(id)
    Rules.Migrate()
    local s = settings()
    return s and s.marks[id] or nil
end

function Rules.SetMark(id, mark)
    local s = settings()
    if not s or type(id) ~= "number" then return end
    if mark ~= "junk" and mark ~= "keep" then mark = nil end
    s.marks[id] = mark
end

-- junk -> keep -> no mark. Returns the new mark (nil for none).
function Rules.CycleMark(id)
    local mark = NEXT[Rules.GetMark(id) or false] or nil
    Rules.SetMark(id, mark)
    return mark
end

-- Hidden stacks (middle click in the window): never listed again, account-wide.
-- It is the same as marking the item to keep: there is one keeper list. Items hidden by an older version are moved
-- onto it the first time they are read.
function Rules.Hide(id)
    Rules.SetMark(id, "keep")
end

function Rules.Migrate()
    local s = settings()
    if not s or not s.hidden then return end
    for id in pairs(s.hidden) do
        if s.marks[id] == nil then s.marks[id] = "keep" end
    end
    wipe(s.hidden)
end

function Rules.ClearHidden()
    local s = settings()
    if s then wipe(s.hidden) end
end

-- Auctionator's last scanned price for one item, in copper; nil without Auctionator or without a scan.
function Rules.HasAuctionator()
    return _G.Auctionator ~= nil and _G.Auctionator.API ~= nil and _G.Auctionator.API.v1 ~= nil
        and _G.Auctionator.API.v1.GetAuctionPriceByItemID ~= nil
end

function Rules.AuctionPrice(id)
    if not Rules.HasAuctionator() then return nil end
    local ok, price = pcall(_G.Auctionator.API.v1.GetAuctionPriceByItemID, "Organon", id)
    if ok and type(price) == "number" and price > 0 then return price end
    return nil
end

-- Auctionator's cache of what a vendor pays for one item, in copper.
function Rules.VendorPrice(id)
    if not Rules.HasAuctionator() or not _G.Auctionator.API.v1.GetVendorPriceByItemID then return nil end
    local ok, price = pcall(_G.Auctionator.API.v1.GetVendorPriceByItemID, "Organon", id)
    if ok and type(price) == "number" then return price end
    return nil
end

-- One slot ---------------------------------------------------------------------
-- Returns nil when the slot may not be listed, "pending" when item data is still loading,
-- else a record { bag, slot, id, link, icon, count, quality, value, confirm }.
-- confirm: a second Ctrl+click is needed (anything above grey).
function Rules.Check(bag, slot)
    Rules.Migrate()
    local s = settings()
    local info = C_Container.GetContainerItemInfo(bag, slot)
    if not info or not info.itemID or info.isLocked then return nil end
    local id = info.itemID
    local mark = s.marks[id]
    if mark == "keep" or s.hidden[id] then return nil end
    local quality = info.quality
    if quality == nil then return "pending" end
    local marked = mark == "junk"
    -- grey always; white when "Include white items" is on or the player marked it; nothing above white, ever
    if quality > COMMON or (quality > POOR and not marked and not s.includeWhite) then return nil end
    local quest = C_Container.GetContainerItemQuestInfo and C_Container.GetContainerItemQuestInfo(bag, slot)
    if quest and (quest.isQuestItem or quest.questID) then return nil end
    if C_Container.GetContainerItemEquipmentSetInfo and C_Container.GetContainerItemEquipmentSetInfo(bag, slot) then return nil end
    if not marked and info.isBound and info.hasNoValue then return nil end
    local count = info.stackCount or 1
    local value = 0
    local useAuctionator = s.useAuctionPrice and Rules.HasAuctionator()
    if not info.hasNoValue then
        -- vendor price: the game's, or Auctionator's own vendor cache when "Use Auctionator prices" is on
        local sell = select(11, C_Item.GetItemInfo(id))
        if useAuctionator then sell = Rules.VendorPrice(id) or sell end
        if sell == nil then return "pending" end
        value = sell * count
    end
    -- Use Auctionator prices: a stack is worth its auction price alone, even when that is below the vendor's.
    -- A bound item cannot be auctioned, and one never scanned has no auction price: both keep their vendor value.
    local auction = false
    if useAuctionator and not info.isBound then
        local each = Rules.AuctionPrice(id)
        if each then value, auction = each * count, true end
    end
    return {
        bag = bag, slot = slot, id = id, link = info.hyperlink, icon = info.iconFileID,
        count = count, quality = quality, value = value, auction = auction, confirm = quality > (s.oneClickQuality or POOR),
    }
end

-- The bags -----------------------------------------------------------------------
-- Regular bags only (family 0): a quiver, soul bag or profession bag holds things this never offers.
local function eachSlot(visit)
    for bag = 0, MAX_BAG do
        local _, family = C_Container.GetContainerNumFreeSlots(bag)
        if family == 0 or family == nil then
            for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do visit(bag, slot) end
        end
    end
end

-- free and total slots of the regular bags
function Rules.FreeSlots()
    local free, total = 0, 0
    for bag = 0, MAX_BAG do
        local n, family = C_Container.GetContainerNumFreeSlots(bag)
        if n and (family == 0 or family == nil) then
            free = free + n
            total = total + (C_Container.GetContainerNumSlots(bag) or 0)
        end
    end
    return free, total
end

local function cheaper(a, b)
    if a.value ~= b.value then return a.value < b.value end
    if a.bag ~= b.bag then return a.bag < b.bag end
    return a.slot < b.slot
end

-- The cheapest `limit` listable stacks, cheapest first, and whether some item data is still loading.
function Rules.Cheapest(limit)
    local list, pending = {}, false
    eachSlot(function(bag, slot)
        local r = Rules.Check(bag, slot)
        if r == "pending" then
            pending = true
        elseif r then
            list[#list + 1] = r
        end
    end)
    table.sort(list, cheaper)
    for i = #list, limit + 1, -1 do list[i] = nil end
    return list, pending
end

-- True while the slot still holds the stack the player chose and it still qualifies.
function Rules.StillJunk(entry)
    local info = C_Container.GetContainerItemInfo(entry.bag, entry.slot)
    if not info or info.itemID ~= entry.id or (info.stackCount or 1) ~= entry.count then return false end
    local r = Rules.Check(entry.bag, entry.slot)
    return type(r) == "table"
end
