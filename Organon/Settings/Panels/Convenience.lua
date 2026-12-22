-- Organon: the Quality of Life page, laid out like FlareUI's (Settings/Pages/QualityOfLife.lua): one page named
-- Quality of Life, a "Convenience" section on it, Title Case option names. Each option has a live preview.
local _, ns = ...
local L = ns.L
local P = ns.Preview

local GOLD = { 1, 0.82, 0 }
local WHITE = { 1, 1, 1 }
local EDGE = { 0.32, 0.30, 0.27 }

-- the Position section: gold title, X and Y boxes with a red + and - on each side
local nudgePreview = P.New(function(canvas)
    local w = math.min(250, canvas.width)
    local x = math.floor((canvas.width - w) / 2)
    canvas:Fill("bg", x, 0, w, 140, 0.03, 0.03, 0.03, 0.95)
    canvas:Outline("edge", x, 0, w, 140, EDGE[1], EDGE[2], EDGE[3], 1)
    canvas:Text("title", L["Position"], x + w / 2, 8, "heading", GOLD, "CENTER")
    local cx = x + w / 2
    for i, row in ipairs({ { "X:", "-419", 46 }, { "Y:", "56", 70 } }) do
        canvas:Text("label" .. i, row[1], cx - 80, row[3] + 4, "small", WHITE)
        canvas:Fill("box" .. i, cx - 62, row[3], 124, 20, 0.08, 0.08, 0.08, 1)
        canvas:Outline("boxline" .. i, cx - 62, row[3], 124, 20, EDGE[1], EDGE[2], EDGE[3], 1)
        canvas:Text("value" .. i, row[2], cx - 56, row[3] + 4, "small", WHITE)
    end
    local buttons = { { "minus", cx - 100, 54 }, { "plus", cx + 76, 54 }, { "plus", cx - 12, 26 }, { "minus", cx - 12, 88 } }
    for i, b in ipairs(buttons) do
        if not canvas:Atlas("button" .. i, "128-redbutton-" .. b[1], b[2], b[3], 24, 24, "OVERLAY") then
            canvas:Fill("buttonfill" .. i, b[2], b[3], 24, 24, 0.6, 0.1, 0.1, 1, "OVERLAY")
        end
    end
    canvas:Fill("center", cx - 80, 114, 160, 20, 0.45, 0.06, 0.06, 1, "OVERLAY")
    canvas:Outline("centerline", cx - 80, 114, 160, 20, 0.8, 0.6, 0.2, 1)
    canvas:Text("centertext", L["Center Horizontally"], cx, 118, "small", GOLD, "CENTER")
    return 140
end)

ns.SettingsUI.AddPage(L["Quality of Life"], function(content)
    local stack = ns.Widgets.Stack(content, { x = 8, y = -8 })
    stack:Section(L["Convenience"])
    stack:Checkbox(L["Edit Mode Nudge"],
        function() return ns.Positioning.OthersEnabled() end,
        function(value) ns.db.convenience.editModeNudge = value end, true, {
            desc = L["Adds a `Position` section to the Edit Mode settings of Blizzard's and FlareUI's frames: X and Y boxes with a + and - button on each side to nudge the frame, and a button to centre it sideways:\n* Click: 1 pixel\n* Shift + click: 10 pixels\n* Alt + click: 0.1 pixel\nOrganon's own frames always have it."],
            tip = L["Open Edit Mode and select a frame to find it, last in its list."],
            default = L["On"], preview = nudgePreview, previewHeight = 140,
        })
end, L["Interface"], "Interface\\Icons\\INV_Misc_Gear_01", L["Small helpers for everyday use."])
