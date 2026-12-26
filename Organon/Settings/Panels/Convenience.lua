-- Organon: the Quality of Life page, laid out like FlareUI's (Settings/Pages/QualityOfLife.lua): one page named
-- Quality of Life, a "Convenience" section on it, Title Case option names. Each option has a live preview.
local _, ns = ...
local L = ns.L
local P = ns.Preview

local GOLD = { 1, 0.82, 0 }
local WHITE = { 1, 1, 1 }
local GREY = { 0.55, 0.55, 0.55 }
local EDGE = { 0.32, 0.30, 0.27 }

-- the positioning bar: X and Y pixel boxes, three red buttons and the arrow key hint
local nudgePreview = P.New(function(canvas)
    local w = math.min(250, canvas.width)
    local x = math.floor((canvas.width - w) / 2)
    local H = 74
    canvas:Fill("bg", x, 0, w, H, 0.03, 0.03, 0.03, 0.95)
    canvas:Outline("edge", x, 0, w, H, EDGE[1], EDGE[2], EDGE[3], 1)
    local half = w / 2
    for i, row in ipairs({ { L["X"], "-320" }, { L["Y"], "-180" } }) do
        local bx = x + 10 + (i - 1) * (half - 5)
        canvas:Text("label" .. i, row[1], bx, 14, "small", GOLD)
        canvas:Outline("boxline" .. i, bx + 14, 9, 60, 20, 0.54, 0.43, 0.23, 1)
        canvas:Text("value" .. i, row[2], bx + 44, 14, "small", WHITE, "CENTER")
    end
    local bw = half - 15
    canvas:Fill("btnu", x + 10, 42, bw, 22, 0.45, 0.06, 0.06, 1, "OVERLAY")
    canvas:Outline("btnuline", x + 10, 42, bw, 22, 0.8, 0.6, 0.2, 1)
    canvas:Text("btnutext", L["Undo"], x + 10 + bw / 2, 47, "small", GOLD, "CENTER")
    return H
end)

-- small previews for the three extras
local function badge(canvas, key, text, cx, cy)
    canvas:Fill("badge" .. key, cx - 14, cy - 9, 28, 18, 0.03, 0.03, 0.03, 0.95, "OVERLAY")
    canvas:Outline("badgeline" .. key, cx - 14, cy - 9, 28, 18, 0.54, 0.43, 0.23, 1)
    canvas:Text("badgetext" .. key, text, cx, cy - 5, "small", WHITE, "CENTER")
end
local distancePreview = P.New(function(canvas)
    local w, h = math.min(200, canvas.width - 20), 74
    local x = math.floor((canvas.width - w) / 2)
    canvas:Fill("frame", x, 8, w, h, 0.18, 0.32, 0.38, 0.9)
    canvas:Outline("frameline", x, 8, w, h, 0.35, 0.72, 1, 1)
    badge(canvas, "n", "24", x + w / 2, 22)
    badge(canvas, "e", "310", x + w - 26, 45)
    badge(canvas, "s", "0", x + w / 2, 68)
    badge(canvas, "w", "120", x + 26, 45)
    return 90
end)
local function redButtons(canvas, labels, y)
    local w = math.min(250, canvas.width)
    local x = math.floor((canvas.width - w) / 2)
    for i, text in ipairs(labels) do
        local bw = (w - 10) / #labels - 6
        local bx = x + 5 + (i - 1) * (bw + 6)
        canvas:Fill("btn" .. i, bx, y, bw, 22, 0.45, 0.06, 0.06, 1, "OVERLAY")
        canvas:Outline("btnline" .. i, bx, y, bw, 22, 0.8, 0.6, 0.2, 1)
        canvas:Text("btntext" .. i, text, bx + bw / 2, y + 5, "small", GOLD, "CENTER")
    end
end
local centerPreview = P.New(function(canvas)
    redButtons(canvas, { L["Center H"], L["Center V"] }, 12)
    return 46
end)
local mirrorPreview = P.New(function(canvas)
    redButtons(canvas, { L["Mirror"] }, 12)
    return 46
end)

ns.SettingsUI.AddPage(L["Quality of Life"], function(content)
    local stack = ns.Widgets.Stack(content, { x = 8, y = -8 })
    stack:Section(L["Convenience"])
    local function nudgeOn() return ns.Positioning.OthersEnabled() end
    stack:Checkbox(L["Edit Mode Nudge"], nudgeOn,
        function(value) ns.db.convenience.editModeNudge = value end, true, {
            desc = L["Adds positioning controls to the frame you select in Edit Mode, on Blizzard's and FlareUI's frames:\n* X and Y in pixels from the middle of the screen: 0, 0 is the exact centre\n* Arrow keys move the frame 1 pixel, Shift 10\n* Undo, once the frame has moved\nThe options below add gap numbers, centering buttons and a Mirror button. Organon's own frames always have the controls."],
            tip = L["Open Edit Mode and select a frame: the bar appears under it."],
            default = L["Off"], preview = nudgePreview, previewHeight = 74,
        })
    -- the extras belong to Edit Mode Nudge: set in under it, and greyed while it is off
    local function option(key, name, desc, preview, height)
        stack:Checkbox(name, function() return ns.Positioning.Option(key) end,
            function(value) ns.db.convenience[key] = value end, nudgeOn, {
                desc = desc, default = L["Off"], preview = preview, previewHeight = height,
                child = true, needs = L["Edit Mode Nudge"], isDisabled = function() return not nudgeOn() end,
            })
    end
    option("nudgeDistance", L["Show gaps between frames"],
        L["Shows a small number just inside each edge of the selected frame: the free space in pixels to the next frame or the edge of the screen. Hover a number to see which frame it is measured to."],
        distancePreview, 90)
    option("nudgeCenter", L["Centering buttons"],
        L["Adds Center H and Center V buttons to the bar. Each puts the frame on the middle of the screen along that axis."],
        centerPreview, 46)
    option("nudgeMirror", L["Mirror button"],
        L["Adds a Mirror button. Press it, then click another frame: the selected frame moves to the mirror image of that one, on the other side of the centre line of the screen."],
        mirrorPreview, 46)
end, L["Interface"], "Interface\\Icons\\INV_Misc_Gear_01", L["Small helpers for everyday use."])
