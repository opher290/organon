-- Organon: Tooltips > Content > Items: Waylaid Crates. Hover a crate and the tooltip names the cheapest item to fill
-- it with, priced from Auctionator; hold Shift to list every option. Off until the player turns it on.
local _, ns = ...
local L = ns.L

local Crates = {}
ns.WaylaidCrates = Crates

-- each crate takes ONE of its bundles: { item id, how many }, as the game's tooltip lists them (checked Dec 2026)
local DATA = {
    ["apprentice herbs"] = { {765,20}, {785,10}, {2449,10}, {2447,20}, {2450,10} },
    ["apprentice ore"] = { {2770,20}, {2771,20} },
    ["apprentice textiles"] = { {2589,40}, {2318,20} },
    ["apprentice curiosities"] = { {10939,4}, {10940,20}, {10978,6}, {11084,2} },
    ["apprentice fabrics"] = { {4231,2}, {2996,20} },
    ["apprentice ingots"] = { {2841,10}, {2840,20}, {3576,20} },
    ["apprentice parts"] = { {4363,4}, {4359,16}, {4361,16} },
    ["journeyman herbs"] = { {2453,10}, {3356,10}, {3355,10}, {3820,10}, {3369,10} },
    ["journeyman ore"] = { {2772,20}, {2775,10} },
    ["journeyman textiles"] = { {2319,20}, {2592,20}, {4306,40} },
    ["journeyman curiosities"] = { {11138,6}, {11139,2}, {11082,4}, {11083,20} },
    ["journeyman fabrics"] = { {4233,2}, {2997,6}, {4305,10} },
    ["journeyman ingots"] = { {2842,10}, {3575,20} },
    ["journeyman parts"] = { {4382,4}, {4375,7}, {4371,8}, {10558,45} },
    ["earthly expert herbs"] = { {3357,20}, {3358,10}, {3821,10}, {3818,10} },
    ["flowering expert herbs"] = { {8831,20}, {8836,10}, {4625,10}, {3819,10} },
    ["expert ore"] = { {2776,10}, {3858,20} },
    ["expert textiles"] = { {4234,20}, {4338,40} },
    ["expert curiosities"] = { {11135,4}, {11137,20}, {11178,2}, {11177,6} },
    ["expert fabrics"] = { {4236,2}, {4339,8} },
    ["expert ingots"] = { {3577,10}, {3859,15}, {3860,20} },
    ["expert parts"] = { {4387,8}, {10561,5}, {10559,5}, {10560,12} },
    ["earthly artisan herbs"] = { {13464,10}, {8838,20}, {8845,10}, {8839,10}, {8846,10} },
    ["flowering artisan herbs"] = { {13465,20}, {13466,20}, {13467,20}, {13463,20} },
    ["artisan ore"] = { {7911,10}, {10620,20}, {11370,20} },
    ["artisan textiles"] = { {4304,20}, {14047,40}, {8170,20} },
    ["artisan curiosities"] = { {14344,2}, {14343,6}, {11176,20}, {11175,4} },
    ["artisan fabrics"] = { {8172,2}, {14048,8} },
    ["artisan ingots"] = { {6037,10}, {12359,20}, {11371,2} },
    ["artisan parts"] = { {16000,2}, {15994,5}, {18631,5} },
}
Crates.DATA = DATA

local function enabled()
    return ns.db and ns.db.tooltips and ns.db.tooltips.waylaidCrates == true
end
function Crates.IsEnabled() return enabled() end

function Crates.HasAuctionator()
    local A = _G.Auctionator
    return A ~= nil and A.API ~= nil and A.API.v1 ~= nil and A.API.v1.GetAuctionPriceByItemID ~= nil
end

local function auctionPrice(id)
    if not Crates.HasAuctionator() then return nil end
    local ok, price = pcall(_G.Auctionator.API.v1.GetAuctionPriceByItemID, "Organon", id)
    if ok and type(price) == "number" and price > 0 then return price end
    return nil
