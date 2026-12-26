-- Organon: the two looks of Organon's window.
--   vanilla  Blizzard's own Settings window: its frame template, brown category headers, list rows.
--   flareui  FlareUI's /fui look: warm stone ground, heavy bronze frame, dark plates edged in bronze.
-- The window uses the FlareUI look when FlareUI is loaded and the vanilla look otherwise. Both are
-- drawn from Blizzard's own textures and atlases (the FlareUI look reads FlareUI's colours, not its
-- files), so neither needs FlareUI's art. A theme is a table of small functions; Window.lua calls them
-- and never asks which theme it has.
--
--   theme.layout           numbers the window lays out by: navLeft, navTop, bottom, pageRight
--   theme.CreateFrame(name)         the window frame; returns it, and false when the look cannot be drawn
--   theme.Backing(frame, nav, pageArea)   art behind the list and the page (optional)
--   theme.Header(nav)               a section header frame with .text
--   theme.Row(nav, name)            a list row with .text
--   theme.SetRowState(row, active)
--   theme.Divider(pageArea)         the rule under the page title
local _, ns = ...
local L = ns.L

local Themes = {}
ns.Themes = Themes

local WHITE = "Interface\\Buttons\\WHITE8X8"
local ROCK = "Interface\\FrameGeneral\\UI-Background-Rock"
local TOOLTIP_EDGE = "Interface\\Tooltips\\UI-Tooltip-Border"

local function isTable(value) return type(value) == "table" end

-- FlareUI's bronze, as colours: resting edge, edge under the pointer, muted rule, selected bar.
local BRONZE = { 0.65, 0.49, 0.27 }
local BRONZE_HOVER = { 0.98, 0.74, 0.36 }
local BRONZE_BAR = { 1, 0.84, 0.50 }

-- Vanilla ----------------------------------------------------------------------------------
local vanilla = {
    name = "vanilla",
    layout = { navLeft = 18, navTop = -76, bottom = 46, pageRight = -22, infoWidth = 250 },
    descColor = { 0.80, 0.80, 0.80 },       -- the page description under the title
}
Themes.vanilla = vanilla

function vanilla.CreateFrame(name)
    local frame, template = ns.Skin.CreateFrame("panel", name, UIParent)
    if template == "SettingsFrameTemplate" then
        -- Blizzard's SettingsFrameTemplate: flat panel, nine-slice border, title and close button.
        if isTable(frame.Inset) then frame.Inset:Hide() end
        if ButtonFrameTemplate_HideButtonBar then pcall(ButtonFrameTemplate_HideButtonBar, frame) end
    elseif not template then
        local bg = frame:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.08, 0.06, 0.04, 0.95)
        local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -4, -4)
        close:SetScript("OnClick", function() frame:Hide() end)
    end
    if frame.SetTitle then pcall(frame.SetTitle, frame, L["Organon"]) end

    -- The rounded inner border Blizzard lays over the content area.
    frame.innerFrame = frame:CreateTexture(nil, "OVERLAY")
    if ns.Atlas.Apply(frame.innerFrame, "settings-inner", 0, 0, 0, 0) then
        frame.innerFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", 17, -64)
    else
        frame.innerFrame:Hide()
    end
    return frame
end

function vanilla.Header(nav)
    local header = CreateFrame("Frame", nil, nav)
    header:SetHeight(30)
    header.bg = header:CreateTexture(nil, "ARTWORK")
    header.atlas = ns.Atlas.Apply(header.bg, "nav-header", 0.18, 0.12, 0.05, 0.9)
    if header.atlas then header.bg:SetPoint("TOPLEFT", header, "TOPLEFT", 0, 0) else header.bg:SetAllPoints() end
    header.text = header:CreateFontString(nil, "OVERLAY", ns.Fonts.Get("navHeader"))
    header.text:SetPoint("LEFT", header, "LEFT", 20, -1)
    return header
end

