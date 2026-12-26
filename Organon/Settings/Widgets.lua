-- Organon: settings page building blocks, made from Blizzard's own scroll bar and fonts.
local _, ns = ...
local L = ns.L

local Widgets = {}
ns.Widgets = Widgets

-- the look the window was built in (Skin/Themes.lua); nil before it exists
local function theme()
    return ns.SettingsWindow and ns.SettingsWindow.GetTheme and ns.SettingsWindow.GetTheme()
end

-- Scroll ---------------------------------------------------------------------------
-- A scrolling area with Blizzard's MinimalScrollBar (the thin bar with a bronze thumb). Returns the
-- scroll frame and its child. Build a page into the child with normal anchors; the child grows to fit
-- whatever hangs below its bottom edge and the bar shows only when there is something to scroll.
-- Call child:Remeasure() after adding widgets later (it also runs on show and just after creation).
function Widgets.Scroll(parent)
    local scroll = CreateFrame("ScrollFrame", nil, parent)
    scroll:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    scroll:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -18, 0)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(1, 1)
    scroll:SetScrollChild(child)

    local ok, bar = pcall(CreateFrame, "EventFrame", nil, parent, "MinimalScrollBar")
    if ok and type(bar) == "table" and type(ScrollUtil) == "table"
        and type(ScrollUtil.InitScrollFrameWithScrollBar) == "function" then
        bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 6, -3)
        bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 6, 3)
        ScrollUtil.InitScrollFrameWithScrollBar(scroll, bar)
        local inner = scroll:GetScript("OnScrollRangeChanged")
        scroll:SetScript("OnScrollRangeChanged", function(self, x, y)
            if inner then inner(self, x, y) end
            bar:SetShown((y or 0) > 0)
        end)
    else
        scroll:EnableMouseWheel(true)
        scroll:SetScript("OnMouseWheel", function(self, delta)
            local range = self:GetVerticalScrollRange() or 0
            self:SetVerticalScroll(math.max(0, math.min(range, (self:GetVerticalScroll() or 0) - delta * 40)))
        end)
    end

    local viewHeight = 0
    function child:Remeasure()
        local top = self:GetTop()
        if not top then return end
        local lowest
        local function consider(object)
            if object.IsShown and not object:IsShown() then return end
            local bottom = object.GetBottom and object:GetBottom()
            if bottom and (not lowest or bottom < lowest) then lowest = bottom end
        end
        for _, object in ipairs({ self:GetChildren() }) do consider(object) end
        for _, object in ipairs({ self:GetRegions() }) do consider(object) end
        local needed = lowest and (top - lowest + 24) or 0
        self:SetHeight(math.max(viewHeight, needed, 1))
    end
    scroll:SetScript("OnSizeChanged", function(_, width, height)
        if width and width > 1 then child:SetWidth(width) end
        if height and height > 1 then viewHeight = height; child:SetHeight(height) end
        child:Remeasure()
    end)
    if C_Timer and C_Timer.After then
        C_Timer.After(0, function() child:Remeasure() end)
        C_Timer.After(0.3, function() child:Remeasure() end)
    end
    scroll:SetScript("OnShow", function() child:Remeasure() end)
    return scroll, child
end

-- Buttons, checkboxes, dropdowns, sliders -------------------------------------------------
-- Every control takes its look from the window's theme (Skin/Themes.lua), so the same page code draws a
-- Blizzard-looking control in the Blizzard look and a dark FlareUI-style one in the FlareUI look.

-- enabled may be nil (on), a boolean or a function returning one
local function isEnabled(enabled)
    if type(enabled) == "function" then return enabled() ~= false end
    return enabled ~= false
end

-- A panel button: Blizzard's own, dressed by the theme (the FlareUI look has dark buttons, not red ones).
function Widgets.Button(parent, text, width, height)
    local button = ns.Skin.CreateButton(parent, text, width, height)
    local look = theme()
    if look and look.SkinButton then look.SkinButton(button) end
    return button
end

