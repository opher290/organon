-- Waylaid Crates: lookup, cheapest-first ordering, tooltip lines, and the settings page with its preview.
local Helpers = dofile("tools/tests/helpers.lua")
local env, ns = Helpers.load("Organon")
Helpers.fire(env, "ADDON_LOADED", "Organon")
local C = ns.WaylaidCrates
assert(C.Lookup("Waylaid Crate: Apprentice Ore"), "lookup by name")
assert(C.Lookup("Waylaid Crate: Earthly Expert Herbs"), "lookup herbs")
assert(not C.Lookup("Linen Cloth"), "other items ignored")
assert(not C.Lookup("Waylaid Crate: Nonsense"), "unknown crate")
local prices = { [2770] = 50, [2771] = 40 }
local opts = C.Options(C.Lookup("Waylaid Crate: Apprentice Ore"), function(id) return prices[id] end)
assert(opts[1].id == 2771 and opts[1].cost == 800 and opts[2].cost == 1000, "cheapest first")
opts = C.Options(C.Lookup("Waylaid Crate: Apprentice Ore"), function(id) return id == 2770 and 5 or nil end)
assert(opts[1].id == 2770 and opts[2].cost == nil, "unpriced last")
assert(C.Money(12345):find("1", 1, true), "money")
-- tooltip lines, with a stand-in Auctionator
env.Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(_, id) return prices[id] end } } }
local lines = {}
local tip = { AddLine = function(_, t) lines[#lines + 1] = t end, AddDoubleLine = function(_, a, b) lines[#lines + 1] = a .. "|" .. b end }
assert(not C.Decorate(tip, "Waylaid Crate: Apprentice Ore", false), "off by default")
ns.db.tooltips.waylaidCrates = true
assert(C.Decorate(tip, "Waylaid Crate: Apprentice Ore", false) and #lines == 1, "favor line only")
lines = {}
assert(C.Decorate(tip, "Waylaid Crate: Apprentice Ore", true) and #lines == 3, "favor + both options")
assert(not C.Decorate(tip, "Iron Ore", true), "not a crate")
ns.db.tooltips.waylaidCrates = false
ns.SettingsWindow.Show("Tooltips")
local frame = ns.SettingsWindow.GetFrame()
Helpers.hoverAll(frame)
local text = table.concat(Helpers.texts(frame), "\n")
assert(text:find("Waylaid Crate Prices", 1, true) and text:find("Hold Shift to show more details", 1, true), "page and preview")
print("PASS: Waylaid Crates")
-- Craftsman's Writs
assert(C.WritItem("Craftsman's Writ: Dark Leather Shoulders") == "Dark Leather Shoulders", "writ name")
assert(not C.WritItem("Waylaid Crate: Apprentice Ore"), "not a writ")
env.GetItemInfoInstant = function(name) return name == "Dark Leather Shoulders" and 777 or nil end
prices[777] = 200
local wl = {}
local wtip = { AddDoubleLine = function(_, a, b) wl[#wl + 1] = a .. "|" .. b end }
assert(not C.DecorateWrit(wtip, "Craftsman's Writ: Dark Leather Shoulders"), "writs off by default")
ns.db.tooltips.craftsmansWrits = true
assert(C.DecorateWrit(wtip, "Craftsman's Writ: Dark Leather Shoulders") and #wl == 1 and wl[1]:find("Craftsman's Writ|", 1, true), "writ line")
assert(ns.db.tooltips.writItems["Dark Leather Shoulders"] == 777, "name learnt")
print("PASS: Craftsman's Writs")