function vanilla.Row(nav, name)
    local row = CreateFrame("Button", nil, nav)
    row.active = row:CreateTexture(nil, "BACKGROUND")
    row.active:SetAllPoints()
    ns.Atlas.Apply(row.active, "nav-active", 0.8, 0.6, 0.1, 0.25)
    row.active:Hide()
    row.hover = row:CreateTexture(nil, "HIGHLIGHT")
    row.hover:SetAllPoints()
    ns.Atlas.Apply(row.hover, "nav-hover", 1, 1, 1, 0.10)
    row.text = ns.Skin.CreateLabel(row, "heading", name)    -- gold, like Blizzard's category buttons
    row.text:SetPoint("LEFT", row, "LEFT", 22, 0)
    return row
end

function vanilla.SetRowState(row, active)
    if active then row.active:Show() else row.active:Hide() end
    local font = _G[ns.Fonts.Get(active and "body" or "heading")]   -- white when open, gold otherwise
    if font then row.text:SetFontObject(font) end
end

function vanilla.Divider(pageArea)
    local divider = pageArea:CreateTexture(nil, "ARTWORK")
    divider.isAtlas = ns.Atlas.Apply(divider, "settings-divider", 0.5, 0.4, 0.2, 0.8)
    if not divider.isAtlas then divider:SetHeight(1) end
    vanilla.PlaceDivider(divider, pageArea, -50)
    return divider
end

-- the rule under the page title: Blizzard's atlas hangs from the top centre, the plain one spans the page
function vanilla.PlaceDivider(divider, pageArea, y)
    divider:ClearAllPoints()
    if divider.isAtlas then
        divider:SetPoint("TOP", pageArea, "TOP", 0, y)
    else
        divider:SetPoint("TOPLEFT", pageArea, "TOPLEFT", 0, y)
        divider:SetPoint("TOPRIGHT", pageArea, "TOPRIGHT", 0, y)
    end
end

-- the Info Panel sits in one of Blizzard's own insets
function vanilla.Backing(frame, nav, pageArea, info)
    local ok, inset = pcall(CreateFrame, "Frame", nil, frame, "InsetFrameTemplate")
    if ok and isTable(inset) then
        inset:SetFrameLevel((frame:GetFrameLevel() or 0) + 1)
        inset:SetPoint("TOPLEFT", info, "TOPLEFT", -8, 8)
        inset:SetPoint("BOTTOMRIGHT", info, "BOTTOMRIGHT", 8, -8)
    end
end

