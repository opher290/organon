-- The gear menu feature: off by default and then it touches nothing of Blizzard's; on, it extends the menu
-- through Menu.ModifyMenu (never by replacing Blizzard's functions, which would taint the Group Browser).
local Helpers = dofile("tools/tests/helpers.lua")

local function newRoot()
    local log = {}
    local function node(path)
        local self = {}
        function self:CreateDivider() table.insert(log, path .. "|divider") end
        function self:CreateButton(text) table.insert(log, path .. "|button:" .. text); return node(path .. "/" .. text) end
        function self:CreateRadio(text) table.insert(log, path .. "|radio:" .. text); return self end
        function self:CreateCheckbox(text) table.insert(log, path .. "|check:" .. text); return self end
        return self
    end
    return node(""), log
end

local env, ns = Helpers.load("Organon")
local modifiers, hooks = {}, 0
env.Menu = { ModifyMenu = function(tag, cb) modifiers[tag] = cb end }
env.hooksecurefunc = function(obj, name, fn)
    if type(obj) == "string" then name, fn, obj = obj, name, env end
    local original = obj[name]
    obj[name] = function(...) original(...); fn(...) end
    hooks = hooks + 1
end
local original = function() end
env.LFGBrowseUtil_SortSearchResults = function() end
env.C_LFGList = { GetSearchResultInfo = function(id) return { generalPlaystyle = id % 2 == 0 and 2 or 3 } end }
local stockFunctions = {}
local button = { tag = "MENU_TEST_TAG", OpenMenu = original }
function button.GetMenuDescription(self) return { tag = self.tag } end
env.LFGBrowseFrameOptionsButton = button
Helpers.fire(env, "ADDON_LOADED", "Organon")
assert(ns.db.lfg.gearMenu == false, "off by default")

-- off: nothing of Blizzard's is touched
ns.LFGGearMenu.Start()
assert(hooks == 0 and button.OpenMenu == original and button.organonGearMenu == nil, "off: the button is left alone")

-- on: a secure hook learns the tag when the menu opens, then registers with Menu.ModifyMenu
ns.db.lfg.gearMenu = true
ns.LFGGearMenu.Start()
assert(hooks == 2, "hooked with hooksecurefunc (menu and result sort)")
assert(next(modifiers) == nil, "the tag is not known before the menu opens")
button:OpenMenu()
assert(modifiers.MENU_TEST_TAG, "tag learned and registered")
assert(ns.db.lfg.menuTag == "MENU_TEST_TAG", "tag is remembered")

local root, log = newRoot()
modifiers.MENU_TEST_TAG(nil, root)
local text = table.concat(log, "\n")
assert(text:find("button:Playstyle", 1, true) and text:find("button:Reset filters", 1, true) and not text:find("Languages", 1, true), "our entries")

ns.db.lfg.gearMenu = false
root, log = newRoot()
modifiers.MENU_TEST_TAG(nil, root)
assert(#log == 0, "switched off: adds nothing")
ns.db.lfg.gearMenu = true

-- a remembered tag registers at once next session
local env2, ns2 = Helpers.load("Organon")
local seen = {}
env2.Menu = { ModifyMenu = function(tag) seen[tag] = true end }
env2.hooksecurefunc = function() end
env2.LFGBrowseFrameOptionsButton = { OpenMenu = function() end }
Helpers.fire(env2, "ADDON_LOADED", "Organon")
ns2.db.lfg.gearMenu, ns2.db.lfg.menuTag = true, "SAVED"
ns2.LFGGearMenu.Start()
assert(seen.SAVED, "saved tag registers on start")

-- playstyle: only matching groups stay in the list Blizzard builds its rows from
ns.LFGFilters.SetPlaystyle(2)
local results = { 1, 2, 3, 4, 5, 6 }
env.LFGBrowseUtil_SortSearchResults(results)
assert(#results == 3 and results[1] == 2 and results[3] == 6, "kept the Relaxed groups")
ns.LFGFilters.SetPlaystyle(nil)
results = { 1, 2, 3 }
env.LFGBrowseUtil_SortSearchResults(results)
assert(#results == 3, "All keeps everything")
env.C_LFGList = nil

-- group filters: roles still open, who is in the group, no bosses defeated
env.C_LFGList = {
    GetSearchResultInfo = function() return { generalPlaystyle = 2 } end,
    GetSearchResultMemberCounts = function(id)
        if id == 1 then return { TANK = 1, HEALER = 1, DAMAGER = 2 } end    -- one damage slot open
        if id == 2 then return { TANK = 0, HEALER = 1, DAMAGER = 3 } end    -- a tank is open
        return { TANK = 1, HEALER = 0, DAMAGER = 1, HEALER_REMAINING = 1, TANK_REMAINING = 0, DAMAGER_REMAINING = 0 }
    end,
    GetSearchResultEncounterInfo = function(id) if id == 3 then return { "Boss" } end end,
}
ns.LFGFilters.Reset()
for id = 1, 3 do ns.LFGGearMenu.categoryOf[id] = 2 end   -- the rows are Groups
local function run(...) local list = { ... }; env.LFGBrowseUtil_SortSearchResults(list); return table.concat(list, ",") end
ns.LFGFilters.SetGroup("tankAvailable", true)
 assert(run(1, 2, 3) == "2", "tank available keeps only the group with a free tank slot")
ns.LFGFilters.Reset()
ns.LFGFilters.SetGroup("healerAvailable", true)
assert(run(1, 2, 3) == "3", "the game's own remaining counts win")
ns.LFGFilters.Reset()
ns.LFGFilters.SetGroup("damageAvailable", true)
assert(run(1, 2, 3) == "1", "damage available")
ns.LFGFilters.Reset()
ns.LFGFilters.SetGroup("hasTank", true); ns.LFGFilters.SetGroup("noBosses", true)
assert(run(1, 2, 3) == "1", "two filters narrow further")
assert(ns.LFGFilters.GroupCount() == 2 and ns.LFGFilters.Count() == 2)
ns.LFGFilters.Reset()
assert(run(1, 2, 3) == "1,2,3" and ns.LFGFilters.GroupCount() == 0, "reset clears them")
-- Player Filters: roles offered and classes, applied to Players rows only
env.C_LFGList.GetSearchResultLeaderInfo = function(id)
    if id == 11 then return { classFilename = "MAGE", assignedRole = "DAMAGER", lfgRoles = { damage = true } } end
    if id == 12 then return { classFilename = "PRIEST", assignedRole = "HEALER", lfgRoles = { healer = true, damage = true } } end
    return { classFilename = "WARRIOR", assignedRole = "TANK", lfgRoles = { tank = true } }
end
for id = 11, 13 do ns.LFGGearMenu.categoryOf[id] = 1 end
ns.LFGFilters.Reset()
ns.LFGFilters.SetPlayerRole("healer", true)
assert(run(11, 12, 13) == "12", "healer filter keeps players offering healer")
ns.LFGFilters.Reset()
ns.LFGFilters.SetClass("MAGE", false)
assert(run(11, 12, 13) == "12,13" and ns.LFGFilters.PlayerCount() == 1, "an unticked class drops its players")
ns.LFGFilters.SetAllClasses(false)
assert(run(11, 12, 13) == "" and ns.LFGFilters.PlayerCount() == 1, "unselect all hides every player")
ns.LFGFilters.SetAllClasses(true)
assert(run(11, 12, 13) == "11,12,13" and ns.LFGFilters.PlayerCount() == 0, "select all restores")
ns.LFGFilters.SetGroup("hasTank", true)
ns.LFGFilters.Reset()

env.C_LFGList = nil

-- the Inline Filter button: built only when wanted, placed in the band, counts the active filters
local scrollBox = { ForEachFrame = function() end, GetNumPoints = function() return 0 end }
env.LFGBrowseFrame = { ScrollBox = scrollBox, GetFrameLevel = function() return 1 end, IsShown = function() return false end,
    HookScript = function() end, GetTop = function() return 500 end, GetRight = function() return 900 end,
    BarTop = { GetBottom = function() return 440 end, GetRight = function() return 900 end, GetTop = function() return 470 end } }
env.LFGBrowseFrame.ScrollBox.GetTop = function() return 400 end
assert(not ns.LFGInlineFilter.IsOn(), "off by default")
ns.db.lfg.inlineFilter = true
ns.LFGInlineFilter.Start()
ns.LFGFilters.SetGroup("hasTank", true)
assert(ns.LFGInlineFilter.Label() == "Filter" and not ns.LFGInlineFilter.IsDefault(), "the button stays Filter and shows its X when a filter is on")
ns.LFGFilters.Reset()
assert(ns.LFGInlineFilter.IsDefault(), "and is at its default with none")
ns.LFGFilters.SetGroup("hasTank", true)
ns.LFGFilters.Reset()
assert(ns.LFGGearMenu.FilterEnabled(), "the filtering runs for the Inline Filter alone")

-- filters
ns.LFGFilters.SetPlaystyle(2)
assert(ns.LFGFilters.Count() == 1)
local heard = 0
ns.LFGFilters.OnChanged(function() heard = heard + 1 end)
ns.LFGFilters.Reset()
assert(ns.LFGFilters.Count() == 0 and heard == 1)

-- the settings page offers the switch
Helpers.fire(env, "PLAYER_LOGIN")
ns.SettingsWindow.Show("Looking for Group")
assert(table.concat(Helpers.texts(ns.SettingsWindow.GetFrame()), "\n"):find("Gear menu filters", 1, true))
assert(#env.sent == 0, "no addon messages")
print("PASS: LFG gear menu")
