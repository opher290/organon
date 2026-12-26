-- Organon: Edit Mode positioning bar. While a frame is selected in Edit Mode, a small bar sits under it:
-- X and Y boxes in pixels from the middle of the screen (0, 0 is the exact centre; right and up are positive),
-- and three red buttons: Center H, Center V and Mirror (the next frame you click moves to the mirror image of
-- this one across the centre line of the screen). The arrow keys move the frame 1 px, Shift 10 px.
-- It works on frames from three places:
--   own     a frame registered with Organon's LibEditMode: always has the bar
--   flare   a frame registered with FlareUI's FlareEditMode
--   other   one of Blizzard's own Edit Mode frames: its anchor offset is shifted, then Edit Mode is told
-- For the last two it is Quality of Life > Convenience > Edit Mode Nudge (off until turned on).
local _, ns = ...
local L = ns.L

local Positioning = {}
ns.Positioning = Positioning


-- Quality of Life > Convenience > Edit Mode Nudge: Blizzard's frames and FlareUI's (off until turned on)
function Positioning.OthersEnabled()
    local c = ns.db and ns.db.convenience
    return c ~= nil and c.editModeNudge == true
end

-- the extras, each its own switch under Quality of Life > Convenience (true only if exactly true)
function Positioning.Option(name)
    local c = ns.db and ns.db.convenience
    return c ~= nil and c[name] == true
end

local lib = ns.LibEditMode
local function flareLib() return LibStub and LibStub("FlareEditMode", true) end

local function round(value, places)
    local m = 10 ^ places
    return math.floor(value * m + 0.5) / m
end

local function atlasOk(name)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name)
end

-- Screen maths --------------------------------------------------------------------------------
local function screenSize()
    local scale = UIParent:GetEffectiveScale()
    return UIParent:GetWidth() * scale, UIParent:GetHeight() * scale
end

-- the centre of a frame in screen pixels
local function centreOf(frame)
    local cx, cy = frame:GetCenter()
    if not cx then return end
    local scale = frame:GetEffectiveScale()
    return cx * scale, cy * scale
end

-- where a frame's centre is, as -100..100 from the middle of the screen (Y up)
function Positioning.PercentOf(frame)
    local cx, cy = centreOf(frame)
    if not cx then return end
    local w, h = screenSize()
    return (cx - w / 2) / (w / 2) * 100, (cy - h / 2) / (h / 2) * 100
end

-- the stretch of the screen a frame covers, as -100..100 on each axis: left, right, bottom, top
function Positioning.ExtentOf(frame)
    local left, right, bottom, top = frame:GetLeft(), frame:GetRight(), frame:GetBottom(), frame:GetTop()
    if not (left and right and bottom and top) then return end
    local scale = frame:GetEffectiveScale()
    local w, h = screenSize()
    local function pct(value, size) return (value * scale - size / 2) / (size / 2) * 100 end
    return pct(left, w), pct(right, w), pct(bottom, h), pct(top, h)
end

-- move a frame by dx, dy in its own scale's units, the way its Edit Mode library does, so it is saved
function Positioning.MoveBy(frame, dx, dy)
    if InCombatLockdown() or (dx == 0 and dy == 0) then return end
    local own = lib and lib.frameSelections and lib.frameSelections[frame]
    if own then lib.internal:MoveParent(own, dx, dy) return end
    local flare = flareLib()
    local theirs = flare and flare.frameSelections and flare.frameSelections[frame]
    if theirs then flare.internal:MoveParent(theirs, dx, dy) return end
    local point, relTo, relPoint, x, y = frame:GetPoint(1)
    if not point then return end
    frame:ClearAllPoints()
    frame:SetPoint(point, relTo, relPoint, (x or 0) + dx, (y or 0) + dy)
    if EditModeManagerFrame and EditModeManagerFrame.OnSystemPositionChange then
        EditModeManagerFrame:OnSystemPositionChange(frame)
    end
end

