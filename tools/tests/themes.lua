-- The window looks like Blizzard's Settings, or like FlareUI's /fui when FlareUI is loaded.
local Helpers = dofile("tools/tests/helpers.lua")

local function open(flareLoaded, breakBackdrop)
    local env, ns = Helpers.load("Organon")
    env.C_AddOns.IsAddOnLoaded = function(name) return flareLoaded and name == "FlareUI" end
    if breakBackdrop then
        local make = env.CreateFrame
        env.CreateFrame = function(kind, name, parent, template)
            local frame = make(kind, name, parent, template)
            if template == "BackdropTemplate" then rawset(frame, "SetBackdrop", false) end
            return frame
        end
    end
    Helpers.fire(env, "ADDON_LOADED", "Organon")
    ns.SettingsWindow.Show()
    return ns, env
end

local ns = open(false)
assert(ns.SettingsWindow.GetTheme().name == "vanilla", "FlareUI absent: the vanilla look")

ns = open(true)
assert(ns.SettingsWindow.GetTheme().name == "flareui", "FlareUI loaded: the FlareUI look")
assert(ns.SettingsWindow.IsShown(), "the window opens in the FlareUI look")
ns.About.Show()
local texts = table.concat(Helpers.texts(ns.SettingsWindow.GetFrame()), "\n")
assert(texts:find("About", 1, true) and texts:find("GNU General Public License", 1, true),
    "the FlareUI look shows the same pages")

ns = open(true, true)
assert(ns.SettingsWindow.GetTheme().name == "vanilla", "FlareUI look not drawable: the vanilla look")
assert(ns.SettingsWindow.IsShown(), "still opens")
print("PASS: themes")