-- Blizzard's settings checkbox. get() returns the saved value, set(value) saves it; enabled greys it out.
function Widgets.Checkbox(parent, get, set, enabled)
    local ok, check = pcall(CreateFrame, "CheckButton", nil, parent, "SettingsCheckboxTemplate")
    if not ok or type(check) ~= "table" then
        ok, check = pcall(CreateFrame, "CheckButton", nil, parent, "UICheckButtonTemplate")
    end
    if not ok or type(check) ~= "table" then
        check = CreateFrame("CheckButton", nil, parent)
        check:SetSize(26, 26)
        check:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
        check:SetPushedTexture("Interface\\Buttons\\UI-CheckBox-Down")
        check:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
    end
    -- the template's hover wash is sized for a Blizzard list row; keep it invisible on a plain page
    if type(check.HoverBackground) == "table" and check.HoverBackground.SetAlpha then
        check.HoverBackground:SetAlpha(0)
    end
    check:SetScript("OnClick", function(self)
        local checked = self:GetChecked() and true or false
        ns.Sounds.Play("click")
        set(checked)
        if parent.stack then parent.stack:Refresh() end    -- other rows may depend on this one
    end)
    function check:Refresh()
        self:SetChecked(get() and true or false)
        if isEnabled(enabled) then self:Enable() else self:Disable() end
    end
    check:Refresh()
    return check
end