-- an option row: bare, lit by a soft white wash under the pointer (Blizzard's list highlight)
function vanilla.RowPlate(parent)
    local row = CreateFrame("Frame", nil, parent)
    row:EnableMouse(true)
    row.hover = row:CreateTexture(nil, "BACKGROUND")
    row.hover:SetAllPoints()
    ns.Atlas.Apply(row.hover, "nav-hover", 1, 1, 1, 0.10)
    row.hover:Hide()
    function row:SetHot(on) self.hover:SetShown(on) end
    return row
end

-- FlareUI ----------------------------------------------------------------------------------
local flareui = {
    name = "flareui",
    -- /fui's measures: 1180 x 790 window, a 46 high header, boxes 14 in from the edge and 8 apart (200 | page | 280),
    -- 10 of padding inside each box (the areas below are the boxes less that padding)
    layout = { width = 1180, height = 790, navLeft = 24, navTop = -70, bottom = 24, pageRight = -24, navWidth = 180,
               infoWidth = 260, gap = 28, navInset = 0, boxPad = 10,
               rowHeight = 30, rowGap = 0, headerHeight = 30, sectionGap = 10, noCloseButton = true },
    descColor = { 0.64, 0.6, 0.54 },
    descFont = "small",
    sectionInset = 10,
    hideFirstHeader = true,           -- the first group has no label, as in /fui
    pageTitleFont = "pageTitleGold",  -- the page's title is gold
    rowFonts = { label = "body", value = "heading" },    -- a page row: white label, gold value
    stackRowHeight = 40,      -- a 36 high plate and a 4 gap
    controlsRight = true,     -- options end at the row's right edge, as in /fui
    dropdownTemplate = "WowStyle2DropdownTemplate",     -- the grey box with the bronze rim
    stackRowGap = 4,
    headerHeight1 = 34,
}
Themes.flareui = flareui

local HUB_ICON = "Interface\\AddOns\\Organon\\Media\\logo.tga"
local TAN = { 0.68, 0.62, 0.50 }      -- the muted section labels
local FILL_LEFT = { 0.80, 0.60, 0.34, 0.75 }    -- the open row's fill, left to right (as /fui)
local FILL_RIGHT = { 0.32, 0.24, 0.13, 0.40 }

-- a dark plate with a thin bronze edge, drawn from plain colour: FlareUI's own edge art is not bundled
local EDGE_COLOR = { 0.65, 0.49, 0.27 }
local function thinEdge(frame, width)
    local lines = {}
    local function line(a, b, w, h)
        local t = frame:CreateTexture(nil, "BORDER")
        t:SetPoint(a, frame, a)
        t:SetPoint(b, frame, b)
        if w then t:SetWidth(w) end
        if h then t:SetHeight(h) end
        t:SetColorTexture(EDGE_COLOR[1], EDGE_COLOR[2], EDGE_COLOR[3], 1)
        lines[#lines + 1] = t
    end
    line("TOPLEFT", "TOPRIGHT", nil, width)
    line("BOTTOMLEFT", "BOTTOMRIGHT", nil, width)
    line("TOPLEFT", "BOTTOMLEFT", width, nil)
    line("TOPRIGHT", "BOTTOMRIGHT", width, nil)
    function frame:SetEdgeShown(shown) for _, t in ipairs(lines) do t:SetShown(shown) end end
    return lines
end

local function plate(parent, alpha)
    local box = CreateFrame("Frame", nil, parent)
    local fill = box:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints()
    fill:SetColorTexture(0, 0, 0, alpha)
    thinEdge(box, 2)
    return box
end

-- The round page icon: every picture (the hub emblem included) is cropped to a circle (Blizzard's portrait mask) that sits inside Blizzard's ring,
-- which is `size` across; the art is 84% of that so its edge can never show outside the ring.
-- Returns the art, the ring and setPath(path) for changing the picture later.
local function pageIcon(parent, path, x, size)
    size = size or 24
    local art = parent:CreateTexture(nil, "ARTWORK")
    local mask = parent.CreateMaskTexture and parent:CreateMaskTexture()
    if type(mask) == "table" then
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(art)
    else
        mask = nil
    end
    local ringAtlas = ns.Atlas.Resolve("icon-ring")
    local ring
    if ringAtlas then
        ring = parent:CreateTexture(nil, "OVERLAY")
        ring:SetAtlas(ringAtlas)
        ring:SetPoint("CENTER", art, "CENTER")
        ring:SetSize(size, size)
    end
    art:ClearAllPoints()
    if x then art:SetPoint("CENTER", parent, "LEFT", x + size / 2, 0) else art:SetPoint("CENTER", parent, "CENTER") end
    local masked
    local function setPath(newPath)
        local own = newPath == HUB_ICON    -- the square logo wears its own gold frame: no circle, no ring
        art:SetTexture(newPath)
        local side = own and size or size * 0.84
        art:SetSize(side, side)
        if mask then
            if own and masked then art:RemoveMaskTexture(mask) masked = false
            elseif not own and not masked then art:AddMaskTexture(mask) masked = true end
        end
        if ring then ring:SetShown(not own) end
    end
    setPath(path)
    return art, ring, setPath
end
Themes.RoundIcon = pageIcon

function flareui.CreateFrame(name)
    local ok, frame = pcall(CreateFrame, "Frame", name, UIParent, "BackdropTemplate")
    if not (ok and isTable(frame) and frame.SetBackdrop) then return nil end

    -- the ground: the game's rock tile as it is (FlareUI's default "Rock, natural": no tint, wash or glow),
    -- with a shade toward the bottom
    local art = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
    art:SetPoint("TOPLEFT", 3, 8)
    art:SetPoint("BOTTOMRIGHT", -3, -8)
    art:SetTexture(ROCK, "REPEAT", "REPEAT")
    art:SetHorizTile(true)
    art:SetVertTile(true)
    if CreateColor then
        local shade = frame:CreateTexture(nil, "BACKGROUND", nil, 3)
        shade:SetPoint("BOTTOMLEFT", art)
        shade:SetPoint("BOTTOMRIGHT", art)
        shade:SetHeight(240)
        shade:SetColorTexture(1, 1, 1)
        shade:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0.5), CreateColor(0, 0, 0, 0))
    end

    -- the heavy bronze frame with its rivets top left and bottom right; the tooltip edge where the client lacks it
    local frameAtlas = ns.Atlas.Resolve("frame-bronze")
    local edge
    if frameAtlas then
        local border = CreateFrame("Frame", nil, frame)
        border:SetAllPoints()
        border:SetFrameLevel((frame:GetFrameLevel() or 0) + 30)
        -- it covers the whole window and only draws: nothing under it may be blocked (it and anything it holds take no
        -- mouse, and their hit area is emptied as a second guard)
        local function mouseless(target)
            if target.EnableMouse then target:EnableMouse(false) end
            if target.SetHitRectInsets then target:SetHitRectInsets(10000, 10000, 10000, 10000) end
        end
        mouseless(border)
        frame:SetClampRectInsets(-9, 9, 15, -15)      -- the frame stands past the window: kept on screen with it
        edge = border:CreateTexture(nil, "BORDER")
        edge:SetAtlas(frameAtlas)
        edge:SetPoint("TOPLEFT", -9, 15)
        edge:SetPoint("BOTTOMRIGHT", 9, -15)
        for _, corner in ipairs({ { "bracket-TL", "TOPLEFT" }, { "bracket-BR", "BOTTOMRIGHT" } }) do
            local atlas = ns.Atlas.Resolve(corner[1])
            if atlas then
                local rivet = border:CreateTexture(nil, "ARTWORK")
                rivet:SetAtlas(atlas, true)
                rivet:SetPoint(corner[2], edge, corner[2])
            end
        end
        for _, child in ipairs({ border:GetChildren() }) do mouseless(child) end
    else
        art:SetPoint("TOPLEFT", 3, -3)
        art:SetPoint("BOTTOMRIGHT", -3, 3)
        frame:SetBackdrop({ edgeFile = TOOLTIP_EDGE, edgeSize = 16 })
        frame:SetBackdropBorderColor(BRONZE[1], BRONZE[2], BRONZE[3], 1)
    end

    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    if edge then close:SetPoint("TOPRIGHT", edge, "TOPRIGHT", -2, -2) else close:SetPoint("TOPRIGHT", -4, -4) end
    close:SetFrameLevel((frame:GetFrameLevel() or 0) + 40)
    close:SetScript("OnClick", function() frame:Hide() end)

    -- the header row: the hub emblem in a bronze ring, the name in gold and the version beside it
    ns.Fonts.UseFlareUI()
    local logo = CreateFrame("Frame", nil, frame)
    logo:SetSize(50, 50)
    logo:SetPoint("TOPLEFT", frame, "TOPLEFT", 14, -8)
    pageIcon(logo, HUB_ICON, nil, 50)
    -- the logo opens the About card
    logo:EnableMouse(true)
    logo:SetScript("OnMouseUp", function() if ns.About then ns.About.Toggle() end end)
    logo:SetScript("OnEnter", function(self)
        if GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(L["About Organon"])
            GameTooltip:Show()
        end
    end)
    logo:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    frame.title = frame:CreateFontString(nil, "ARTWORK", ns.Fonts.Get("pageTitle"))
    frame.title:SetPoint("LEFT", logo, "RIGHT", 10, 1)
    frame.title:SetText(L["Organon"])
    local version = frame:CreateFontString(nil, "ARTWORK", ns.Fonts.Get("navHeader"))
    version:SetPoint("LEFT", frame.title, "RIGHT", 8, -2)
    version:SetText(ns.version or "")
    return frame
