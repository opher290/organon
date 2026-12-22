-- The Appearance option: the FlareUI look needs FlareUI loaded and the option on (on by default).
local Helpers = dofile("tools/tests/helpers.lua")

local function start(flareLoaded, saved)
    local env, ns = Helpers.load("Organon")
    env.C_AddOns.IsAddOnLoaded = function(name) return flareLoaded and name == "FlareUI" end
    env.OrganonDB = saved
    Helpers.fire(env, "ADDON_LOADED", "Organon")
    return env, ns
end

local _, ns = start(true)
assert(ns.Appearance.GetFlareUILook() == true, "on by default")
assert(ns.Themes.Pick().name == "flareui", "FlareUI loaded and the option on: FlareUI look")

ns.Appearance.SetFlareUILook(false)
assert(ns.db.appearance.flareUILook == false, "the choice is saved")
assert(ns.Themes.Pick().name == "vanilla", "option off: vanilla look even with FlareUI loaded")
ns.Appearance.SetFlareUILook(true)
assert(ns.Themes.Pick().name == "flareui", "option back on")

_, ns = start(false)
assert(ns.Appearance.FlareUIAvailable() == false, "FlareUI not loaded")
assert(ns.Themes.Pick().name == "vanilla", "no FlareUI: vanilla look whatever the option says")

-- a saved "off" survives a restart, and an old database without the key gets the default
_, ns = start(true, { appearance = { flareUILook = false } })
assert(ns.Appearance.GetFlareUILook() == false, "saved off is kept")
_, ns = start(true, { dbVersion = 1 })
assert(ns.Appearance.GetFlareUILook() == true, "missing key: default on")

-- the page builds, greyed with an explanation when FlareUI is missing
local env
env, ns = start(false)
ns.SettingsWindow.Show("Appearance")
local text = table.concat(Helpers.texts(ns.SettingsWindow.GetFrame()), "\n")
assert(text:find("FlareUI Look", 1, true), "the option is listed")
Helpers.hoverAll(ns.SettingsWindow.GetFrame())
text = table.concat(Helpers.texts(ns.SettingsWindow.GetFrame()), "\n")
assert(text:find("FlareUI is not loaded", 1, true), "the Info Panel says why it does nothing")

env, ns = start(true)
ns.SettingsWindow.Show("Appearance")
Helpers.hoverAll(ns.SettingsWindow.GetFrame())
text = table.concat(Helpers.texts(ns.SettingsWindow.GetFrame()), "\n")
assert(not text:find("FlareUI is not loaded", 1, true), "no warning when FlareUI is loaded")
assert(text:find("/reload", 1, true), "says a reload is needed")
print("PASS: appearance option")