end

-- the bundles for a crate's name ("Waylaid Crate: Apprentice Ore"), or nil when it is not a crate we know
function Crates.Lookup(name)
    if type(name) ~= "string" or not name:lower():find("waylaid crate", 1, true) then return nil end
    local text = name:lower():gsub("^%s*waylaid crate%s*:?%s*", ""):gsub("%s+$", "")
    if DATA[text] then return DATA[text] end
    -- a longer name that still holds one crate's name
    local found
    for key, bundles in pairs(DATA) do
        if text:find(key, 1, true) then
            if found then return nil end
            found = bundles
        end
    end
    return found
end

-- Every bundle with its price, cheapest first; bundles with no price follow. [i] = { id, count, cost = copper | nil }
function Crates.Options(bundles, priceOf)
    priceOf = priceOf or auctionPrice
    local list = {}
    for _, b in ipairs(bundles) do
        local price = priceOf(b[1])
        list[#list + 1] = { id = b[1], count = b[2], cost = price and price * b[2] or nil }
    end
    table.sort(list, function(a, b)
        if (a.cost ~= nil) ~= (b.cost ~= nil) then return a.cost ~= nil end
        if a.cost and a.cost ~= b.cost then return a.cost < b.cost end
        return a.id < b.id
    end)
    return list
end

local ICON = {
    g = "|TInterface\\MoneyFrame\\UI-GoldIcon:14:14:0:0|t",
    s = "|TInterface\\MoneyFrame\\UI-SilverIcon:14:14:0:0|t",
    c = "|TInterface\\MoneyFrame\\UI-CopperIcon:14:14:0:0|t",
}
function Crates.Money(copper)
    copper = math.floor(copper + 0.5)
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local parts = {}
    if g > 0 then parts[#parts + 1] = g .. ICON.g end
    if s > 0 or g > 0 then parts[#parts + 1] = s .. ICON.s end
    -- always end on copper, like Auctionator's own lines, so the right edges line up
    parts[#parts + 1] = c .. ICON.c
    return table.concat(parts, " ")
end

local function itemName(id)
    local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
    if not name and GetItemInfo then name = GetItemInfo(id) end
    if not name and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
    return name or ("[" .. id .. "]")
end

local function optionLine(o)
    return o.count .. " x " .. itemName(o.id), o.cost and Crates.Money(o.cost) or L["no price"]
end

-- Adds the lines to a tooltip; returns true when it did.
function Crates.Decorate(tooltip, name, shift)
    if not enabled() then return false end
    local bundles = Crates.Lookup(name)
    if not bundles then return false end
    if not Crates.HasAuctionator() then
        tooltip:AddLine(L["Waylaid Crates need Auctionator for prices."], 0.7, 0.7, 0.7)
        return true
    end
    local options = Crates.Options(bundles)
    if not options[1].cost then
        tooltip:AddLine(L["No Auctionator prices yet: scan the auction house."], 0.7, 0.7, 0.7)
        return true
    end
    local best = options[1]
    tooltip:AddDoubleLine(L["Merchant's Favor"], Crates.Money(best.cost), 1, 0.82, 0, 1, 1, 1)
    if shift then
        for i, o in ipairs(options) do
            local left, right = optionLine(o)
            if i == 1 then tooltip:AddDoubleLine(left, right, 0.1, 1, 0.1, 1, 1, 1)
            else tooltip:AddDoubleLine(left, right, 1, 1, 1, 1, 1, 1) end
        end
    end
    return true
end

-- Craftsman's Writs: "Craftsman's Writ: <item>" asks for one copy of <item>; show its Auction price.
local function writsEnabled()
    return ns.db and ns.db.tooltips and ns.db.tooltips.craftsmansWrits == true
end
function Crates.WritsEnabled() return writsEnabled() end

function Crates.WritItem(name)
    if type(name) ~= "string" then return nil end
    local item = name:match("^%s*[Cc]raftsman'?s Writ:%s*(.-)%s*$")
    if not item or item == "" then return nil end
    return item
end

function Crates.ResolveItemID(itemName)
    local known = ns.db.tooltips.writItems
    if type(known) == "table" and known[itemName] then return known[itemName] end
    local id
    if C_Item and C_Item.GetItemInfoInstant then id = C_Item.GetItemInfoInstant(itemName) end
    if not id and GetItemInfoInstant then id = GetItemInfoInstant(itemName) end
    if type(id) == "number" then
        if type(known) ~= "table" then known = {}; ns.db.tooltips.writItems = known end
        known[itemName] = id
        return id
    end
end

-- Adds the Craftsman's Writ line; returns true when it did.
function Crates.DecorateWrit(tooltip, name, priceOf)
    if not writsEnabled() then return false end
    local item = Crates.WritItem(name)
    if not item then return false end
    local id = Crates.ResolveItemID(item)
    local price = id and (priceOf or auctionPrice)(id)
    tooltip:AddDoubleLine(L["Craftsman's Writ"], price and Crates.Money(price) or L["no price"], 1, 0.82, 0, 1, 1, 1)
    return true
end

-- Another addon adds "Item ID" before we run; move that line back to the bottom.
local function keepItemIDLast(tooltip)
    local name = tooltip.GetName and tooltip:GetName()
    if not name or not tooltip.NumLines then return end
    local n = tooltip:NumLines()
    local function line(side, i) return _G[name .. side .. i] end
    local k
    for i = 1, n do
        local fs = line("TextLeft", i)
        local fr = line("TextRight", i)
        local t = ((fs and fs:GetText()) or "") .. ((fr and fr:GetText()) or "")
        if t:find("Item ID", 1, true) then k = i end
    end
    if not k or k == n then return end
    local function grab(i)
        local l, r = line("TextLeft", i), line("TextRight", i)
        local rec = { l = l:GetText(), r = r and r:GetText() }
        rec.lc = { l:GetTextColor() }
        if r then rec.rc = { r:GetTextColor() } end
        return rec
    end
    local function put(i, rec)
        local l, r = line("TextLeft", i), line("TextRight", i)
        l:SetText(rec.l); l:SetTextColor(unpack(rec.lc))
        if r then
            r:SetText(rec.r); if rec.rc then r:SetTextColor(unpack(rec.rc)) end
            if rec.r and rec.r ~= "" then r:Show() else r:Hide() end
        end
    end
    local saved = grab(k)
    for i = k, n - 1 do put(i, grab(i + 1)) end
    put(n, saved)
end

local function onItemTooltip(tooltip, data)
    if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
    if not enabled() and not writsEnabled() then return end
    local id = data and data.id
    local name = id and itemName(id)
    if (not name or name:sub(1, 1) == "[") and tooltip.GetItem then name = tooltip:GetItem() end
    local all = ns.db.tooltips.waylaidCratesAll == true and IsShiftKeyDown and IsShiftKeyDown()
    local ok = Crates.Decorate(tooltip, name, all) or Crates.DecorateWrit(tooltip, name)
    if ok then keepItemIDLast(tooltip); tooltip.organonCrate = true; tooltip:Show() end
end

function Crates.Start()
    if Crates.started then return end
    Crates.started = true
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, onItemTooltip)
    end
    -- Shift pressed or let go while the tooltip is up: draw it again
    ns:RegisterEvent("MODIFIER_STATE_CHANGED", function()
        if enabled() and ns.db.tooltips.waylaidCratesAll and GameTooltip and GameTooltip.organonCrate and GameTooltip:IsShown() then
            if GameTooltip.RefreshData then GameTooltip:RefreshData() end
        end
    end)
    if GameTooltip and GameTooltip.HookScript then
        GameTooltip:HookScript("OnTooltipCleared", function(self) self.organonCrate = nil end)
    end
end
