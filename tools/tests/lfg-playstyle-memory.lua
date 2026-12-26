-- Playstyle memory: off by default; on, it adds one checkbox to Blizzard's Playstyle menu and saves/re-picks the choice.
local Helpers = dofile("tools/tests/helpers.lua")
local env, ns = Helpers.load("Organon")
local modifiers = {}
env.Menu = { ModifyMenu = function(tag, cb) modifiers[tag] = cb end }
env.MenuResponse = { Refresh = "refresh" }
env.MenuInputContext = { None = 0 }
env.MenuInputButtonName = { Left = "LeftButton" }

local picked
local function element(value)
    local e = { data = value }
    e.IsSelected = function() return picked == value end
    e.Pick = function() picked = value end
    return e
end
local items = { element(1), element(2), element(3), element(4) }
local desc = { EnumerateElementDescriptions = function() local i = 0; return function() i = i + 1; if items[i] then return i, items[i] end end end }
local dropdown = { GetMenuDescription = function() return desc end, RegisterCallback = function() end }
local shown
env.LFGListingFrame = { ActivityView = { PlayStyleDropdown = dropdown, HookScript = function(_, ev, fn) shown = fn end } }
env.DropdownButtonMixin = { Event = { OnMenuClose = "OnMenuClose" } }
Helpers.fire(env, "ADDON_LOADED", "Organon")

local M = ns.LFGPlaystyleMemory
assert(ns.db.lfg.playstyleMemory == false and not M.IsOn(), "off by default")
M.Start()
assert(next(modifiers) == nil and shown == nil, "off: Blizzard's menu and frame are left alone")

ns.db.lfg.playstyleMemory = true
M.Start()
local extend = modifiers["MENU_LFG_FRAME_GROUP_PLAYSTYLE"]
assert(extend and shown, "on: the menu is extended and the listing view hooked")

local log = {}
local root
root = { EnumerateElementDescriptions = desc.EnumerateElementDescriptions,
    CreateDivider = function() log[#log + 1] = "divider" end,
    CreateCheckbox = function(_, text, isOn, toggle) log[#log + 1] = text; root.isOn, root.toggle = isOn, toggle end }
extend(nil, root)
assert(log[1] == "divider" and log[2] == "Remember my choice", "one checkbox under a divider")
assert(root.isOn() == false)
picked = 3
assert(root.toggle() == "refresh" and root.isOn() == true, "ticking remembers and keeps the menu open")
assert(ns.db.lfg.savedPlaystyle == 3, "the current pick is saved when ticked")

picked = 2
M.Save(root)
assert(ns.db.lfg.savedPlaystyle == 2, "a new pick is saved while remembering")

picked = nil
M.Apply()
assert(picked == 2, "nothing picked: the saved playstyle is picked again")
picked = 4
M.Apply()
assert(picked == 4, "an existing pick is never overridden")

root.toggle()
assert(not M.Remembering(), "unticked stops remembering")
picked = nil
M.Apply()
assert(picked == nil, "and nothing is picked for you")
print("PASS: playstyle memory")
