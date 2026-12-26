-- The settings list: pages with no section sit under the "Organon" brown header; a page that names a
-- section gets a brown header of its own; sections keep the order their first page registered.
local Helpers = dofile("tools/tests/helpers.lua")

local env, ns = Helpers.load("Organon", { stopAfter = "Settings/Panels/Appearance.lua" })
local built = {}
ns.SettingsUI.AddPage("Zeta", function() built.zeta = true end, "Extensions")
ns.SettingsUI.AddPage("Alpha", function() built.alpha = true end)
ns.SettingsUI.AddPage("Beta", function() built.beta = true end, "Extensions")
ns.Database:Initialize()

ns.SettingsWindow.Show()
local pages = ns.SettingsUI.GetPages()
assert(#pages == 4, "Appearance plus three pages registered")
assert(pages[1].name == "Appearance" and pages[1].section == nil, "Appearance sits under the default header")

local texts = Helpers.texts(ns.SettingsWindow.GetFrame())
local function indexOf(value)
    local found
    for i, text in ipairs(texts) do if text == value then found = found or i end end
    return found
end
assert(indexOf("Organon") and indexOf("Extensions"), "both brown headers are drawn")
assert(indexOf("Organon") < indexOf("Extensions"), "the default header comes first")
assert(indexOf("Appearance") < indexOf("Extensions") and indexOf("Alpha") < indexOf("Extensions"),
    "default pages sit under their header, before the Extensions header")
assert(indexOf("Zeta") < indexOf("Beta"), "pages keep their registration order")

assert(not built.zeta and not built.alpha, "pages build only when opened")
ns.SettingsWindow.Select("Zeta")
assert(built.zeta and not built.beta, "opening a page builds that page only")
ns.SettingsWindow.Select("Zeta")
ns.SettingsWindow.Select("Alpha")
assert(built.alpha, "another page builds on first open")

-- an unknown page name does nothing
ns.SettingsWindow.Select("Nope")
print("PASS: settings sections")
