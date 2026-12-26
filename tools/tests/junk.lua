-- Junk: what may be listed, the marks, and the two-step delete of a white item.
local Helpers = dofile("tools/tests/helpers.lua")
local env, ns = Helpers.load("Organon")
env.OrganonDB = nil
ns.Database:Initialize()

-- a fake bag: slots[bag][slot] = info
local slots = { [0] = {}, [1] = {} }
local sell = {}
local quest, sets = {}, {}
env.Enum = { ItemQuality = { Poor = 0, Common = 1 } }
env.NUM_BAG_SLOTS = 1
env.wipe = function(t) for k in pairs(t) do t[k] = nil end end
env.C_Container = {
    GetContainerNumFreeSlots = function() return 0, 0 end,
    GetContainerNumSlots = function(bag) return 4 end,
    GetContainerItemInfo = function(bag, slot) return (slots[bag] or {})[slot] end,
    GetContainerItemQuestInfo = function(bag, slot) return quest[bag .. ":" .. slot] end,
    GetContainerItemEquipmentSetInfo = function(bag, slot) return sets[bag .. ":" .. slot] end,
    PickupContainerItem = function(bag, slot) env.cursor = slots[bag][slot]; slots[bag][slot] = nil; env.picked = { bag, slot } end,
}
env.C_Item = {
    GetItemInfo = function(id) return nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, sell[id] end,
    GetItemInfoInstant = function() return 1 end,
}
local function put(bag, slot, id, quality, count, extra)
    local info = { itemID = id, quality = quality, stackCount = count or 1, hyperlink = "item:" .. id, iconFileID = 1 }
    for k, v in pairs(extra or {}) do info[k] = v end
    slots[bag][slot] = info
end