end

-- a plate behind the list, the page and the Info Panel
function flareui.Backing(frame, nav, pageArea, info)
    local level = (frame:GetFrameLevel() or 0) + 1
    local pad = flareui.layout.boxPad
    for index, area in ipairs({ nav, pageArea, info }) do
        local box = plate(frame, index == 2 and 0.30 or 0.40)    -- the page a little lighter, as in /fui
        box:SetFrameLevel(level)
        box:SetPoint("TOPLEFT", area, "TOPLEFT", -pad, pad)
        box:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", pad, -pad)
    end
end

-- a section label: small muted tan text, no rule (like "Combat" in /fui)
function flareui.Header(nav)
    local header = CreateFrame("Frame", nil, nav)
    header:SetHeight(24)
    header.text = header:CreateFontString(nil, "OVERLAY", ns.Fonts.Get("navHeader"))
    header.text:SetPoint("LEFT", header, "LEFT", 10, -4)
    return header
end

-- a round page icon: the art under a circle mask and Blizzard's ring

-- a row: bare text on the box. The open page is a rounded box with a thin bronze edge and a dark bronze fill
-- fading to the right, with a gold bar standing outside its left edge (as in /fui). The pointer lights the
-- box's edge gold with a faint wash.
-- (the /fui open row: fill, thin edge and gold bar all start at the row's left edge)
function flareui.Row(nav, name, icon)
    local row = CreateFrame("Button", nil, nav)
    local box = CreateFrame("Frame", nil, row)
    box:SetAllPoints(row)
    thinEdge(box, 1)
    row.box = box
    row.selected = box:CreateTexture(nil, "BACKGROUND")
    row.selected:SetPoint("TOPLEFT", 1, -1)
    row.selected:SetPoint("BOTTOMRIGHT", -1, 1)
    row.selected:SetColorTexture(1, 1, 1)
    if CreateColor then
        row.selected:SetGradient("HORIZONTAL", CreateColor(FILL_LEFT[1], FILL_LEFT[2], FILL_LEFT[3], FILL_LEFT[4]),
            CreateColor(FILL_RIGHT[1], FILL_RIGHT[2], FILL_RIGHT[3], FILL_RIGHT[4]))
    else
        row.selected:SetColorTexture(FILL_LEFT[1], FILL_LEFT[2], FILL_LEFT[3], FILL_LEFT[4])
    end
    row.selected:Hide()
    box:SetEdgeShown(false)
    row.hover = row:CreateTexture(nil, "HIGHLIGHT")
    row.hover:SetAllPoints(row)
    row.hover:SetColorTexture(BRONZE_BAR[1], BRONZE_BAR[2], BRONZE_BAR[3], 0.22)
    -- the bar, icon and text sit on a frame above the box: a child frame draws over its parent's own regions
    local content = CreateFrame("Frame", nil, row)
    content:SetAllPoints(row)
    content:SetFrameLevel((box:GetFrameLevel() or 0) + 2)
    row.bar = content:CreateTexture(nil, "ARTWORK")
    row.bar:SetColorTexture(BRONZE_BAR[1], BRONZE_BAR[2], BRONZE_BAR[3])
    row.bar:SetWidth(3)
    row.bar:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -5)
    row.bar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 5)
    row.bar:Hide()
    local textX = 12
    if icon then
        row.icon = pageIcon(content, icon, 10, 24)
        textX = 36
    end
    row.text = ns.Skin.CreateLabel(content, "navRow", name)
    row.text:SetPoint("LEFT", row, "LEFT", textX, 0)
    return row