-- put a frame's centre at a screen position (pixels)
local function moveCentreTo(frame, sx, sy)
    local cx, cy = centreOf(frame)
    if not cx then return end
    local scale = frame:GetEffectiveScale()
    Positioning.MoveBy(frame, round((sx - cx) / scale, 1), round((sy - cy) / scale, 1))
end

-- put a frame at px, py percent (nil keeps that axis)
function Positioning.PlaceAt(frame, px, py)
    local cx, cy = centreOf(frame)
    if not cx then return end
    local w, h = screenSize()
    moveCentreTo(frame, px and (w / 2 + px / 100 * w / 2) or cx, py and (h / 2 + py / 100 * h / 2) or cy)
end

-- the stretch of the screen a frame covers, in pixels from the middle: left, right, bottom, top
function Positioning.SpanOf(frame)
    local left, right, bottom, top = frame:GetLeft(), frame:GetRight(), frame:GetBottom(), frame:GetTop()
    if not (left and right and bottom and top) then return end
    local scale = frame:GetEffectiveScale()
    local w, h = screenSize()
    return round(left * scale - w / 2, 0), round(right * scale - w / 2, 0),
           round(bottom * scale - h / 2, 0), round(top * scale - h / 2, 0)
end

-- a frame's centre in screen pixels from the middle of the screen (right and up are positive)
function Positioning.PixelOf(frame)
    local cx, cy = centreOf(frame)
    if not cx then return end
    local w, h = screenSize()
    return round(cx - w / 2, 0), round(cy - h / 2, 0)
end

-- put a frame's centre at x, y pixels from the middle of the screen (nil keeps that axis)
function Positioning.PlaceAtPixel(frame, x, y)
    local cx, cy = centreOf(frame)
    if not cx then return end
    local w, h = screenSize()
    moveCentreTo(frame, x and (w / 2 + x) or cx, y and (h / 2 + y) or cy)
end

-- put `frame` where `reference` would be seen in a mirror standing on the centre line of the screen
function Positioning.Mirror(frame, reference)
    local rx, ry = centreOf(reference)
    if not rx then return end
    local w = screenSize()
    moveCentreTo(frame, w - rx, ry)
end

-- Select Frame ------------------------------------------------------------------------------------
-- Pressing Mirror remembers the frame being edited; the next different frame picked in Edit Mode is mirrored onto it.
local picking     -- the reference frame while waiting for a click
local bar         -- the bar, once built
local current, currentDialog   -- the frame being edited and the dialog that showed it
local start   -- where the frame stood when it was selected, for Undo

local function refreshPick()
    if bar then bar.PickButton:SetText(picking and L["Click a Frame..."] or L["Mirror"]) end
end

local function picked(frame)
    if not picking or not frame or frame == picking then return end
    local mover = picking   -- the frame that was being edited moves to mirror the one just clicked
    picking = nil
    Positioning.Mirror(mover, frame)
    refreshPick()
    ns:Print(L["Frame mirrored across the screen centre."])
end

-- may the bar show for this frame?
local function allowed(frame)
    if lib and lib.frameSelections and lib.frameSelections[frame] then return true end
    return Positioning.OthersEnabled()
end

