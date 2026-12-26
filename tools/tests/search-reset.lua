-- Settings search finds options on every page, a section's Reset puts back the defaults it can name, and folding works.
local Helpers = dofile("tools/tests/helpers.lua")
local env, ns = Helpers.load("Organon")
Helpers.fire(env, "ADDON_LOADED", "Organon")
ns.SettingsWindow.Show("Quality of Life")
ns.SettingsWindow.BuildAll()
local function has(title)
    for _, entry in ipairs(ns.Widgets.index) do if entry.title == title then return entry end end
end
assert(has("Edit Mode Nudge"), "search knows Edit Mode Nudge")
assert(has("Inline Filter"), "search knows options on pages that were never opened")
ns.SettingsWindow.Search("nudge")
ns.SettingsWindow.Search("")
-- Reset: a checkbox that says its default is Off goes back to Off
ns.db.convenience.editModeNudge = true
ns.Widgets.ResetRows({ {
    get = function() return ns.db.convenience.editModeNudge == true end,
    set = function(v) ns.db.convenience.editModeNudge = v end, default = false } })
assert(ns.db.convenience.editModeNudge == false, "Reset puts an On/Off option back to Off")
-- fold: the choice is stored and the page builds again
ns.db.collapsed["Quality of Life/Convenience"] = true
ns.SettingsWindow.Rebuild("Quality of Life")
ns.db.collapsed["Quality of Life/Convenience"] = nil
ns.SettingsWindow.Rebuild("Quality of Life")
print("PASS: search, reset and fold")
