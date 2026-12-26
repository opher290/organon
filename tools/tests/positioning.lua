-- Positioning bar: pixel maths, Mirror, and the key frame; the toggle defaults to off.
local Helpers = dofile("tools/tests/helpers.lua")
local env, ns = Helpers.load("Organon")
Helpers.fire(env, "ADDON_LOADED", "Organon")

local lib = ns.LibEditMode
lib.SettingType = { Slider = 1, Dropdown = 2, Checkbox = 3, Expander = "expander" }
local rows = ns.JunkWindow.EditSettings(lib)
for _, row in ipairs(rows) do assert(not (row.name or ""):find("Position", 1, true), "no Position section any more") end
assert(#ns.Positioning.Rows(lib, {}) == 0, "Rows is empty")
assert(ns.Positioning.OthersEnabled() == false, "Edit Mode Nudge is off by default")
env.hooksecurefunc = env.hooksecurefunc or function(object, name, hook)
    local original = object[name]
    object[name] = function(...) local r = original(...) hook(...) return r end
end
_G.hooksecurefunc = env.hooksecurefunc
env.InCombatLockdown = function() return false end
env.GetCurrentKeyBoardFocus = function() return nil end
env.Mixin = env.Mixin or function(target, ...) for _, m in ipairs({ ... }) do for k, v in pairs(m) do target[k] = v end end return target end
assert(pcall(ns.Positioning.Start), "Start builds the key frame")
ns.SettingsWindow.Show("Quality of Life")
local text = table.concat(Helpers.texts(ns.SettingsWindow.GetFrame()), "\n")
assert(text:find("Edit Mode Nudge", 1, true), "option listed")

-- the screen maths puts frames where the numbers say (a 1000 x 600 screen)
env.UIParent.GetWidth = function() return 1000 end
env.UIParent.GetHeight = function() return 600 end
env.UIParent.GetEffectiveScale = function() return 1 end
local function frameAt(cx, cy)
    local f = { cx = cx, cy = cy, x = 0, y = 0 }
    function f:GetPoint() return "CENTER", nil, "CENTER", self.x, self.y end
    function f:GetCenter() return self.cx, self.cy end
    function f:GetEffectiveScale() return 1 end
    function f:GetLeft() return self.cx - 100 end
    function f:GetRight() return self.cx + 100 end
    function f:GetBottom() return self.cy - 30 end
    function f:GetTop() return self.cy + 30 end
    function f:ClearAllPoints() end
    function f:SetPoint(_, _, _, x, y) self.cx = self.cx + (x - self.x) self.cy = self.cy + (y - self.y) self.x, self.y = x, y end
    return f
end
local f = frameAt(400, 300)
local left, right, bottom, top = ns.Positioning.ExtentOf(f)
assert(left == -40 and right == 0 and bottom == -10 and top == 10, "the frame covers -40 to 0 across, -10 to 10 up")
local px, py = ns.Positioning.PercentOf(f)
assert(px == -20 and py == 0, "400, 300 is -20%, 0%")
ns.Positioning.PlaceAt(f, 0, nil)
assert(f.cx == 500 and f.cy == 300, "0, 0 is the exact middle")
ns.Positioning.PlaceAt(f, -50, -50)
assert(f.cx == 250 and f.cy == 150, "-50, -50 is the middle of the bottom left quarter")
ns.Positioning.PlaceAt(f, 100, 100)
assert(f.cx == 1000 and f.cy == 600, "100, 100 is the top right corner")
local reference, other = frameAt(200, 450), frameAt(700, 100)
ns.Positioning.Mirror(other, reference)
assert(other.cx == 800 and other.cy == 450, "mirrored across the centre line, same height")
assert(reference.cx == 200 and reference.cy == 450, "the reference stays put")
local g = frameAt(400, 300)
local ax, ay = ns.Positioning.PixelOf(g)
assert(ax == -100 and ay == 0, "400, 300 is -100, 0 pixels from the middle")
ns.Positioning.PlaceAtPixel(g, 0, nil)
assert(g.cx == 500 and g.cy == 300, "0 px is the exact middle")
ns.Positioning.PlaceAtPixel(g, -250, -150)
assert(g.cx == 250 and g.cy == 150, "-250, -150 px is the middle of the bottom left quarter")
ns.Positioning.PlaceAtPixel(g, 501, nil)
assert(g.cx == 1001, "a pixel past the edge is allowed to be typed")
env.UIParent.SetAllPoints = env.UIParent.SetAllPoints or function() end
ns.LibEditMode.isEditing = true
ns.db.convenience.nudgeDistance = true
local okDraw, errDraw = pcall(ns.Positioning.DrawZones, frameAt(500, 300))
ns.db.convenience.nudgeDistance = false
assert(okDraw, "badges draw: " .. tostring(errDraw))
for _, key in ipairs({ "nudgeDistance", "nudgeCenter", "nudgeMirror" }) do
    assert(ns.Positioning.Option(key) == false, key .. " is off by default")
    ns.db.convenience[key] = true
    assert(ns.Positioning.Option(key) == true, key .. " turns on")
    ns.db.convenience[key] = false
end
print("PASS: positioning controls")