-- is Edit Mode open? (Blizzard's manager, or Organon's / FlareUI's library when it is the one editing)
local function editing()
    local manager = _G.EditModeManagerFrame
    if manager and manager.IsShown and manager:IsShown() then return true end
    if lib and lib.isEditing then return true end
    local flare = flareLib()
    return flare and flare.isEditing or false
end

-- Distance badges: one small number just inside each edge of the selected frame, the free space in pixels to the next
-- frame (or the screen edge) on that side, with a tooltip naming both. Measured between the frames themselves, not
-- between the boxes Edit Mode draws around them.
local zones   -- the badge layer, built on first use

-- left, right, bottom, top of a frame, in UIParent units
local function boundsOf(frame)
    local l, r, b, t = frame:GetLeft(), frame:GetRight(), frame:GetBottom(), frame:GetTop()
    if not (l and r and b and t) then return end
    local k = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return l * k, r * k, b * k, t * k
end

local function otherFrames(except)
    local seen, list = {}, {}
    local function add(frame)
        if type(frame) ~= "table" or frame == except or seen[frame] or not frame.GetLeft then return end
        seen[frame] = true
        if frame.IsShown and not frame:IsShown() then return end
        if boundsOf(frame) then list[#list + 1] = frame end
    end
    local manager = _G.EditModeManagerFrame
    if manager and type(manager.registeredSystemFrames) == "table" then
        for _, system in pairs(manager.registeredSystemFrames) do add(system) end
    end
    if lib and lib.frameSelections then for frame in pairs(lib.frameSelections) do add(frame) end end
    local flare = flareLib()
    if flare and flare.frameSelections then for frame in pairs(flare.frameSelections) do add(frame) end end
    return list
end

-- what to call a frame in a tooltip
local function nameOf(frame)
    if type(frame) ~= "table" then return L["another frame"] end
    local name = frame.editModeName
    if not name and frame.GetSystemName then
        local ok, value = pcall(frame.GetSystemName, frame)
        if ok then name = value end
    end
    name = name or frame.systemNameString
    if not name and lib and lib.frameSelections and lib.frameSelections[frame] then name = lib.frameSelections[frame].system end
    if not name then
        local flare = flareLib()
        local selection = flare and flare.frameSelections and flare.frameSelections[frame]
        name = selection and (selection.system or selection.name)
    end
    if type(name) ~= "string" or name == "" then name = frame.GetName and frame:GetName() end
    if type(name) ~= "string" or name == "" then name = L["another frame"] end
    return name
end

-- a frame made from one of Blizzard's own templates; a plain frame if the client does not have it
local function blizzardFrame(parent, template)
    local ok, frame = pcall(CreateFrame, "Frame", nil, parent, template)
    if ok and frame then return frame, true end
    return CreateFrame("Frame", nil, parent), false
end

local function buildZones()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetAllPoints(UIParent)
    frame:SetFrameStrata("FULLSCREEN")
    frame:EnableMouse(false)
    frame.pool, frame.used = {}, 0
    function frame:Reset()
        for _, entry in ipairs(self.pool) do entry.tag:Hide() end
        self.used = 0
    end
    function frame:Label(text, x, y, tip)
        self.used = self.used + 1
        local entry = self.pool[self.used]
        if not entry then
            local tag, native = blizzardFrame(self, "TooltipBackdropTemplate")
            tag:SetFrameLevel(self:GetFrameLevel() + 2)
            if not native then
                local back = tag:CreateTexture(nil, "BACKGROUND")
                back:SetAllPoints()
                back:SetColorTexture(0.05, 0.04, 0.03, 0.9)
            end
            entry = { tag = tag, text = tag:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall") }
            entry.text:SetPoint("CENTER")
            tag:EnableMouse(true)
            tag:SetScript("OnEnter", function(self)
                if not self.tip then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(self.tip, 1, 1, 1, 1, true)
                GameTooltip:Show()
            end)
            tag:SetScript("OnLeave", function() GameTooltip:Hide() end)
            self.pool[self.used] = entry
        end
        entry.tag.tip = tip
        entry.text:SetText(text)
        entry.tag:ClearAllPoints()
        entry.tag:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
        local width = entry.text:GetStringWidth()
        entry.tag:SetSize((tonumber(width) or 24) + 16, 20)
        entry.tag:Show()
    end
    return frame
end

local function drawZones(selected)
    zones = zones or buildZones()
    zones:Reset()
    if not selected or not editing() or not Positioning.Option("nudgeDistance") then return end
    local l, r, b, t = boundsOf(selected)
    if not l then return end
    local u = UIParent:GetEffectiveScale()
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    local cx, cy = (l + r) / 2, (b + t) / 2
    local left, right, down, up = 0, sw, 0, sh    -- nearest limits, starting at the screen edges
    local leftOf, rightOf, downOf, upOf          -- the frames they belong to (nil: the screen edge)
    for _, frame in ipairs(otherFrames(selected)) do
        local ol, orr, ob, ot = boundsOf(frame)
        if ob < t and ot > b then
            if orr <= l and orr > left then left, leftOf = orr, frame end
            if ol >= r and ol < right then right, rightOf = ol, frame end
        end
        if ol < r and orr > l then
            if ot <= b and ot > down then down, downOf = ot, frame end
            if ob >= t and ob < up then up, upOf = ob, frame end
        end
    end
    local me = nameOf(selected)
    local function badge(size, x, y, other, edge)
        local pixels = math.max(round(size * u, 0), 0)
        local to = other and nameOf(other) or edge
        zones:Label(tostring(pixels), x, y, string.format(L["%d pixels between %s and %s."], pixels, me, to))
    end
    local inX = math.min(24, (r - l) / 2)
    local inY = math.min(14, (t - b) / 2)
    badge(l - left, l + inX, cy, leftOf, L["the left edge of the screen"])
    badge(right - r, r - inX, cy, rightOf, L["the right edge of the screen"])
    badge(up - t, cx, t - inY, upOf, L["the top edge of the screen"])
    badge(b - down, cx, b + inY, downOf, L["the bottom edge of the screen"])
end
Positioning.DrawZones = drawZones   -- exposed for the tests
local function hideZones() if zones then zones:Reset() end end

-- The key frame only listens while the controls are showing, so ordinary play (and combat) never touches it.
local keysFrame
local function listen(on)
    if keysFrame then keysFrame:EnableKeyboard(on and true or false) end
end

-- the bar: two pixel boxes, three red buttons and a hint, anchored under the selected frame
local function build()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetSize(298, 80)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(false)   -- only the boxes and buttons take the mouse, so the overlay still drags
    frame:Hide()
    frame:SetScript("OnShow", function() listen(true) end)
    frame:SetScript("OnHide", function() hideZones() listen(false) end)
    local function axis(label, x, vertical)
        local text = frame:CreateFontString(nil, nil, "GameFontNormal")
        text:SetText(label)
        text:SetShadowOffset(1, -1)
        local box = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
        box:SetSize(86, 20)
        box.label = text
        box:SetAutoFocus(false)
        box:SetJustifyH("CENTER")
        box:SetMaxLetters(6)
        local function apply()
            local value = tonumber(box:GetText())
            if value and current then
                Positioning.PlaceAtPixel(current, not vertical and value or nil, vertical and value or nil)
            end
        end
        box:SetScript("OnEnterPressed", function(self) apply() self:ClearFocus() end)
        box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        box:SetScript("OnEditFocusLost", function() apply() end)
        -- the details live in a tooltip so the bar stays small
        box:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(L["Pixels from the centre of the screen"], 1, 1, 1)
            GameTooltip:AddLine(L["Arrow keys move the frame 1 px, Shift 10 px. Hold to keep moving."], nil, nil, nil, true)
            GameTooltip:Show()
        end)
        box:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return box
    end
    frame.XBox = axis(L["X"], 16, false)
    frame.YBox = axis(L["Y"], 164, true)
    frame.buttons = {}
    local function red(label, index, onClick)
        local button = CreateFrame("Button", nil, frame, "EditModeSystemSettingsDialogExtraButtonTemplate")
        button:SetText(label)
        frame.buttons[index] = button
        if button.SetOnClickHandler then button:SetOnClickHandler(onClick) else button:SetScript("OnClick", onClick) end
        return button
    end
    red(L["Center H"], 1, function() if current then Positioning.PlaceAt(current, 0, nil) end end)
    red(L["Center V"], 2, function() if current then Positioning.PlaceAt(current, nil, 0) end end)
    frame.PickButton = red(L["Mirror"], 3, function()
        if picking then picking = nil refreshPick() return end
        if current then picking = current refreshPick() end
    end)
    red(L["Undo"], 4, function()
        if current and start and start.frame == current then Positioning.PlaceAtPixel(current, start.x, start.y) end
    end)
    -- one layout everywhere: X and Y on the first row, the four buttons on the second; nothing behind them
    -- X and Y always; Center H over X and Center V over Y, and Mirror, only when their option is on; Undo when moved
    function frame:Layout()
        local center, mirror = Positioning.Option("nudgeCenter"), Positioning.Option("nudgeMirror")
        local key = (center and "c" or "-") .. (mirror and "m" or "-")
        if self.laidOut == key then return end
        self.laidOut = key
        local top = center and 28 or 0
        local height = top + 36 + 26
        self:SetSize(240, height)
        local function place(box, x)
            box.label:ClearAllPoints()
            box.label:SetPoint("TOPLEFT", self, "TOPLEFT", x, -(top + 8))
            box:SetWidth(70)
            box:ClearAllPoints()
            box:SetPoint("LEFT", box.label, "RIGHT", 8, 0)
        end
        place(self.XBox, 14)
        place(self.YBox, 130)
        local spots = { { 4, -4 }, { 120, -4 }, { 4, -(top + 34) }, { mirror and 120 or 4, -(top + 34) } }
        for index, button in ipairs(self.buttons) do
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", self, "TOPLEFT", spots[index][1], spots[index][2])
            button:SetSize(112, 22)
            if index == 1 or index == 2 then button:SetShown(center) end
            if index == 3 then button:SetShown(mirror) end
        end
        self.buttons[4]:SetShown(false)
        self.barHeight = height
    end
    frame:SetScript("OnUpdate", function(self, elapsed)
        self.elapsed = (self.elapsed or 0) + elapsed
        if self.elapsed < 0.1 then return end
        self.elapsed = 0
        if not current or not editing() or not current:GetCenter() or (currentDialog and not currentDialog:IsShown())
            or current.isSelected == false then self:Hide() return end
        drawZones(current)
        local x, y = Positioning.PixelOf(current)
        local changed = x and y and start and start.frame == current and (math.abs(start.x - x) >= 1 or math.abs(start.y - y) >= 1)
        self.buttons[4]:SetShown(changed and true or false)
        if x then
            if not self.XBox:HasFocus() then self.XBox:SetText(tostring(x)) end
            if not self.YBox:HasFocus() then self.YBox:SetText(tostring(y)) end
        end
    end)
    return frame
end

local function show(frame, dialog)
    if frame ~= current then
        local x, y
        if frame then x, y = Positioning.PixelOf(frame) end
        start = (x and y) and { frame = frame, x = x, y = y } or nil
    end
    current, currentDialog = frame, dialog
    if not frame or not allowed(frame) then if bar then bar:Hide() end return end
    bar = bar or build()
    bar:ClearAllPoints()
    bar:Layout()
    local k = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local roomy = (frame:GetWidth() or 0) * k >= 260 and (frame:GetHeight() or 0) * k >= (bar.barHeight or 90) + (Positioning.Option("nudgeDistance") and 48 or 24)
    local gap = 4
    if roomy then
        bar:SetPoint("BOTTOM", frame, "BOTTOM", 0, Positioning.Option("nudgeDistance") and 34 or 10)   -- above the bottom badge
    else
        local bottom = frame:GetBottom()
        if bottom and bottom * frame:GetEffectiveScale() < 90 then
            bar:SetPoint("BOTTOM", frame, "TOP", 0, gap)
        else
            bar:SetPoint("TOP", frame, "BOTTOM", 0, -gap)
        end
    end
    refreshPick()
    bar:Show()
end

-- every way Edit Mode can show a frame's dialog tells us which frame was clicked
local hooked = setmetatable({}, { __mode = "k" })
local function hookDialog(dialog)
    if type(dialog) ~= "table" or hooked[dialog] or not dialog.Update then return end
    hooked[dialog] = true
    hooksecurefunc(dialog, "Update", function(self, selection)
        local frame = type(selection) == "table" and selection.parent
        if frame then picked(frame) show(frame, self) end
    end)
end

function Positioning.HookDialogs()
    if lib and lib.internal then hookDialog(lib.internal.dialog) end
    local flare = flareLib()
    if flare and flare.internal then hookDialog(flare.internal.dialog) end
    local blizzard = _G.EditModeSystemSettingsDialog
    if blizzard and not hooked[blizzard] and blizzard.AttachToSystem then
        hooked[blizzard] = true
        hooksecurefunc(blizzard, "AttachToSystem", function(self, system)
            if system then picked(system) show(system, self) end
        end)
    end
end

-- arrow keys move the frame being edited while the bar is showing and no box has the keyboard
local ARROWS = { UP = { 0, 1 }, DOWN = { 0, -1 }, LEFT = { -1, 0 }, RIGHT = { 1, 0 } }
local function arrowKeys()
    local keys = CreateFrame("Frame", nil, UIParent)
    keysFrame = keys
    keys:EnableKeyboard(false)
    local propagating = true   -- SetPropagateKeyboardInput is blocked in combat, so it is only called when it must change
    if keys.SetPropagateKeyboardInput then keys:SetPropagateKeyboardInput(true) end
    local function propagate(value)
        if value == propagating or InCombatLockdown() or not keys.SetPropagateKeyboardInput then return end
        propagating = value
        keys:SetPropagateKeyboardInput(value)
    end
    local held, heldFor
    local function step(key)
        local dir = ARROWS[key]
        if not (dir and bar and bar:IsShown() and current and editing()) or InCombatLockdown() or GetCurrentKeyBoardFocus() then return false end
        local x, y = Positioning.PixelOf(current)
        if not x then return false end
        local size = IsShiftKeyDown() and 10 or 1
        Positioning.PlaceAtPixel(current, x + dir[1] * size, y + dir[2] * size)
        drawZones(current)
        return true
    end
    keys:SetScript("OnKeyDown", function(_, key)
        local handled = step(key)
        held, heldFor = handled and key or nil, 0
        propagate(not handled)
    end)
    keys:SetScript("OnKeyUp", function() held = nil propagate(true) end)
    -- hold an arrow: after a short wait the frame keeps moving
    keys:SetScript("OnUpdate", function(_, elapsed)
        if not held then return end
        if IsKeyDown and not IsKeyDown(held) then held = nil propagate(true) return end
        heldFor = heldFor + elapsed
        if heldFor > 0.4 then
            heldFor = 0.4 - 0.04
            if not step(held) then held = nil propagate(true) end
        end
    end)
end

-- every Blizzard frame Edit Mode can select, with or without a settings dialog
local systemHooked = setmetatable({}, { __mode = "k" })
local function hookSystems()
    local manager = _G.EditModeManagerFrame
    local list = manager and manager.registeredSystemFrames
    if type(list) ~= "table" then return end
    for _, system in pairs(list) do
        if type(system) == "table" and not systemHooked[system] and system.SelectSystem then
            systemHooked[system] = true
            hooksecurefunc(system, "SelectSystem", function(self)
                picked(self)
                show(self, _G.EditModeSystemSettingsDialog and _G.EditModeSystemSettingsDialog.attachedToSystem == self
                    and _G.EditModeSystemSettingsDialog or nil)
            end)
        end
    end
end

function Positioning.Start()
    Positioning.HookDialogs()
    hookSystems()
    arrowKeys()
    -- combat: nothing of ours may hold the keyboard
    local combat = CreateFrame("Frame")
    combat:RegisterEvent("PLAYER_REGEN_DISABLED")
    combat:SetScript("OnEvent", function() if bar then bar:Hide() end listen(false) end)
    if EditModeManagerFrame and EditModeManagerFrame.HookScript then
        EditModeManagerFrame:HookScript("OnShow", function() Positioning.HookDialogs() hookSystems() end)
        if EditModeManagerFrame.ClearSelectedSystem then
            hooksecurefunc(EditModeManagerFrame, "ClearSelectedSystem", function() current = nil if bar then bar:Hide() end end)
        end
        EditModeManagerFrame:HookScript("OnHide", function() picking = nil current = nil if bar then bar:Hide() end end)
    end
end

-- kept so older callers still work: the section is gone, the bar does the job
function Positioning.Rows() return {} end
