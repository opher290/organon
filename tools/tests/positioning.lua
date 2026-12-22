-- Positioning controls: always on; Junk's Edit Mode gets a Positioning section, and so does every Blizzard system.
local Helpers = dofile("tools/tests/helpers.lua")
local env, ns = Helpers.load("Organon")
Helpers.fire(env, "ADDON_LOADED", "Organon")

local lib = ns.LibEditMode
lib.SettingType = { Slider = 1, Dropdown = 2, Checkbox = 3, Expander = "expander" }
local rows = ns.JunkWindow.EditSettings(lib)
local n = #rows
assert(rows[n - 1].name:find("Position", 1, true), "Position section comes last")
assert(rows[n - 1].hidden == nil, "section is always shown")
assert(rows[n].kind == "organonNudge" and rows[n].hidden() == true, "nudge row follows the expander")
rows[n - 1].set(nil, true)
assert(rows[n].hidden() == false, "nudge row opens with the section")

local added = {}
lib.AddSystemSettings = function(_, id, list) added[id] = list end
local saved = _G.Enum
env.Enum = { EditModeSystem = { ActionBar = 0, CastBar = 1, Minimap = 2 } }
_G.Enum = env.Enum
local ok, err = pcall(ns.Positioning.RegisterBlizzard, lib)
_G.Enum = saved
assert(ok, tostring(err))
for id = 0, 2 do
    assert(added[id] and #added[id] == 2 and added[id][2].backend == "system", "system " .. id .. " has the Positioning rows")
end
assert(ns.Positioning.OthersEnabled() == true, "Edit Mode Nudge is on by default")
assert(added[0][1].hidden() == false, "Blizzard rows shown while on")
ns.db.convenience.editModeNudge = false
assert(added[0][1].hidden() == true, "Blizzard rows hidden when off")
assert(rows[#rows - 1].hidden == nil, "Organon's own section ignores the switch")
ns.SettingsWindow.Show("Quality of Life")
local text = table.concat(Helpers.texts(ns.SettingsWindow.GetFrame()), "\n")
assert(text:find("Edit Mode Nudge", 1, true), "option listed")

-- FlareUI's frames: every registered frame gets the section last, now or later, once
local flare = { SettingType = { Expander = "expander" }, frameSelections = {}, frameSettings = {}, internal = {} }
local pools = {}
function flare.internal:CreatePool(kind, create) pools[kind] = create end
function flare.internal:GetPool(kind) return pools[kind] end
function flare:AddFrame(frame) self.frameSelections[frame] = { parent = frame } end
function flare:AddFrameSettings(frame, settings) self.frameSettings[frame] = settings end
function flare:ExtendFrameSettings(frame, extra)
    local list = self.frameSettings[frame]
    if list == nil then return false end
    for _, row in ipairs(extra(frame)) do list[#list + 1] = row end
    return true
end
local old = {}
flare:AddFrame(old)
flare:AddFrameSettings(old, { { name = "Size" } })
env.hooksecurefunc = env.hooksecurefunc or function(object, name, hook)
    local original = object[name]
    object[name] = function(...) local r = original(...) hook(...) return r end
end
_G.hooksecurefunc = env.hooksecurefunc
env.CreateFrame = env.CreateFrame
assert(ns.Positioning.RegisterFlareUI(flare), "FlareUI registration")
local function check(frame, what, count)
    local list = flare.frameSettings[frame]
    assert(#list == count, what .. ": " .. #list .. " rows")
    assert(list[#list].kind == "organonNudge" and list[#list].backend == "flare", what .. ": Position last")
end
check(old, "frame registered before", 3)
local new, bare = {}, {}
flare:AddFrame(new)
flare:AddFrameSettings(new, { { name = "Scale" }, { name = "Size" } })
check(new, "frame registered after", 4)
flare:AddFrame(bare)
check(bare, "frame without settings", 2)
-- the widget builds, reads a frame's place and centres it sideways (Blizzard-frame backend, with doubles)
env.Mixin = env.Mixin or function(target, ...) for _, m in ipairs({ ... }) do for k, v in pairs(m) do target[k] = v end end return target end
local widget = pools["organonNudge"]()
local moved
local fake = {}
function fake:GetPoint() return "CENTER", nil, "CENTER", -419, 56 end
function fake:GetCenter() return 400 end
function fake:GetEffectiveScale() return 1 end
function fake:ClearAllPoints() end
function fake:SetPoint(...) moved = { ... } end
env.UIParent.GetWidth = function() return 1000 end
env.UIParent.GetEffectiveScale = function() return 1 end
env.InCombatLockdown = function() return false end
widget.setting = { backend = "system", name = "Position" }
env.EditModeSystemSettingsDialog = { attachedToSystem = fake }
_G.EditModeSystemSettingsDialog = env.EditModeSystemSettingsDialog
assert(widget:CenterOffset() == 100, "offset to the middle of the screen")
widget:CenterHorizontally()
assert(moved and moved[4] == -319 and moved[5] == 56, "centred sideways, y untouched")
print("PASS: positioning controls")
