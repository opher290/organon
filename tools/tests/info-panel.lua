-- The Info Panel explains the option under the pointer, and every page builds in both looks.
local Helpers = dofile("tools/tests/helpers.lua")

for _, flareLoaded in ipairs({ false, true }) do
    local env, ns = Helpers.load("Organon")
    env.C_AddOns.IsAddOnLoaded = function(name) return flareLoaded and name == "FlareUI" end
    Helpers.fire(env, "ADDON_LOADED", "Organon")
    local look = flareLoaded and "flareui" or "vanilla"

    ns.SettingsWindow.Show("Appearance")
    ns.About.Show()
    assert(ns.SettingsWindow.GetTheme().name == look, look .. " look in use")
    local frame = ns.SettingsWindow.GetFrame()
    local text = table.concat(Helpers.texts(frame), "\n")
    assert(text:find("Point at any option to see what it does.", 1, true), look .. ": resting text")
    assert(text:find("How Organon's own windows look.", 1, true), look .. ": the page's description")

    Helpers.hoverAll(ns.About.GetFrame())
    text = table.concat(Helpers.texts(frame), "\n")
    assert(text:find("The version of Organon you are running.", 1, true), look .. ": the option's text shows on hover")

    Helpers.leaveAll(ns.About.GetFrame())
    text = table.concat(Helpers.texts(frame), "\n")
    assert(text:find("Point at any option to see what it does.", 1, true), look .. ": resting text is back")
    assert(not text:find("The version of Organon you are running.", 1, true), look .. ": the option's text is gone")

    -- every page builds without an error
    for _, page in ipairs(ns.SettingsUI.GetPages()) do
        ns.SettingsWindow.Show(page.name)
    end

end
print("PASS: info panel")
