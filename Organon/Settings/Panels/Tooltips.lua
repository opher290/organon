-- Organon: the Tooltips page, laid out like FlareUI's: a "Content" section for what tooltips say about items.
local _, ns = ...
local L = ns.L
local P = ns.Preview

local GOLD = { 1, 0.82, 0 }
local GREEN = { 0.1, 1, 0.1 }
local WHITE = { 1, 1, 1 }
local GREY = { 0.6, 0.6, 0.6 }

-- a crate tooltip with the added lines
local cratePreview = P.New(function(canvas)
    local w = math.min(250, canvas.width)
    local x = math.floor((canvas.width - w) / 2)
    local H = 68
    canvas:Fill("bg", x, 0, w, H, 0.03, 0.03, 0.03, 0.95)
    canvas:Outline("edge", x, 0, w, H, 0.32, 0.30, 0.27, 1)
    canvas:Text("name", L["Waylaid Crate: Apprentice Ore"], x + 8, 8, "small", { 0.12, 1, 0 })
    canvas:Text("sell", L["Auction"], x + 8, 28, "small", GOLD)
    canvas:Text("sellp", "2s 30c", x + w - 8, 28, "small", WHITE, "RIGHT")
    canvas:Text("rule", L["Merchant's Favor"], x + 8, 46, "small", GOLD)
    canvas:Text("price", "2s", x + w - 8, 46, "small", WHITE, "RIGHT")
    return H
end)

local allPreview = P.New(function(canvas)
    local w = math.min(250, canvas.width)
    local x = math.floor((canvas.width - w) / 2)
    local H = 88
    canvas:Fill("bg", x, 0, w, H, 0.03, 0.03, 0.03, 0.95)
    canvas:Outline("edge", x, 0, w, H, 0.32, 0.30, 0.27, 1)
    canvas:Text("head", L["Merchant's Favor"], x + 8, 8, "small", GOLD)
    canvas:Text("headp", "2s", x + w - 8, 8, "small", WHITE, "RIGHT")
    canvas:Text("a", "10 x Earthroot", x + 8, 28, "small", GREEN)
    canvas:Text("ap", "2s", x + w - 8, 28, "small", WHITE, "RIGHT")
    canvas:Text("b", "20 x Silverleaf", x + 8, 44, "small", WHITE)
    canvas:Text("bp", "2s 20c", x + w - 8, 44, "small", WHITE, "RIGHT")
    canvas:Text("id", "Item ID 248682", x + 8, 62, "small", GREY)
    return H
end)

local writPreview = P.New(function(canvas)
    local w = math.min(250, canvas.width)
    local x = math.floor((canvas.width - w) / 2)
    local H = 68
    canvas:Fill("bg", x, 0, w, H, 0.03, 0.03, 0.03, 0.95)
    canvas:Outline("edge", x, 0, w, H, 0.32, 0.30, 0.27, 1)
    canvas:Text("name", L["Craftsman's Writ: Dark Leather Shoulders"], x + 8, 8, "small", { 0.2, 0.55, 1 })
    canvas:Text("vendor", L["Vendor"], x + 8, 28, "small", GOLD)
    canvas:Text("vendorp", "1c", x + w - 8, 28, "small", WHITE, "RIGHT")
    canvas:Text("sell", L["Craftsman's Writ"], x + 8, 46, "small", GOLD)
    canvas:Text("sellp", "2s 0c", x + w - 8, 46, "small", WHITE, "RIGHT")
    return H
end)

ns.SettingsUI.AddPage(L["Tooltips"], function(content)
    local stack = ns.Widgets.Stack(content, { x = 8, y = -8 })
    stack:Section(L["Content"])
    stack:Checkbox(L["Waylaid Crate Prices"],
        function() return ns.WaylaidCrates.IsEnabled() end,
        function(value) ns.db.tooltips.waylaidCrates = value end, true, {
            desc = L["Adds a Favor line to a Waylaid Crate's tooltip: the cheapest item that fills it, priced from Auctionator's last scan. Needs Auctionator."],
                        default = L["Off"], needs = "Auctionator", preview = cratePreview, previewHeight = 68,
        })
    stack:Checkbox(L["Hold Shift to show more details"],
        function() return ns.db.tooltips.waylaidCratesAll == true end,
        function(value) ns.db.tooltips.waylaidCratesAll = value end,
        function() return ns.WaylaidCrates.IsEnabled() end, {
            desc = L["Holding Shift over a crate also lists every item it takes, cheapest first, under the Favor line. Off: the Favor line alone shows."],
            default = L["Off"], child = true, needs = L["Waylaid Crate Prices"], preview = allPreview, previewHeight = 88,
            isDisabled = function() return not ns.WaylaidCrates.IsEnabled() end,
        })
    stack:Checkbox(L["Craftsman's Writs"],
        function() return ns.db.tooltips.craftsmansWrits == true end,
        function(value) ns.db.tooltips.craftsmansWrits = value end, true, {
            desc = L["Items tooltips: hover a Craftsman's Writ and a Craftsman's Writ line shows Auctionator's price for the item it asks for. Needs Auctionator."],
            default = L["Off"], needs = "Auctionator", preview = writPreview, previewHeight = 68,
        })
    if not ns.WaylaidCrates.HasAuctionator() then
        stack:Paragraph(L["Auctionator is not loaded, so crate tooltips have no prices."])
    end
end, L["Interface"], "Interface\\Icons\\INV_Crate_01", L["What tooltips say about items."])
