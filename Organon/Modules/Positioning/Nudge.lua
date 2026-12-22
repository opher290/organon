-- Organon: Edit Mode positioning controls. A "Position" section, last in the dialog of every frame in Edit Mode:
-- X and Y boxes with a red + and - button on each side, and a Center Horizontally button.
--
--   rows = ns.Positioning.Rows(lib, frame)    -- Organon's own frames: append last to the frame's settings
--
-- Three kinds of frame, three ways to move them (a row's `backend`):
--   "own"     a frame registered with Organon's LibEditMode: the library moves it and saves its place
--   "flare"   a frame registered with FlareUI's FlareEditMode: the same, through that library
--   "system"  one of Blizzard's own Edit Mode frames: shifted by its anchor offset, then Edit Mode is told
-- Organon's own frames always have it; for the others it is Quality of Life > Convenience > Edit Mode Nudge.
-- Steps: 1 pixel a click, Shift 10, Alt 0.1.
local _, ns = ...
local L = ns.L

local Positioning = {}
ns.Positioning = Positioning

local KIND = "organonNudge"
local MAX_STEP, MID_STEP, MIN_STEP = 10, 1, 0.1
-- the buttons sit just outside the box: [own anchor, the box's anchor, x, y]
local BUTTONS = {
    { dir = "LEFT", atlas = "minus", from = "RIGHT", to = "LEFT", x = -6, y = 0 },
    { dir = "RIGHT", atlas = "plus", from = "LEFT", to = "RIGHT", x = 6, y = 0 },
    { dir = "UP", atlas = "plus", from = "BOTTOM", to = "TOP", x = 0, y = 4 },
    { dir = "DOWN", atlas = "minus", from = "TOP", to = "BOTTOM", x = 0, y = -4 },
}

-- Quality of Life > Convenience > Edit Mode Nudge: Blizzard's frames and FlareUI's (on unless turned off)
function Positioning.OthersEnabled()
    local c = ns.db and ns.db.convenience
    return not c or c.editModeNudge ~= false
end

local lib = ns.LibEditMode

-- the floating X/Y box above our own dialog: hidden (and click-through), the Position section replaces it
local function floatingBox(hide)
    local dialog = lib and lib.internal and lib.internal.dialog
    local coords = dialog and dialog.Coords
    if not coords then return end
    coords:SetAlpha(hide and 0 or 1)
    for _, child in ipairs({ coords:GetChildren() }) do
        if child.EnableMouse then child:EnableMouse(not hide) end
    end
end

local function round(value, places)
    local m = 10 ^ places
    return math.floor(value * m + 0.5) / m
end

local function step(precision)
    local size
    if IsShiftKeyDown() then size = MAX_STEP elseif IsAltKeyDown() then size = MIN_STEP else size = MID_STEP end
    return math.max(size, 10 ^ -precision)
end

local widgetMixin = {}

-- the frame being edited, and (for "own" and "flare") the library and selection that move it
function widgetMixin:Target()
    local setting = self.setting
    if not setting then return end
    if setting.backend == "system" then
        local dialog = _G.EditModeSystemSettingsDialog
        local system = dialog and dialog.attachedToSystem
        if system and system.GetPoint and system:GetPoint(1) then return system end
        return
    end
    local editLib = setting.lib
    local selection = editLib and editLib.frameSelections[setting.frame]
    if selection then return selection.parent, editLib, selection end
end

function widgetMixin:Position()
    local target, editLib, selection = self:Target()
    if not target then return end
    if self.setting.backend == "own" then
        return editLib.internal:CalculateParentPosition(selection)
    end
    local point, _, _, x, y = target:GetPoint(1)
    if not point then return end
    return point, round(x or 0, 1), round(y or 0, 1)
end

function widgetMixin:Read()
    local point, x, y = self:Position()
    if not point then return end
    self.point = point
    if x ~= self.x or y ~= self.y then
        self.x, self.y = x, y
        if not self.XEditBox:HasFocus() then self.XEditBox:SetText(tostring(x)) end
        if not self.YEditBox:HasFocus() then self.YEditBox:SetText(tostring(y)) end
    end
end

-- shift the frame by dx, dy (in its own scale's units, like the offsets in its anchor)
function widgetMixin:MoveBy(dx, dy)
    local target, editLib, selection = self:Target()
    if not target or InCombatLockdown() or (dx == 0 and dy == 0) then return end
    if self.setting.backend == "system" then
        local point, relTo, relPoint, x, y = target:GetPoint(1)
        target:ClearAllPoints()
        target:SetPoint(point, relTo, relPoint, (x or 0) + dx, (y or 0) + dy)
        if EditModeManagerFrame and EditModeManagerFrame.OnSystemPositionChange then
            EditModeManagerFrame:OnSystemPositionChange(target)
        end
    else
        editLib.internal:MoveParent(selection, dx, dy)
    end
    self.x = nil
    self:Read()
end

function widgetMixin:Nudge(dir)
    local target, editLib = self:Target()
    if not target then return end
    local precision = 1
    if self.setting.backend == "own" then precision = editLib.internal:GetFramePrecision(target) end
    local s = step(precision)
    if dir == "LEFT" then self:MoveBy(-s, 0) elseif dir == "RIGHT" then self:MoveBy(s, 0)
    elseif dir == "UP" then self:MoveBy(0, s) else self:MoveBy(0, -s) end
end

function widgetMixin:Submit()
    local _, x, y = self:Position()
    if not x then return end
    self:MoveBy((tonumber(self.XEditBox:GetText()) or x) - x, (tonumber(self.YEditBox:GetText()) or y) - y)
end

-- how far the frame must move sideways to sit in the middle of the screen
function widgetMixin:CenterOffset()
    local target = self:Target()
    local cx = target and target:GetCenter()
    if not cx then return 0 end
    local scale = target:GetEffectiveScale()
    local middle = UIParent:GetWidth() * UIParent:GetEffectiveScale() / 2
    return (middle - cx * scale) / scale
end

function widgetMixin:CenterHorizontally()
    self:MoveBy(round(self:CenterOffset(), 1), 0)
end

function widgetMixin:Setup(data)
    self.setting = data
    self.x, self.y = nil, nil
    self:Refresh()
    self:Read()
end

function widgetMixin:Refresh()
    local data = self.setting
    if data.backend == "own" then floatingBox(true) end
    self:SetShown((data.backend == "own" or Positioning.OthersEnabled())
        and (type(data.hidden) ~= "function" or not data.hidden()))
end

local function create()
    local frame = Mixin(CreateFrame("Frame", nil, UIParent), widgetMixin)
    frame:SetSize(330, 150)
    frame.align = "center"
    local box = CreateFrame("Frame", nil, frame)
    box:SetSize(190, 52)
    box:SetPoint("TOP", frame, "TOP", 0, -32)
    for _, name in ipairs({ "X", "Y" }) do
        local top = name == "X"
        local label = box:CreateFontString(nil, nil, "GameFontHighlightMedium")
        label:SetPoint(top and "BOTTOMLEFT" or "TOPLEFT", box, "LEFT", 8, top and 3 or -3)
        label:SetWidth(18)
        label:SetJustifyH("LEFT")
        label:SetText(name .. ":")
        local edit = CreateFrame("EditBox", nil, box, "InputBoxTemplate")
        edit:SetHeight(20)
        edit:SetPoint("LEFT", label, "RIGHT", 6, 0)
        edit:SetPoint("RIGHT", box, "RIGHT", -6, 0)
        edit:SetAutoFocus(false)
        edit:SetJustifyH("LEFT")
        edit:SetScript("OnEnterPressed", function(self) frame:Submit() self:ClearFocus() end)
        edit:SetScript("OnEscapePressed", function(self) frame.x = nil frame:Read() self:ClearFocus() end)
        edit:SetScript("OnEditFocusLost", function() frame.x = nil frame:Read() end)
        frame[name .. "EditBox"] = edit
    end
    for _, spec in ipairs(BUTTONS) do
        local button = CreateFrame("Button", nil, box)
        button:SetSize(24, 24)
        button:SetPoint(spec.from, box, spec.to, spec.x, spec.y)
        local base = "128-redbutton-" .. spec.atlas
        button:SetNormalAtlas(base)
        button:SetPushedAtlas(base .. "-pressed")
        button:SetHighlightAtlas(base .. "-highlight", "ADD")
        button:SetScript("OnMouseDown", function() frame:Nudge(spec.dir) end)
        frame[spec.dir .. "Button"] = button
    end
    -- Blizzard's red dialog button, the kind Reset To Default uses
    local center = CreateFrame("Button", nil, frame, "EditModeSystemSettingsDialogExtraButtonTemplate")
    center:SetPoint("BOTTOM", frame, "BOTTOM", 0, 4)
    if center.SetText then center:SetText(L["Center Horizontally"]) end
    if center.SetOnClickHandler then center:SetOnClickHandler(function() frame:CenterHorizontally() end)
    else center:SetScript("OnClick", function() frame:CenterHorizontally() end) end
    frame.CenterButton = center
    frame:SetScript("OnUpdate", function(self) self:Read() end)
    return frame
end

local function reset(_, frame)
    frame:Hide()
    frame.layoutIndex = nil
end

local function register(editLib)
    if editLib and editLib.internal and editLib.internal.CreatePool and editLib.internal.GetPool
        and not editLib.internal:GetPool(KIND) then
        editLib.internal:CreatePool(KIND, create, reset)
    end
end
register(lib)

-- The "Position" rows for one frame: a collapsible title, then the nudge box. backend is "own" (Organon's
-- LibEditMode), "flare" (FlareUI's FlareEditMode) or "system" (a Blizzard frame, which has no `frame`).
local function rows(editLib, frame, backend)
    local T = editLib.SettingType
    local open = false
    local others = backend ~= "own"
    return {
        { name = "|cffffd100" .. L["Position"] .. "|r", kind = T.Expander, default = false,
          hidden = others and function() return not Positioning.OthersEnabled() end or nil,
          get = function() return open end,
          set = function(_, value, fromReset) if fromReset then return end open = value and true or false end },
        { name = L["Position"], kind = KIND, frame = frame, lib = editLib, backend = backend,
          hidden = function() return not open end },
    }
end

function Positioning.Rows(editLib, frame)
    return rows(editLib, frame, "own")
end

-- Blizzard's own Edit Mode frames (action bars, unit frames, chat, ...): LibEditMode lists extra rows beside
-- Blizzard's dialog for a system. Registered once, for every system the client knows.
local registered = false
function Positioning.RegisterBlizzard(editLib)
    if registered or not (editLib and editLib.AddSystemSettings and Enum and Enum.EditModeSystem) then return end
    registered = true
    for _, id in pairs(Enum.EditModeSystem) do
        if type(id) == "number" then editLib:AddSystemSettings(id, rows(editLib, nil, "system")) end
    end
end

-- FlareUI's frames: its FlareEditMode library keeps each frame's settings and lets another addon append rows
-- (ExtendFrameSettings). Every frame registered now or later gets the section, last; a frame with no settings
-- of its own gets just this one.
local extended = setmetatable({}, { __mode = "k" })   -- frame -> the settings we last extended
function Positioning.RegisterFlareUI(flare)
    flare = flare or (LibStub and LibStub("FlareEditMode", true))
    if not (flare and flare.ExtendFrameSettings and flare.frameSettings and flare.frameSelections) then return false end
    register(flare)
    if not (flare.internal and flare.internal.GetPool and flare.internal:GetPool(KIND)) then return false end
    local function extend(frame)
        if not flare.frameSelections[frame] then return end
        if flare.frameSettings[frame] == nil then flare:AddFrameSettings(frame, {}) end
        if extended[frame] == flare.frameSettings[frame] then return end
        if flare:ExtendFrameSettings(frame, function() return rows(flare, frame, "flare") end) then
            extended[frame] = flare.frameSettings[frame]
        end
    end
    for frame in pairs(flare.frameSelections) do extend(frame) end
    hooksecurefunc(flare, "AddFrame", function(_, frame) extend(frame) end)
    hooksecurefunc(flare, "AddFrameSettings", function(_, frame) extend(frame) end)
    return true
end
