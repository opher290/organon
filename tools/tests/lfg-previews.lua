-- The Looking for Group options each show a preview in the Info Panel, built without error in both looks.
local Helpers = dofile("tools/tests/helpers.lua")
for _, flareLoaded in ipairs({ false, true }) do
    local env, ns = Helpers.load("Organon")
    env.C_AddOns.IsAddOnLoaded = function(name) return flareLoaded and name == "FlareUI" end
    Helpers.fire(env, "ADDON_LOADED", "Organon")
    ns.SettingsWindow.Show("Looking for Group")
    local frame = ns.SettingsWindow.GetFrame()
    Helpers.hoverAll(frame)
    local text = table.concat(Helpers.texts(frame), "\n")
    for _, expected in ipairs({ "Group Filters", "Player Filters", "Playstyle" }) do
        assert(text:find(expected, 1, true), "preview text: " .. expected)
    end
end
print("PASS: LFG previews")