-- Dropdown: items = { { id, label }, ... }. Blizzard's dropdown and menu; a button that cycles the items
-- where the client has neither.
function Widgets.Dropdown(parent, items, get, set, enabled)
    local function labelFor(id)
        for _, item in ipairs(items) do
            if item.id == id then return item.label end
        end
        return tostring(id)
    end
    local look = theme()
    local ok, dropdown = pcall(CreateFrame, "DropdownButton", nil, parent, look and look.dropdownTemplate or "WowStyle1DropdownTemplate")
    if not (ok and type(dropdown) == "table" and type(dropdown.SetupMenu) == "function") then
        ok, dropdown = pcall(CreateFrame, "DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    end
    if ok and type(dropdown) == "table" and type(dropdown.SetupMenu) == "function" then
        dropdown:SetWidth(200)
        dropdown:SetupMenu(function(_, root)
            for _, item in ipairs(items) do
                root:CreateRadio(item.label, function() return get() == item.id end, function() set(item.id) end)
            end
        end)
        function dropdown:Refresh()
            if self.GenerateMenu then self:GenerateMenu() end
            if self.SetEnabled then self:SetEnabled(isEnabled(enabled)) end
        end
        if look and look.SkinDropdown then look.SkinDropdown(dropdown) end
        dropdown:Refresh()
        return dropdown
    end
    local button = Widgets.Button(parent, labelFor(get()), 200, 24)
    button:SetScript("OnClick", function(self)
        local index = 1
        for i, item in ipairs(items) do
            if item.id == get() then index = i break end
        end
        local nextItem = items[(index % #items) + 1]
        set(nextItem.id)
        self:SetText(nextItem.label)
    end)
    function button:Refresh()
        self:SetText(labelFor(get()))
        if isEnabled(enabled) then self:Enable() else self:Disable() end
    end
    return button
end

-- Slider: Blizzard's thin bar with stepper arrows and the value on the right.
function Widgets.Slider(parent, min, max, step, get, set, format, enabled)
    local M = MinimalSliderWithSteppersMixin
    local ok, holder = pcall(CreateFrame, "Frame", nil, parent, "MinimalSliderWithSteppersTemplate")
    if type(M) == "table" and type(CreateMinimalSliderFormatter) == "function" and ok and type(holder) == "table"
        and type(holder.Init) == "function" and type(holder.Slider) == "table"
        and type(holder.RegisterCallback) == "function" then
        holder:SetWidth(250)
        local formatters = {}
        formatters[M.Label.Right] = CreateMinimalSliderFormatter(M.Label.Right, function(value)
            return string.format(format or "%.2f", value)
        end)
        local steps = math.max(1, math.floor((max - min) / step + 0.5))
        local refreshing = false
        holder:Init(get(), min, max, steps, formatters)
        holder:RegisterCallback(M.Event.OnValueChanged, function(_, value)
            if not refreshing then set(value) end
        end, holder)
        function holder:Refresh()
            refreshing = true
            local value = get()
            self.Slider:SetValue(value)
            if self.FormatValue then self:FormatValue(value) end
            self.Slider:SetEnabled(isEnabled(enabled))
            refreshing = false
        end
        return holder
    end
    -- plain slider where the template is missing
    local slider = CreateFrame("Slider", nil, parent)
    slider:SetSize(200, 16)
    slider:SetOrientation("HORIZONTAL")
    slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    slider:SetMinMaxValues(min, max)
    slider:SetValueStep(step)
    slider:SetObeyStepOnDrag(true)
    local refreshing = false
    slider:SetScript("OnValueChanged", function(_, value)
        if not refreshing then set(value) end
    end)
    function slider:Refresh()
        refreshing = true
        self:SetValue(get())
        refreshing = false
    end
    slider:Refresh()
    return slider
end

-- A dropdown for a feature with options inside it, as FlareUI does for Character Sheet Enchants: the closed box says Off, or
-- names what is ticked; the menu holds an Off entry, a divider, and a tick for each option.
--   tokens = { { id = "x", label = "...", info = { title, desc, preview } (optional, shown while the pointer is on it) }, ... }
--   get(id) -> boolean, set(id, boolean), clear() switches everything off
function Widgets.ToggleDropdown(parent, tokens, get, set, clear, enabled)
    local function summary()
        local names = {}
        for _, token in ipairs(tokens) do
            if get(token.id) then names[#names + 1] = token.label end
        end
        if #names == 0 then return ns.L["Off"] end
        local text = table.concat(names, ", ")
        if #text > 26 then text = string.format(ns.L["%d selected"], #names) end
        return text
    end
    local look = theme()
    local ok, dropdown = pcall(CreateFrame, "DropdownButton", nil, parent, look and look.dropdownTemplate or "WowStyle1DropdownTemplate")
    if not (ok and type(dropdown) == "table" and type(dropdown.SetupMenu) == "function") then
        ok, dropdown = pcall(CreateFrame, "DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    end
    if ok and type(dropdown) == "table" and type(dropdown.SetupMenu) == "function" then
        dropdown:SetWidth(200)
        local function paintText()
            local text = summary()
            if dropdown.OverrideText then dropdown:OverrideText(text)
            elseif dropdown.SetText then dropdown:SetText(text) end
        end
        dropdown:SetupMenu(function(_, root)
            local anyOn = false
            for _, token in ipairs(tokens) do if get(token.id) then anyOn = true end end
            root:CreateRadio(ns.L["Off"], function() return not anyOn end, function() clear(); paintText() end)
            root:CreateDivider()
            for _, token in ipairs(tokens) do
                local entry = root:CreateCheckbox(token.label, function() return get(token.id) end,
                    function() set(token.id, not get(token.id)); paintText() end)
                if token.info and entry and entry.SetOnEnter then
                    entry:SetOnEnter(function() ns.SettingsWindow.SetInfo(token.info) end)
                    if entry.SetOnLeave then entry:SetOnLeave(function() ns.SettingsWindow.ClearInfo() end) end
                end
            end
        end)
        function dropdown:Refresh()
            if self.GenerateMenu then self:GenerateMenu() end
            paintText()
            if self.SetEnabled then self:SetEnabled(isEnabled(enabled)) end
        end
        if look and look.SkinDropdown then look.SkinDropdown(dropdown) end
        dropdown:Refresh()
        return dropdown
    end
    -- no dropdown button in this game: one button that switches everything on, or off
    local button = Widgets.Button(parent, summary(), 200, 24)
    button:SetScript("OnClick", function(self)
        local anyOn = false
        for _, token in ipairs(tokens) do if get(token.id) then anyOn = true end end
        if anyOn then clear() else for _, token in ipairs(tokens) do set(token.id, true) end end
        self:SetText(summary())
    end)
    function button:Refresh()
        self:SetText(summary())
        if isEnabled(enabled) then self:Enable() else self:Disable() end
    end
    return button
end

-- Section headers ------------------------------------------------------------------
-- Level 1: large title (for example "License"). Level 2: smaller title. The theme dresses them.
function Widgets.Header(parent, text, level)
    level = level or 1
    local frame = CreateFrame("Frame", nil, parent)
    local look = theme()
    frame:SetHeight(level == 1 and (look and look.headerHeight1 or 28) or 22)
    frame.label = frame:CreateFontString(nil, "ARTWORK", ns.Fonts.Get(level == 1 and "section" or "subsection"))
    frame.label:SetPoint("TOPLEFT", 0, 0)
    frame.label:SetJustifyH("LEFT")
    frame.label:SetText(text)
    frame.level = level
    local look = theme()
    if look and look.StyleHeader then look.StyleHeader(frame, level) end
    return frame
end

-- Hover: an option row lights up and fills the Info Panel while the pointer is over it or its control.
local function watch(target, info, row)
    target:HookScript("OnEnter", function()
        if row and row.SetHot then row:SetHot(true) end
        if info then ns.SettingsWindow.SetInfo(info) end
    end)
    target:HookScript("OnLeave", function()
        if row and row.SetHot then row:SetHot(false) end
        if info then ns.SettingsWindow.ClearInfo() end
    end)
end

-- The search index: every option row adds its words as its page is built (Window.BuildAll builds them all) ---
Widgets.index = {}
function Widgets.IndexForget(page)
    for i = #Widgets.index, 1, -1 do
        if Widgets.index[i].page == page then table.remove(Widgets.index, i) end
    end
end

-- A section's Reset puts back what rows can name as their default: an On/Off row says "Off" or "On" in its info,
-- a dropdown names the choice, and any row may give defaultValue itself.
local function defaultOf(info, items)
    if not info then return nil end
    if info.defaultValue ~= nil then return info.defaultValue end
    if info.default == L["Off"] then return false end
    if info.default == L["On"] then return true end
    if items and info.default then
        for _, item in ipairs(items) do
            if item.label == info.default then return item.id end
        end
    end
    return nil
end

local function resetSection(rows)
    for _, row in ipairs(rows) do
        local want = row.default
        if want ~= nil then
            local now = row.get()
            if type(want) == "boolean" then now = now and true or false end
            if now ~= want then row.set(want) end
        end
    end
end

Widgets.ResetRows = resetSection

if _G.StaticPopupDialogs then
    StaticPopupDialogs["ORGANON_RESET_SECTION"] = {
        text = L["Reset the %s options to their defaults?"],
        button1 = L["Reset"],
        button2 = CANCEL or "Cancel",
        OnAccept = function(_, data)
            if not data then return end
            resetSection(data.rows)
            if ns.SettingsWindow and ns.SettingsWindow.Rebuild then ns.SettingsWindow.Rebuild(data.page) end
        end,
        timeout = 0, whileDead = 1, hideOnEscape = 1,
    }
end

-- Stack ------------------------------------------------------------------------------
-- Lays a page out top to bottom, in sections (a titled box in the FlareUI look, a titled block in the Blizzard
-- look). Every option row can carry info = { title, desc, tip, preview } for the Info Panel.
--   local stack = ns.Widgets.Stack(content, { x = 8, y = -8 })
--   stack:Section(L["Look"])
--   stack:Checkbox(L["Name"], get, set, enabled, info)
--   stack:Dropdown(L["Name"], items, get, set, enabled, info)
--   stack:Slider(L["Name"], min, max, step, get, set, "%d%%", enabled, info)
--   stack:Button(L["Name"], L["Label"], onClick, info)
--   stack:Row(L["Name"], value, info)           read-only value
--   stack:Paragraph(L["..."])                   wrapped text
-- The window closes the last open section when the page is built.
function Widgets.Stack(parent, options)
    options = options or {}
    local x = options.x or 16
    local stack = {
        parent = parent,
        x = x, right = x, x0 = x, right0 = x,
        y = options.y or -16,
        start = options.y or -16,
        spacing = options.spacing or 8,
        rowHeight = options.rowHeight or 26,
        controlX = options.controlX or 236,
        textWidth = options.textWidth or 520,
        empty = true,
        controls = {},
    }
    parent.stack = stack

    -- A level 1 header is a boxed section in the looks that draw one (the FlareUI look); pages written with headers
    -- take the same structure as pages written with sections.
    function stack:Header(text, level)
        local look = theme()
        if (level or 1) == 1 and look and look.Section then return self:Section(text) end
        return self:PlainHeader(text, level)
    end

    function stack:PlainHeader(text, level)
        level = level or 1
        if not self.empty then self.y = self.y - (level == 1 and 18 or 10) end
        local header = Widgets.Header(self.parent, text, level)
        header:SetPoint("TOPLEFT", self.parent, "TOPLEFT", self.x, self.y)
        header:SetPoint("TOPRIGHT", self.parent, "TOPRIGHT", -self.right, self.y)
        self.y = self.y - header:GetHeight() - self.spacing
        self.empty = false
        return header
    end

    -- A titled section: a box in looks that draw one, otherwise just the title.
    function stack:Section(text)
        self:EndSection()
        local look = theme()
        if look and look.Section then
            if not self.empty then self.y = self.y - 10 end
            local box = look.Section(self.parent)
            box:SetPoint("TOPLEFT", self.parent, "TOPLEFT", self.x0, self.y)
            box:SetPoint("TOPRIGHT", self.parent, "TOPRIGHT", -self.right0, self.y)
            self.box, self.boxTop = box, self.y
            local inset = look.sectionInset or 10
            self.x, self.right = self.x0 + inset, self.right0 + inset
            self.y = self.y - 6
            self.empty = true
            local header = self:PlainHeader(text)
            self.sectionName, self.sectionRows = text, {}
            self:Fold(header, text)
            self:ResetButton(header, text)
        else
            local header = self:PlainHeader(text)
            self.sectionName, self.sectionRows = text, {}
            self:Fold(header, text)
            self:ResetButton(header, text)
        end
    end

    -- A section folds shut when its title is clicked: only the title stays. The page is built again with the section's
    -- rows made on a hidden frame, so nothing below them moves and nothing is drawn. The choice is saved per page.
    function stack:Fold(header, text)
        local page = ns.SettingsWindow and ns.SettingsWindow.Selected and ns.SettingsWindow.Selected()
        if not (page and ns.db) then return end
        ns.db.collapsed = type(ns.db.collapsed) == "table" and ns.db.collapsed or {}
        local key = page .. "/" .. text
        local shut = ns.db.collapsed[key] == true
        local button = CreateFrame("Button", nil, header)
        button:SetAllPoints(header)
        button:SetFrameLevel(header:GetFrameLevel() + 3)
        local arrow = button:CreateTexture(nil, "OVERLAY")
        arrow:SetSize(16, 16)
        arrow:SetPoint("RIGHT", button, "RIGHT", -4, 2)
        local atlas = shut and "ui-questtrackerbutton-secondary-expand" or "ui-questtrackerbutton-secondary-collapse"
        if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then
            arrow:SetAtlas(atlas)
        else
            local glyph = button:CreateFontString(nil, "OVERLAY", ns.Fonts.Get("heading"))
            glyph:SetPoint("RIGHT", button, "RIGHT", -6, 2)
            glyph:SetText(shut and "+" or "-")
            arrow:Hide()
        end
        button:SetScript("OnClick", function()
            ns.db.collapsed[key] = not shut or nil
            ns.SettingsWindow.Rebuild(page)
        end)
        if shut then
            self.openParent, self.openY = self.parent, self.y
            local hidden = CreateFrame("Frame", nil, self.parent)
            hidden:SetAllPoints(self.parent)
            hidden:Hide()
            self.parent = hidden
        end
    end

    function stack:ResetButton(header, text)
        local page = ns.SettingsWindow and ns.SettingsWindow.Selected and ns.SettingsWindow.Selected()
        if not (page and _G.StaticPopup_Show) then return end
        local rows = self.sectionRows
        local button = Widgets.Button(header, L["Reset"], 54, 18)
        button:SetPoint("RIGHT", header, "RIGHT", -30, 2)
        button:SetFrameLevel(header:GetFrameLevel() + 6)
        button:Hide()
        button:SetScript("OnClick", function()
            StaticPopup_Show("ORGANON_RESET_SECTION", text, nil, { rows = rows, page = page })
        end)
        self.resetButton = button
    end

    -- remembers a row for the section's Reset
    function stack:Track(get, set, info, items)
        if not self.sectionRows then return end
        local want = defaultOf(info, items)
        if want ~= nil then
            self.sectionRows[#self.sectionRows + 1] = { get = get, set = set, default = want }
        end
    end

    -- a half-width row waits for its partner on the right: the next row, if it is half too, shares its line
    function stack:Flush()
        if self.pendingHalf then
            self.y = self.y - self.pendingHalf
            self.pendingHalf = nil
            self.empty = false
        end
    end

    function stack:EndSection()
        self:Flush()
        if self.resetButton then
            if #self.sectionRows > 0 then self.resetButton:Show() end
            self.resetButton, self.sectionRows = nil, nil
        end
        if self.openParent then
            self.parent, self.y = self.openParent, self.openY
            self.openParent, self.openY = nil, nil
        end
        if not self.box then return end
        self.y = self.y - 6
        self.box:SetHeight(self.boxTop - self.y)
        self.box = nil
        self.x, self.right = self.x0, self.right0
        self.y = self.y - 6
    end

    -- an option whose info says reload = true asks the player to reload once it is changed (the bar under the window)
    local function reloadAfter(set, info)
        if not (info and info.reload) then return set end
        return function(...)
            set(...)
            if ns.SettingsWindow and ns.SettingsWindow.NeedReload then ns.SettingsWindow.NeedReload() end
        end
    end

    -- The start of an option row: the row frame (it lights up under the pointer), the label on the left. Returns
    -- the label, the row's height, the row frame and the fonts.
    local function beginRow(self, text, info)
        local look = theme()
        local fonts = look and look.rowFonts or { label = "heading", value = "body" }
        local height = look and look.stackRowHeight or self.rowHeight
        if info and ns.SettingsWindow and ns.SettingsWindow.Selected then
            Widgets.index[#Widgets.index + 1] = {
                page = ns.SettingsWindow.Selected(), section = self.sectionName, title = text,
                desc = info.desc, tags = info.tags,
            }
        end
        local half = info and info.half and true or false
        local side = "full"
        if half then side = self.pendingHalf and "right" or "left" else self:Flush() end
        local plate = (look and look.RowPlate or Widgets.PlainRow)(self.parent)
        if side == "left" then
            -- a pair of options that belong to a feature above is set in as a pair, with the rail beside it
            local lead = 0
            plate:SetPoint("TOPLEFT", self.parent, "TOPLEFT", self.x + lead * 22, self.y)
            plate:SetPoint("TOPRIGHT", self.parent, "TOP", -6, self.y)
            if lead > 0 then
                local rail = self.parent:CreateTexture(nil, "BORDER")
                rail:SetColorTexture(0.55, 0.42, 0.24, 0.55)
                rail:SetPoint("TOPLEFT", self.parent, "TOPLEFT", self.x + lead * 22 - 8, self.y)
                rail:SetSize(1, height)
            end
        elseif side == "right" then
            plate:SetPoint("TOPLEFT", self.parent, "TOP", 6, self.y)
            plate:SetPoint("TOPRIGHT", self.parent, "TOPRIGHT", -self.right, self.y)
        else
            -- an option that belongs to the feature row above it (info.child = 1, or 2 when it belongs to another
            -- option) is set in from the left, with a thin bronze rail beside it
            local depth = 0      -- dependent rows sit flush and grey out, as in FlareUI (info.child is kept, with no effect)
            local indent = 0
            plate:SetPoint("TOPLEFT", self.parent, "TOPLEFT", self.x + indent, self.y)
            plate:SetPoint("TOPRIGHT", self.parent, "TOPRIGHT", -self.right, self.y)
            if depth > 0 then
                local rail = self.parent:CreateTexture(nil, "BORDER")
                rail:SetColorTexture(0.55, 0.42, 0.24, 0.55)
                rail:SetPoint("TOPLEFT", self.parent, "TOPLEFT", self.x + indent - 8, self.y)
                rail:SetSize(1, height)
            end
        end
        self.rowSide = side
        plate:SetHeight(height - (look and look.stackRowGap or 2))
        local label = ns.Skin.CreateLabel(self.parent, fonts.label, text)
        label:SetPoint("LEFT", plate, "LEFT", 12, 0)
        if look and look.controlsRight then
            label:SetPoint("RIGHT", plate, "RIGHT", -(half and 52 or (self.controlsRoom or 290)), 0)    -- up to the control's room
        else
            label:SetWidth(self.controlX - 24)
        end
        if info then
            local copy = { title = text }
            for key, value in pairs(info) do copy[key] = value end
            info = copy
        end
        watch(plate, info, plate)
        return label, height, plate, fonts, info
    end

    local function endRow(self, height)
        if self.rowSide == "left" then
            self.pendingHalf = height          -- the partner goes beside it on the same line
            return
        end
        self.pendingHalf = nil
        self.y = self.y - height
        self.empty = false
    end

    -- the control sits in the value column, centred on the row; hovering it counts as hovering the row
    local function place(self, control, plate, info, label, enabled)
        local look = theme()
        if look and look.controlsRight then
            control:SetPoint("RIGHT", plate, "RIGHT", -12, 0)     -- /fui: the control ends at the row's right edge
        else
            control:SetPoint("LEFT", plate, "LEFT", self.controlX, 0)
        end
        -- the row plate takes the mouse too: the control sits clearly above it, so it is the control that is clicked
        if control.SetFrameLevel and plate.GetFrameLevel then control:SetFrameLevel(plate:GetFrameLevel() + 3) end
        watch(control, info, plate)
        control.settingLabel, control.settingEnabled = label, enabled
        if info and enabled ~= nil then info.isDisabled = function() return not isEnabled(enabled) end end
        table.insert(self.controls, control)
        if label then label.baseColor = { label:GetTextColor() } end
        self:PaintLabel(control)
    end

    -- grey a row's label while its control is off
    function stack:PaintLabel(control)
        local label = control.settingLabel
        if not label then return end
        if isEnabled(control.settingEnabled) then
            local c = label.baseColor
            if c and c[1] then label:SetTextColor(c[1], c[2], c[3]) end
        else
            label:SetTextColor(0.5, 0.5, 0.5)
        end
    end

    -- bring every control up to date with the saved values (and its enabled state)
    function stack:Refresh()
        for _, control in ipairs(self.controls) do
            if control.Refresh then control:Refresh() end
            self:PaintLabel(control)
        end
    end

    function stack:Row(text, value, info)
        local _, height, plate, fonts = beginRow(self, text, info)
        local shown = ns.Skin.CreateLabel(self.parent, fonts.value, value)
        local look = theme()
        if look and look.controlsRight then
            shown:SetPoint("RIGHT", plate, "RIGHT", -12, 0)
            shown:SetJustifyH("RIGHT")
        else
            shown:SetPoint("LEFT", plate, "LEFT", self.controlX, 0)
        end
        endRow(self, height)
        return shown
    end

    function stack:Checkbox(text, get, set, enabled, info)
        local label, height, plate, _, row = beginRow(self, text, info)
        local check = Widgets.Checkbox(self.parent, get, reloadAfter(set, info), enabled)
        self:Track(get, reloadAfter(set, info), info)
        place(self, check, plate, row, label, enabled)
        -- a click anywhere on the row flips it, as in /fui
        plate:SetScript("OnMouseUp", function(_, button)
            if button == "LeftButton" and check:IsEnabled() then check:Click() end
        end)
        endRow(self, height)
        return check
    end

    function stack:Dropdown(text, items, get, set, enabled, info)
        local label, height, plate, _, row = beginRow(self, text, info)
        local dropdown = Widgets.Dropdown(self.parent, items, get, reloadAfter(set, info), enabled)
        self:Track(get, reloadAfter(set, info), info, items)
        place(self, dropdown, plate, row, label, enabled)
        endRow(self, height)
        return dropdown
    end

    function stack:ToggleDropdown(text, tokens, get, set, clear, enabled, info)
        local label, height, plate, _, row = beginRow(self, text, info)
        local dropdown = Widgets.ToggleDropdown(self.parent, tokens, get, reloadAfter(set, info), clear, enabled)
        place(self, dropdown, plate, row, label, enabled)
        endRow(self, height)
        return dropdown
    end

    function stack:Slider(text, min, max, step, get, set, format, enabled, info)
        local label, height, plate, _, row = beginRow(self, text, info)
        local slider = Widgets.Slider(self.parent, min, max, step, get, reloadAfter(set, info), format, enabled)
        place(self, slider, plate, row, label, enabled)
        endRow(self, height)
        return slider
    end

    function stack:Button(text, buttonText, onClick, info)
        local _, height, plate, _, row = beginRow(self, text, info)
        local button = Widgets.Button(self.parent, buttonText, 200, 24)
        button:SetScript("OnClick", function() ns.Sounds.Play("click"); onClick() end)
        place(self, button, plate, row)
        endRow(self, height)
        return button
    end

    -- A row of tabs above a block of content: one is selected, a click selects another. They are Blizzard's own tab
    -- buttons (the Game and AddOns tabs of its settings), every tab from the same art with its own selected state. Only a
    -- game without that button gets a plain stand-in.
    --   stack:Tabs({ { id = "a", label = "First" }, ... }, get, set, info)
    function stack:Tabs(items, get, set, info)
        self:Flush()
        local TAB_H, GAP, PAD = 30, 4, 18
        local bar = CreateFrame("Frame", nil, self.parent)
        bar:SetPoint("TOPLEFT", self.parent, "TOPLEFT", self.x + 4, self.y)
        bar:SetPoint("TOPRIGHT", self.parent, "TOPRIGHT", -self.right, self.y)
        bar:SetHeight(TAB_H + 2)
        if info then
            info = { title = info.title, desc = info.desc, tip = info.tip, default = info.default, preview = info.preview, previewHeight = info.previewHeight }
        end
        local buttons = {}
        local function paint()
            local selected = get()
            for _, tab in ipairs(buttons) do
                local on = tab.id == selected
                if tab.native then
                    if tab.SetTabSelected then tab:SetTabSelected(on)
                    elseif on and PanelTemplates_SelectTab then PanelTemplates_SelectTab(tab)
                    elseif PanelTemplates_DeselectTab then PanelTemplates_DeselectTab(tab) end
                else
                    tab.back:SetColorTexture(on and 0.20 or 0.06, on and 0.15 or 0.05, on and 0.08 or 0.04, on and 0.95 or 0.85)
                    tab.bar:SetShown(on)
                    if on then tab.text:SetTextColor(1, 0.84, 0.5) else tab.text:SetTextColor(0.78, 0.74, 0.66) end
                end
            end
        end

        -- Blizzard's own tab button, sized to its label with the art's side margins so it is never clipped
        local function nativeTab(item)
            local made, tab = pcall(CreateFrame, "Button", nil, bar, "PanelTopTabButtonTemplate")
            if not (made and type(tab) == "table" and tab.SetText) then return nil end
            tab.native = true
            tab:SetText(item.label)
            local fs = tab.GetFontString and tab:GetFontString()
            if type(fs) ~= "table" then fs = tab.Text end
            local width = type(fs) == "table" and fs.GetStringWidth and fs:GetStringWidth()
            if type(width) ~= "number" or width < 10 then width = #item.label * 8 end
            tab:SetWidth(math.ceil(width) + 48)
            return tab, 0
        end

        -- the stand-in for a game without that button: a dark plate, bronze edge, gold bar under the selected one
        local function plainTab(item)
            local tab = CreateFrame("Button", nil, bar)
            tab:SetHeight(TAB_H)
            tab.back = tab:CreateTexture(nil, "BACKGROUND")
            tab.back:SetAllPoints()
            for _, side in ipairs({ "TOP", "LEFT", "RIGHT" }) do
                local line = tab:CreateTexture(nil, "BORDER")
                line:SetColorTexture(0.55, 0.42, 0.24, 1)
                if side == "TOP" then
                    line:SetPoint("TOPLEFT"); line:SetPoint("TOPRIGHT"); line:SetHeight(1)
                elseif side == "LEFT" then
                    line:SetPoint("TOPLEFT"); line:SetPoint("BOTTOMLEFT"); line:SetWidth(1)
                else
                    line:SetPoint("TOPRIGHT"); line:SetPoint("BOTTOMRIGHT"); line:SetWidth(1)
                end
            end
            tab.bar = tab:CreateTexture(nil, "ARTWORK")
            tab.bar:SetColorTexture(1, 0.82, 0.3, 1)
            tab.bar:SetPoint("BOTTOMLEFT"); tab.bar:SetPoint("BOTTOMRIGHT"); tab.bar:SetHeight(3)
            tab.text = ns.Skin.CreateLabel(tab, "heading", item.label)
            tab.text:SetPoint("CENTER", tab, "CENTER", 0, 1)
            local width = tab.text.GetStringWidth and tab.text:GetStringWidth()
            if type(width) ~= "number" or width < 10 then width = #item.label * 8 end
            tab:SetWidth(math.ceil(width) + PAD * 2)
            tab:SetScript("OnEnter", function() if tab.id ~= get() then tab.back:SetColorTexture(0.12, 0.09, 0.05, 0.95) end end)
            tab:SetScript("OnLeave", paint)
            return tab, GAP
        end

        local previous
        for _, item in ipairs(items) do
            local tab, gap = nativeTab(item)
            if not tab then tab, gap = plainTab(item) end
            tab.id = item.id
            if previous then tab:SetPoint("LEFT", previous, "RIGHT", gap, 0)
            else tab:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0) end
            tab:SetScript("OnClick", function()
                if ns.Sounds and ns.Sounds.Play then ns.Sounds.Play("click") end
                set(item.id)
                self:Refresh()
            end)
            watch(tab, info, nil)
            buttons[#buttons + 1] = tab
            previous = tab
        end
        function bar:Refresh() paint() end
        table.insert(self.controls, bar)
        paint()
        self.y = self.y - TAB_H - 2
        self.empty = false
        return bar
    end

    -- A wrapped paragraph in the white body font.
    function stack:Paragraph(text)
        self:Flush()
        local label = ns.Skin.CreateLabel(self.parent, "body", text)
        label:SetPoint("TOPLEFT", self.parent, "TOPLEFT", self.x + 12, self.y - 2)
        label:SetWidth(self.textWidth)
        label:SetWordWrap(true)
        label:SetJustifyV("TOP")
        local height = label:GetStringHeight()
        if type(height) ~= "number" or height < 14 then height = 14 end
        self.y = self.y - height - self.spacing
        self.empty = false
        return label
    end

    function stack:Gap(amount) self:Flush(); self.y = self.y - amount end

    -- Total height used so far.
    function stack:Height() self:Flush(); return self.start - self.y end

    return stack
end

-- the row frame of a theme with no row plate: no fill, no light
function Widgets.PlainRow(parent)
    local row = CreateFrame("Frame", nil, parent)
    row:EnableMouse(true)
    function row:SetHot() end
    return row
end