end

function flareui.SetRowState(row, active)
    row.isActive = active
    row.selected:SetShown(active)
    row.bar:SetShown(active)
    row.box:SetEdgeShown(active)
    -- gold on the open page, warm white otherwise
    if active then row.text:SetTextColor(1, 0.84, 0.50) else row.text:SetTextColor(0.85, 0.80, 0.70) end
end

-- page headers: a gold title over a bronze rule, like a section's in /fui
function flareui.StyleHeader(header, level)
    local font = _G[ns.Fonts.Get(level == 1 and "title" or "heading")]
    if font then header.label:SetFontObject(font) end
    header.rule = header:CreateTexture(nil, "ARTWORK")
    header.rule:SetColorTexture(BRONZE[1], BRONZE[2], BRONZE[3], 0.6)
    header.rule:SetHeight(1)
    header.rule:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 0, 0)
    header.rule:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", 0, 0)
end

-- an option row: bare on the section box, lit bronze under the pointer (as in /fui)
function flareui.RowPlate(parent)
    local row = CreateFrame("Frame", nil, parent)
    row:EnableMouse(true)
    -- as /fui: no plate at rest, only a gold wash under the pointer
    row.hover = row:CreateTexture(nil, "BACKGROUND", nil, 1)
    row.hover:SetAllPoints()
    row.hover:SetColorTexture(BRONZE_BAR[1], BRONZE_BAR[2], BRONZE_BAR[3], 0.26)
    row.hover:Hide()
    function row:SetHot(on) self.hover:SetShown(on) end
    return row