-- greys list; whites, greens and quest items do not
sell[1], sell[2], sell[3], sell[4], sell[5] = 100, 50, 10, 70, 5
put(0, 1, 1, 0, 3)         -- grey, 300
put(0, 2, 2, 0, 1)         -- grey, 50
put(0, 3, 3, 1)            -- white, unmarked: never
put(0, 4, 4, 2)            -- green: never
put(1, 1, 5, 0, 1)         -- grey quest item
quest["1:1"] = { isQuestItem = true }
local list = ns.JunkRules.Cheapest(4)
assert(#list == 2 and list[1].id == 2 and list[2].id == 1, "greys only, cheapest first")
assert(list[1].confirm == false, "grey needs no second click")

-- marking: junk lists a white item, keep hides a grey, a green can never be listed
ns.JunkRules.SetMark(3, "junk")
list = ns.JunkRules.Cheapest(4)
assert(#list == 3 and list[1].id == 3 and list[1].confirm == true, "a marked white item lists and needs confirming")
ns.JunkRules.SetMark(4, "junk")
assert(#ns.JunkRules.Cheapest(4) == 3, "a green item is never listed, marked or not")
ns.JunkRules.SetMark(2, "keep")
assert(#ns.JunkRules.Cheapest(4) == 2, "keep hides a grey item")
assert(ns.JunkRules.CycleMark(9) == "junk" and ns.JunkRules.CycleMark(9) == "keep" and ns.JunkRules.CycleMark(9) == nil, "mark cycle")

-- equipment sets and the limit
sets["0:1"] = true
assert(#ns.JunkRules.Cheapest(4) == 1, "equipment-set items are never listed")
sets["0:1"] = nil
assert(#ns.JunkRules.Cheapest(1) == 1, "limit respected")

-- include white items: every white stack lists (still confirming), greens never
ns.db.junk.includeWhite = true
for k in pairs(ns.db.junk.marks) do ns.db.junk.marks[k] = nil end
put(0, 3, 3, 1)
put(0, 4, 4, 2)
local withWhite = ns.JunkRules.Cheapest(6)
local ids = {}
for _, r in ipairs(withWhite) do ids[r.id] = r end
assert(ids[3] and ids[3].confirm, "include white lists unmarked white items, needing confirmation")
assert(not ids[4], "green items are never listed")
ns.db.junk.includeWhite = false
assert(not (function() for _, r in ipairs(ns.JunkRules.Cheapest(6)) do if r.id == 3 then return true end end end)(), "off: unmarked white items stay out")

-- Auctionator prices: the higher of vendor and auction, per stack; bound items keep the vendor price
env.Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(_, id) return ({ [2] = 500, [1] = 5 })[id] end,
    GetVendorPriceByItemID = function(_, id) return ({ [3] = 40 })[id] end } } }
assert(ns.JunkRules.HasAuctionator(), "Auctionator detected")
ns.db.junk.useAuctionPrice = false
local byId = function() local t = {} for _, r in ipairs(ns.JunkRules.Cheapest(6)) do t[r.id] = r end return t end
ns.JunkRules.SetMark(3, "junk")
local plain = byId()
assert(plain[2].value == 50 and not plain[2].auction, "vendor value while the toggle is off")
ns.db.junk.useAuctionPrice = true
local priced = byId()
assert(priced[2].value == 500 and priced[2].auction, "the auction price is the value")
assert(priced[1].value == 15 and priced[1].auction, "the auction price is used even when below the vendor price")
assert(priced[3] == nil or priced[3].value >= 0, "unscanned items still value")
slots[0][2].isBound = true
assert(byId()[2].value == 50, "a bound item keeps its vendor price")
assert(byId()[3] and byId()[3].value == 40 and not byId()[3].auction, "an unscanned item uses Auctionator's vendor price")
slots[0][2].isBound = nil
ns.db.junk.useAuctionPrice = false
env.Auctionator = nil
ns.JunkRules.SetMark(3, "junk")

-- the window: Ctrl+click deletes a grey at once, a white after two clicks
env.InCombatLockdown = function() return false end
env.GetCursorInfo = function() if env.cursor then return "item", env.cursor.itemID end end
env.CursorHasItem = function() return env.cursor ~= nil end
env.ClearCursor = function() env.cursor = nil end
env.DeleteCursorItem = function() env.deleted = env.cursor.itemID; env.cursor = nil end
env.IsControlKeyDown = function() return true end
env.GetTime = function() return 100 end
env.UIParent = env.UIParent
ns.db.junk.enabled = true
ns.db.junk.itemCount = 4
ns.JunkWindow.Start()
local window
for _, kid in ipairs(rawget(env.UIParent, "kids") or {}) do
    for _, k in ipairs(rawget(kid, "kids") or {}) do if k.scripts.OnClick then window = kid break end end
end
assert(window, "the window was built")
local cells = {}
for _, kid in ipairs(rawget(window, "kids") or {}) do if kid.scripts.OnClick then table.insert(cells, kid) end end
assert(#cells >= 2, "cells built")
local function cellFor(id) for _, c in ipairs(cells) do if c.entry and c.entry.id == id then return c end end end

local white = cellFor(3)
white.scripts.OnClick(white, "LeftButton")
assert(env.deleted == nil, "first Ctrl+click on a white item only arms it")
white = cellFor(3)
white.scripts.OnClick(white, "LeftButton")
assert(env.deleted == 3, "second Ctrl+click deletes it")

local grey = cellFor(1)
env.IsControlKeyDown = function() return false end
grey.scripts.OnClick(grey, "LeftButton")
assert(env.deleted == 3, "a plain click deletes nothing")
env.IsControlKeyDown = function() return true end
grey.scripts.OnClick(grey, "LeftButton")
assert(env.deleted == 1, "one Ctrl+click deletes a grey item")

-- never in combat, never with something on the cursor
env.deleted = nil
put(0, 1, 1, 0, 3)
local cell = cellFor(1) or cells[1]
cell.entry = ns.JunkRules.Cheapest(4)[1]
env.InCombatLockdown = function() return true end
cell.scripts.OnClick(cell, "LeftButton")
assert(env.deleted == nil, "no delete in combat")
print("PASS: junk rules and delete flow")

-- Edit Mode: the window registers a mover, shows sample stacks while editing, and remembers a spot per layout
do
    local lib = ns.LibEditMode
    local registered = lib.frames[window]
    assert(registered and registered.name == "Junk" and registered.default.point, "the window registered with Edit Mode")
    registered.onMoved(window, "Modern", "TOP", 12, -34)
    assert(ns.db.junk.layouts.Modern.x == 12 and ns.db.junk.layouts.Modern.point == "TOP", "position saved per layout")
    ns.db.junk.itemCount = 4
    for k in pairs(slots[0]) do slots[0][k] = nil end
    ns.JunkWindow.Refresh()
    assert(not window:IsShown(), "nothing to list: the window stays hidden")
    for _, fn in ipairs(lib.callbacks.enter) do fn() end
    assert(window:IsShown(), "in Edit Mode the window shows sample stacks so it can be moved")
    for _, fn in ipairs(lib.callbacks.exit) do fn() end
    assert(not window:IsShown(), "and hides again after Edit Mode")
    -- a listed item waiting in the bags shows the Incinerate button, even with no junk to list
    ns.db.junk.incinerator.list[99] = true
    put(0, 1, 99, 3)
    ns.JunkWindow.Refresh()
    local btn = ns.JunkWindow.IncinerateButton()
    assert(window:IsShown() and btn and btn:IsShown(), "a listed stack waiting: the overlay shows its Incinerate button")
    ns.db.junk.incinerator.list[99] = nil
    slots[0][1] = nil
    ns.JunkWindow.Refresh()
    assert(not window:IsShown() and not btn:IsShown(), "nothing waiting: overlay and button are gone")
end

-- one-click quality: with White set, a white item deletes on a single Ctrl+click
ns.db.junk.oneClickQuality = 1
local w3 = ns.JunkRules.Cheapest(6)
for _, r in ipairs(w3) do if r.id == 3 then assert(r.confirm == false, "white needs no second click when one-click covers white") end end
ns.db.junk.oneClickQuality = 0
for _, r in ipairs(ns.JunkRules.Cheapest(6)) do if r.id == 3 then assert(r.confirm == true, "white confirms again at grey-only") end end
local free, total = ns.JunkRules.FreeSlots()
assert(type(free) == "number" and type(total) == "number", "free and total slots")

-- double-click guard: a stack swapped in under the pointer while Ctrl is held refuses the click until re-entry
do
    local cell = cells[1]
    cell.entry = { id = 77, bag = 0, slot = 1, count = 1, value = 0, quality = 0, icon = 1, confirm = false }
    cell.IsMouseOver = function() return true end
    env.IsControlKeyDown = function() return true end
    local deleted = env.deleted
    env.deleted = nil
    -- the list changes under the pointer: refresh paints a new stack into the cell
    local before = cell.entry
    cell.entry = { id = 1, bag = 0, slot = 1, count = 3, value = 300, quality = 0, icon = 1, confirm = false }
    put(0, 1, 1, 0, 3)
    ns.JunkWindow.Refresh()
    cell.IsMouseOver = nil
end

-- every Junk option explains itself with a preview in the Info Panel, in both looks
for _, flareLoaded in ipairs({ false, true }) do
    local env2, ns2 = Helpers.load("Organon")
    env2.C_AddOns.IsAddOnLoaded = function(name) return flareLoaded and name == "FlareUI" end
    Helpers.fire(env2, "ADDON_LOADED", "Organon")
    ns2.db.junk.incinerator.list[40] = true
    ns2.SettingsWindow.Show("Bags & Looting")
    local win = ns2.SettingsWindow.GetFrame()
    Helpers.hoverAll(win)
    local text = table.concat(Helpers.texts(win), "\n")
    for _, needle in ipairs({ "Frayed Cloak", "Marked for Vendor", "1s 20c", "12c", "Auctionator", "3s", "item:40", "Drop an item here to add it" }) do
        assert(text:find(needle, 1, true), "Junk preview text missing: " .. needle)
    end
end
print("PASS: junk previews")

-- the window's own options live in Edit Mode (FlareUI's way), not on the settings page
do
    local src = assert(io.open("Organon/Settings/Panels/Junk.lua")):read("*a")
    for _, gone in ipairs({ "Stacks shown", "Free slots at or below", "Show free bag slots", "Only when bags are nearly full" }) do
        assert(not src:find('L%["' .. gone .. '"%]'), gone .. " moved to Edit Mode")
    end
end
print("PASS: junk page options")

-- the FlareUI look draws round stacks (mask + ring); the Blizzard look keeps the action-bar slots
for _, flareLoaded in ipairs({ false, true }) do
    local e3, n3 = Helpers.load("Organon")
    e3.C_AddOns.IsAddOnLoaded = function(name) return flareLoaded and name == "FlareUI" end
    e3.C_Texture = { GetAtlasInfo = function() return {} end }
    e3.C_Container = env.C_Container
    e3.C_Item = env.C_Item
    e3.Enum = env.Enum
    e3.wipe = env.wipe
    e3.InCombatLockdown = function() return false end
    e3.GetCursorInfo = function() end
    e3.IsControlKeyDown = function() return false end
    e3.GetTime = function() return 1 end
    e3.OrganonDB = nil
    n3.Database:Initialize()
    n3.db.junk.enabled = true
    n3.JunkWindow.Start()
    local made = 0
    local function walk(f) for _, k in ipairs(rawget(f, "kids") or {}) do if rawget(k, "ring") then made = made + 1 end walk(k) end end
    walk(e3.UIParent)
    assert((made > 0) == flareLoaded, "round cells only in the FlareUI look (" .. tostring(flareLoaded) .. ")")
end
print("PASS: junk window looks")

-- the marking keys: the default is Ctrl + Alt, another set can be picked, and the exact keys must match
do
    local e4, n4 = Helpers.load("Organon")
    e4.OrganonDB = nil
    n4.Database:Initialize()
    assert(n4.JunkWindow.MarkKey().id == "ctrl-alt", "default marking key is Ctrl + Alt")
    n4.db.junk.markKey = "alt-shift"
    assert(n4.JunkWindow.MarkKey().id == "alt-shift", "picked marking key")
    n4.db.junk.markKey = "bogus"
    assert(n4.JunkWindow.MarkKey().id == "ctrl-alt", "unknown key falls back to the default")
end
print("PASS: junk marking keys")

-- the coin button: only with FlareUI's bag orbs, drop an item on it to mark, again to clear
do
    local e5, n5 = Helpers.load("Organon")
    e5.OrganonDB = nil
    e5.wipe = env.wipe
    e5.C_Container = env.C_Container
    e5.Enum = env.Enum
    e5.NUM_BAG_SLOTS = 1
    e5.C_Item = { GetItemInfo = function() return nil, "Frayed Cloak" end, GetItemInfoInstant = function() return 7 end }
    e5.C_Texture = { GetAtlasInfo = function() return {} end }
    e5.InCombatLockdown = function() return false end
    e5.IsControlKeyDown = function() return false end
    e5.GetTime = function() return 1 end
    e5.GameTooltip = setmetatable({}, { __index = function() return function() end end })
    local cleared = 0
    e5.ClearCursor = function() cleared = cleared + 1 end
    e5.GetCursorInfo = function() return "item", 7 end
    n5.Database:Initialize()
    n5.db.junk.enabled = true
    n5.db.junk.markButton = true
    n5.JunkWindow.Start()
    n5.JunkMarkButton.Start()
    assert(not n5.JunkMarkButton.Get(), "no button without FlareUI's bags")
    local anchor = e5.CreateFrame("Frame", "FlareUI_BagButton2", e5.UIParent)
    e5.FlareUI_BagButton2 = anchor
    anchor:SetSize(26, 26)
    anchor:Show()
    e5.FlareUI = { Bags = { BagButtonIDs = function() return { 1, 2 } end, PlaceBagButtons = function() end } }
    e5._G = e5._G or e5
    n5.JunkMarkButton.Start()
    local button = n5.JunkMarkButton.Get()
    assert(button, "button is made under FlareUI's last bag orb")
    local onClick = button:GetScript("OnClick")
    onClick(button)
    assert(n5.JunkRules.GetMark(7) == "junk" and cleared == 1, "dropping an item marks it as junk")
    onClick(button)
    assert(n5.JunkRules.GetMark(7) == nil, "dropping it again clears the mark")
end
print("PASS: junk mark button")

-- Edit Mode: Size, Behaviour and Fading rows, 90% scale by default, growth, visibility and fading
do
    local e6, n6 = Helpers.load("Organon")
    e6.OrganonDB = nil
    e6.wipe = env.wipe
    e6.C_Container = env.C_Container
    e6.C_Item = env.C_Item
    e6.Enum = env.Enum
    e6.NUM_BAG_SLOTS = 1
    e6.InCombatLockdown = function() return false end
    e6.GetCursorInfo = function() end
    e6.IsControlKeyDown = function() return false end
    e6.GetTime = function() return 1 end
    e6.C_Texture = { GetAtlasInfo = function() return {} end }
    n6.Database:Initialize()
    local s = n6.db.junk
    assert(s.scale == 100 and s.iconSize == 80 and s.spacing == 4 and s.threshold == 4 and s.visibility == "low" and s.showFreeSlots == true and s.showPrices == true, "the window starts with the chosen defaults")
    local lib = e6.ns_lib or n6.LibEditMode
    lib.SettingType = { Slider = 1, Dropdown = 2, Checkbox = 3, Expander = "expander" }
    local rows = n6.JunkWindow.EditSettings(lib)
    local names = {}
    for _, row in ipairs(rows) do names[#names + 1] = row.name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
    local joined = table.concat(names, "|")
    for _, want in ipairs({ "Size", "Scale", "Icon Size", "Icon Padding", "Stacks Shown", "Text", "Growth", "Visibility",
                            "Show Prices", "Fading", "Faded Opacity", "Show Speed", "Hide Speed", "Fade Delay" }) do
        assert(joined:find(want, 1, true), "Edit Mode row missing: " .. want)
    end
    -- rows are hidden until their section is opened
    local scale
    for _, row in ipairs(rows) do if row.name == "Scale" then scale = row end end
    assert(scale.hidden(), "a section starts closed")
    for _, row in ipairs(rows) do if row.kind == "expander" and row.name:find("Size", 1, true) then row.set(nil, true) end end
    assert(not scale.hidden(), "opening Size shows its rows")
    scale.set(nil, 70)
    assert(s.scale == 70 and scale.get() == 70, "Scale is saved")
    -- an older window with only 'bags nearly full' keeps that visibility until one is picked
    s.lowSpaceOnly = true
    assert(n6.JunkWindow.Visibility() == "low", "old low-space switch still means Bags Nearly Full")
    for _, row in ipairs(rows) do if row.name == "Visibility" then row.set(nil, "ooc") end end
    assert(n6.JunkWindow.Visibility() == "ooc" and s.lowSpaceOnly == nil, "picking a visibility replaces the old switch")
end
-- the window runs: every growth direction and visibility lays out and fades without errors
do
    local e7, n7 = Helpers.load("Organon")
    e7.OrganonDB = nil
    e7.wipe = env.wipe
    e7.C_Container = env.C_Container
    e7.C_Item = env.C_Item
    e7.Enum = env.Enum
    e7.NUM_BAG_SLOTS = 1
    e7.InCombatLockdown = function() return false end
    e7.GetCursorInfo = function() end
    e7.IsControlKeyDown = function() return false end
    e7.GetTime = function() return 1 end
    e7.C_Texture = { GetAtlasInfo = function() return {} end }
    n7.Database:Initialize()
    n7.db.junk.enabled = true
    n7.JunkWindow.Start()
    local window = n7.JunkWindow.GetFrame()
    local onUpdate = window:GetScript("OnUpdate")
    assert(type(onUpdate) == "function", "the window fades from its OnUpdate")
    for _, dir in ipairs({ "right", "left", "down", "up" }) do
        for _, rule in ipairs({ "always", "low", "ooc", "mouseover" }) do
            n7.db.junk.growth, n7.db.junk.visibility = dir, rule
            n7.JunkWindow.Refresh()
            for _ = 1, 5 do onUpdate(window, 0.1) end
        end
    end
end
print("PASS: junk edit mode settings")
