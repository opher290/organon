-- Changing an option that needs a reload does not error, and the reload bar (with its note) is part of the window.
local Helpers = dofile("tools/tests/helpers.lua")
local env, ns = Helpers.load("Organon")
env.C_AddOns.IsAddOnLoaded = function(name) return name == "FlareUI" end
Helpers.fire(env, "ADDON_LOADED", "Organon")
ns.SettingsWindow.Show("Appearance")
local frame = ns.SettingsWindow.GetFrame()
local function checkboxes(root, found)
    for _, kid in ipairs(rawget(root, "kids") or {}) do
        local scripts = rawget(kid, "scripts")
        if scripts and scripts.OnClick and kid.SetChecked then found[#found + 1] = kid end
        checkboxes(kid, found)
    end
    return found
end
local boxes = checkboxes(frame, {})
assert(#boxes >= 1, "the Appearance page has a checkbox")
boxes[1].scripts.OnClick(boxes[1])
local text = table.concat(Helpers.texts(frame), "\n")
assert(text:find("Some changes need a reload to take effect.", 1, true), "the reload note is on the window")
print("PASS: reload bar")