end

-- a section's box: a dark plate with a bronze edge
function flareui.Section(parent)
    return plate(parent, 0.18) or CreateFrame("Frame", nil, parent)
end

-- the page's icon in the header: round, with the ring, larger than the list's
function flareui.PageIcon(pageArea)
    local holder = CreateFrame("Frame", nil, pageArea)
    holder:SetSize(44, 44)
    holder:SetPoint("TOPLEFT", pageArea, "TOPLEFT", 8, -10)
    local _, _, setPath = pageIcon(holder, "Interface\\Icons\\INV_Misc_QuestionMark", nil, 44)
    local icon = {}
    function icon.SetIcon(path) setPath(path); holder:Show() end
    function icon.Hide() holder:Hide() end
    return icon
end

-- Blizzard's panel button as FlareUI draws it: its face is the dark dropdown-button art, the red template art
-- hidden; gold text, white under the pointer
local FACE = "common-dropdown-c-button"
function flareui.SkinButton(button)
    for _, region in ipairs({ button:GetRegions() }) do
        if region.IsObjectType and region:IsObjectType("Texture") then region:SetAlpha(0) end
    end
    if type(button.NineSlice) == "table" then button.NineSlice:Hide() end
    button:SetHighlightTexture(button:CreateTexture())
    local face = button:CreateTexture(nil, "BACKGROUND", nil, 2)
    face:SetPoint("TOPLEFT", -7, 7)
    face:SetPoint("BOTTOMRIGHT", 7, -7)
    local function paint(self)
        local suffix = ""
        if not self:IsEnabled() then suffix = "-disabled"
        elseif self.isDown and self.isOver then suffix = "-pressedhover-1"
        elseif self.isDown then suffix = "-pressed-1"
        elseif self.isOver then suffix = "-hover-1" end
        local atlas = ns.Atlas.Exists(FACE .. suffix) and (FACE .. suffix)
        if atlas then face:SetAtlas(atlas) else face:SetColorTexture(0.12, 0.09, 0.06, 1) end
    end
    button:HookScript("OnEnter", function(self) self.isOver = true; paint(self) end)
    button:HookScript("OnLeave", function(self) self.isOver = nil; paint(self) end)
    button:HookScript("OnMouseDown", function(self) if self:IsEnabled() then self.isDown = true; paint(self) end end)
    button:HookScript("OnMouseUp", function(self) self.isDown = nil; paint(self) end)
    button:HookScript("OnEnable", paint)
    button:HookScript("OnDisable", function(self) self.isDown, self.isOver = nil, nil; paint(self) end)
    paint(button)
    local gold, white, grey = _G[ns.Fonts.Get("heading")], _G[ns.Fonts.Get("body")], _G[ns.Fonts.Get("disabled")]
    if gold then button:SetNormalFontObject(gold) end
    if white then button:SetHighlightFontObject(white) end
    if grey then button:SetDisabledFontObject(grey) end
end

-- a dropdown's text in gold
function flareui.SkinDropdown(dropdown)
    if dropdown.Text and dropdown.Text.SetTextColor then dropdown.Text:SetTextColor(1, 0.82, 0) end
end

function flareui.Divider(pageArea)
    local divider = pageArea:CreateTexture(nil, "ARTWORK")
    divider:SetColorTexture(BRONZE[1], BRONZE[2], BRONZE[3], 0.6)
    divider:SetHeight(1)
    vanilla.PlaceDivider(divider, pageArea, -50)
    return divider
end

flareui.PlaceDivider = vanilla.PlaceDivider

-- Which look: FlareUI's when FlareUI is loaded and the player wants it (Core/Appearance.lua; the window is built
-- after login, so every addon is loaded by then), the vanilla one otherwise or when the FlareUI look cannot be
-- drawn.
function Themes.Pick()
    return ns.Appearance.UsesFlareUILook() and flareui or vanilla
end
