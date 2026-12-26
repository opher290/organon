-- Organon: the settings window, laid out like FlareUI's /fui and Blizzard's own Settings: a page list on the
-- left, the page in the middle (its icon, title and description on top, then its sections) and an Info Panel
-- on the right that explains the option under the pointer, with a live preview where the option has one.
-- Pages register with ns.SettingsUI.AddPage (Category.lua); a page's build(content) runs once, the first
-- time it opens. The look (frame, list, plates, buttons) comes from the theme (Skin/Themes.lua).
--
-- Blizzard's own Settings window cannot be dragged, so Organon opens this one instead. Esc > Options >
-- AddOns > Organon keeps a launcher button for it.
-- Template and atlas names are unverified on the Forever 16001 client; each has a plain fallback.
local _, ns = ...
local L = ns.L

local Window = {}
ns.SettingsWindow = Window

local WIDTH, HEIGHT = 1180, 724   -- a theme may set its own (layout.width, layout.height)
local NAV_WIDTH = 199
local ROW = 20           -- a list row, unless the theme sets its own
local FRAME_NAME = "OrganonSettingsFrame"
local DEFAULT_SECTION = "Organon"      -- the header of pages that name no section
local INFO_GAP = 16

local frame, nav, pageArea, infoArea, theme
local pageTitle, pageDesc, pageDivider, pageIcon
local reloadBar, reloadNeeded
local infoTitle, infoMeta, infoBody, infoTip, infoPreview, infoPicture, infoTipLine
local sections          -- built once: { { header, nodes = { node } } }
local byKey = {}
local selected          -- name of the open page
local pageFrames = {}   -- name -> { holder, content, built }
local previews = {}     -- preview function -> its frame (built once)

local function isTable(value) return type(value) == "table" end

local function savePosition()
    local point, _, relPoint, x, y = frame:GetPoint()
    if point then ns.db.window = { point = point, relPoint = relPoint, x = x, y = y } end
end

local function restorePosition()
    local pos = ns.db.window
    frame:ClearAllPoints()
    if pos and pos.point then
        frame:SetPoint(pos.point, UIParent, pos.relPoint or pos.point, pos.x or 0, pos.y or 0)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
end

local function makeMovable(target)
    target:EnableMouse(true)
    target:RegisterForDrag("LeftButton")
    target:SetScript("OnDragStart", function() frame:StartMoving() end)
    target:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        savePosition()
    end)
end

-- The Info Panel ---------------------------------------------------------------------------
-- Laid out as /fui's right column: a preview (or, when the option has none, the hub emblem) on top, then the
-- option's name in gold, a short grey meta line (its default, "Needs a reload", what it needs), the description
-- and, under a thin bronze line, a tip.
-- info = { title, desc, tip, default, reload, needs, isDisabled(), preview }. preview is either
--   ns.Preview.New(draw)            a live preview, redrawn each time (Settings/Preview.lua), or
--   function(host) -> frame         a fixed one built once (with previewHeight).
-- Texts may use `name` (shown in gold) and "* Name: what it does" lists (the name in gold), as /fui's do.
local DEFAULT_TITLE = "Info Panel"
local DEFAULT_TEXT = "Point at any option to see what it does."

local HUB_ICON = "Interface\\AddOns\\Organon\\Media\\logo.tga"
local GOLD_CODE = "|cffffd100"
local sticky            -- the last option with a preview on this page: it stays up after the pointer leaves

-- the picture at the top of the Info Panel while an option has no preview of its own: the hub emblem in a round bronze
-- ring, as /fui shows its logo there
local function buildPicture(size)
    local holder = CreateFrame("Frame", nil, infoArea)
    holder:SetPoint("TOP", infoArea, "TOP", 0, 0)
    holder:SetSize(size, size)
    ns.Themes.RoundIcon(holder, HUB_ICON, nil, size)      -- cropped to a circle inside Blizzard's ring
    return holder
end

function Window.Format(text)
    if not text then return text end
    text = text:gsub("`([^`]+)`", GOLD_CODE .. "%1|r")
    text = ("\n" .. text):gsub("\n%* ([^:\n|]+):", "\n* " .. GOLD_CODE .. "%1|r:"):sub(2)
    return text
end

local function metaLine(info)
    local parts = {}
    if info.default then parts[#parts + 1] = string.format(L["Default: %s"], info.default) end
    if info.reload then parts[#parts + 1] = L["Needs a reload"] end
    local text = table.concat(parts, ". ")
    if info.needs then
        local need = string.format(L["Needs %s on"], info.needs)
        if info.isDisabled and info.isDisabled() then need = "|cffff9933" .. need .. "|r" end
        text = text ~= "" and (text .. ". " .. need) or need
    end
    return text ~= "" and text or nil
end

local function buildInfoPanel()
    local width = theme.layout.infoWidth or 250
    infoPicture = buildPicture(width)
    infoPreview = CreateFrame("Frame", nil, infoArea)
    infoPreview:SetPoint("TOPLEFT", infoArea, "TOPLEFT", 0, 0)
    infoPreview:SetPoint("TOPRIGHT", infoArea, "TOPRIGHT", 0, 0)
    infoPreview:SetHeight(1)
    infoPreview:Hide()
    infoTitle = ns.Skin.CreateLabel(infoArea, "title", L[DEFAULT_TITLE])
    infoMeta = ns.Skin.CreateLabel(infoArea, "small", "")
    infoMeta:SetWordWrap(true)
    infoMeta:SetJustifyV("TOP")
    infoMeta:SetTextColor(0.56, 0.53, 0.46)
    infoBody = ns.Skin.CreateLabel(infoArea, "body", L[DEFAULT_TEXT])
    infoBody:SetWordWrap(true)
    infoBody:SetJustifyV("TOP")
    infoBody:SetSpacing(3)
    infoBody:SetTextColor(0.85, 0.85, 0.85)
    infoTipLine = infoArea:CreateTexture(nil, "ARTWORK")      -- a thin bronze line over the tip
    infoTipLine:SetHeight(1)
    infoTipLine:SetColorTexture(0.65, 0.49, 0.27, 0.45)
    infoTip = ns.Skin.CreateLabel(infoArea, "small", "")
    infoTip:SetWordWrap(true)
    infoTip:SetJustifyV("TOP")
    infoTip:SetSpacing(2)
    infoTip:SetTextColor(0.81, 0.75, 0.63)
end

-- the preview's frame and height: live previews redraw now, fixed ones are built once
local function showPreview(info)
    local p = info.preview
    if type(p) == "table" and p.Render then
        local shown, height = p:Render(infoPreview)
        previews[p] = shown
        return shown, height
    end
    local shown = previews[p]
    if not shown then
        shown = p(infoPreview)
        previews[p] = shown
    end
    return shown, info.previewHeight or 120
end

function Window.SetInfo(info)
    if not infoTitle then return end
    info = info or {}
    if info.preview then sticky = info end
    local shownPreview, height
    if info.preview then shownPreview, height = showPreview(info) end
    for _, other in pairs(previews) do
        if other ~= shownPreview and other.Hide then other:Hide() end
    end
    local top
    if shownPreview then
        infoPreview:SetHeight(height)
        infoPreview:Show()
        shownPreview:Show()
        infoPicture:Hide()
        top = infoPreview
    else
        infoPreview:SetHeight(1)
        infoPreview:Hide()
        infoPicture:Show()
        top = infoPicture
    end
    infoTitle:ClearAllPoints()
    infoTitle:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 2, -12)
    infoTitle:SetPoint("TOPRIGHT", top, "BOTTOMRIGHT", -2, -12)
    infoTitle:SetText(info.title or L[DEFAULT_TITLE])
    local meta = metaLine(info)
    infoMeta:ClearAllPoints()
    infoMeta:SetPoint("TOPLEFT", infoTitle, "BOTTOMLEFT", 0, -3)
    infoMeta:SetPoint("TOPRIGHT", infoTitle, "BOTTOMRIGHT", 0, -3)
    infoMeta:SetText(meta or "")
    infoMeta:SetShown(meta ~= nil)
    infoBody:ClearAllPoints()
    local above = meta and infoMeta or infoTitle
    infoBody:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, meta and -6 or -8)
    infoBody:SetPoint("TOPRIGHT", above, "BOTTOMRIGHT", 0, meta and -6 or -8)
    infoBody:SetText(Window.Format(info.desc) or (info.title and "" or L[DEFAULT_TEXT]))
    local hasTip = info.tip and info.tip ~= ""
    infoTipLine:ClearAllPoints()
    infoTipLine:SetPoint("TOPLEFT", infoBody, "BOTTOMLEFT", 0, -10)
    infoTipLine:SetPoint("TOPRIGHT", infoBody, "BOTTOMRIGHT", 0, -10)
    infoTipLine:SetShown(hasTip and true or false)
    infoTip:ClearAllPoints()
    infoTip:SetPoint("TOPLEFT", infoTipLine, "BOTTOMLEFT", 0, -6)
    infoTip:SetPoint("TOPRIGHT", infoTipLine, "BOTTOMRIGHT", 0, -6)
    infoTip:SetText(hasTip and (L["Tip:"] .. " " .. Window.Format(info.tip)) or "")
end

-- The pointer left an option: an option with a preview stays up (as in /fui); otherwise the resting text.
function Window.ClearInfo()
    Window.SetInfo(sticky)
end

-- a new page starts from the resting text
local function resetInfo()
    sticky = nil
    Window.SetInfo(nil)
end

-- The frame ----------------------------------------------------------------------------------
local function createFrame()
    theme = ns.Themes.Pick()
    frame = theme.CreateFrame(FRAME_NAME)
    if not frame then        -- the FlareUI look cannot be drawn here: the vanilla one
        theme = ns.Themes.vanilla
        frame = theme.CreateFrame(FRAME_NAME)
    end
    local layout = theme.layout
    frame:SetSize(layout.width or WIDTH, layout.height or HEIGHT)
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:Hide()

    makeMovable(frame)
    if isTable(frame.TitleContainer) then makeMovable(frame.TitleContainer) end
    if UISpecialFrames then table.insert(UISpecialFrames, FRAME_NAME) end   -- Esc closes it

    -- Left: the page list. Middle: the page. Right: the Info Panel.
    nav = CreateFrame("Frame", nil, frame)
    nav:SetFrameLevel((frame:GetFrameLevel() or 0) + 2)
    nav:SetPoint("TOPLEFT", frame, "TOPLEFT", layout.navLeft, layout.navTop)
    nav:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", layout.navLeft, layout.bottom)
    nav:SetWidth(layout.navWidth or NAV_WIDTH)

    infoArea = CreateFrame("Frame", nil, frame)
    infoArea:SetFrameLevel((frame:GetFrameLevel() or 0) + 2)
    infoArea:SetPoint("TOPRIGHT", frame, "TOPRIGHT", layout.pageRight, layout.navTop)
    infoArea:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", layout.pageRight, layout.bottom)
    infoArea:SetWidth(layout.infoWidth)

    pageArea = CreateFrame("Frame", nil, frame)
    pageArea:SetFrameLevel((frame:GetFrameLevel() or 0) + 2)
    pageArea:SetPoint("TOPLEFT", nav, "TOPRIGHT", layout.gap or INFO_GAP, 0)
    pageArea:SetPoint("BOTTOMRIGHT", infoArea, "BOTTOMLEFT", -(layout.gap or INFO_GAP), 0)
    if theme.Backing then theme.Backing(frame, nav, pageArea, infoArea) end

    -- Page header: icon (in looks that have one), title, description and a rule under them.
    if theme.PageIcon then pageIcon = theme.PageIcon(pageArea) end
    pageTitle = pageArea:CreateFontString(nil, "ARTWORK", ns.Fonts.Get(theme.pageTitleFont or "pageTitle"))
    pageDesc = pageArea:CreateFontString(nil, "ARTWORK", ns.Fonts.Get(theme.descFont or "body"))
    pageDesc:SetJustifyH("LEFT")
    pageDesc:SetJustifyV("TOP")
    pageDesc:SetWordWrap(true)
    local color = theme.descColor or { 0.8, 0.8, 0.8 }
    pageDesc:SetTextColor(color[1], color[2], color[3])
    pageDivider = theme.Divider(pageArea)
    buildInfoPanel()

    -- the FlareUI look opens About from its logo; the plain look has a small button instead
    if not frame.title and ns.About then
        local about = ns.Widgets.Button(frame, L["About"], 80, 22)
        about:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 22, 14)
        about:SetScript("OnClick", function() ns.About.Toggle() end)
    end

    -- Close button, bottom right, like SettingsPanel (the FlareUI look has the corner X alone).
    if not layout.noCloseButton then
        local ok, close = pcall(CreateFrame, "Button", nil, frame, "UIPanelButtonTemplate")
        if ok and isTable(close) then
            close:SetSize(96, 22)
            close:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -22, 14)
            close:SetText(CLOSE or L["Close"])
            close:SetScript("OnClick", function() frame:Hide() end)
        end
    end

    -- The reload bar hangs under the window, like /fui's: a red-washed strip with the note and a Reload Now button.
    -- It shows once an option that needs a reload has been changed, and stays until the interface reloads.
    reloadBar = CreateFrame("Frame", nil, frame)
    reloadBar:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 6, 6)
    reloadBar:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", -6, 6)
    reloadBar:SetHeight(44)
    reloadBar:SetFrameLevel((frame:GetFrameLevel() or 0) + 2)
    local back = reloadBar:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(0.08, 0.06, 0.04, 0.96)
    local alert = reloadBar:CreateTexture(nil, "BACKGROUND", nil, 2)
    alert:SetPoint("TOPLEFT", 2, -2)
    alert:SetPoint("BOTTOMRIGHT", -2, 2)
    alert:SetColorTexture(1, 1, 1)
    if CreateColor then
        alert:SetGradient("VERTICAL", CreateColor(0.32, 0.03, 0.02, 0.85), CreateColor(0.55, 0.07, 0.04, 0.85))
    else
        alert:SetColorTexture(0.45, 0.05, 0.03, 0.85)
    end
    for _, edge in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 2 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 2 },
                            { "TOPLEFT", "BOTTOMLEFT", 2, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 2, nil } }) do
        local line = reloadBar:CreateTexture(nil, "BORDER")
        line:SetPoint(edge[1], reloadBar, edge[1])
        line:SetPoint(edge[2], reloadBar, edge[2])
        if edge[3] then line:SetWidth(edge[3]) end
        if edge[4] then line:SetHeight(edge[4]) end
        line:SetColorTexture(0.65, 0.49, 0.27, 1)
    end
    local note = ns.Skin.CreateLabel(reloadBar, "body", L["Some changes need a reload to take effect."])
    note:SetPoint("LEFT", reloadBar, "LEFT", 18, 2)
    local reload = ns.Widgets.Button(reloadBar, L["Reload Now"], 130, 24)
    reload:SetPoint("RIGHT", reloadBar, "RIGHT", -18, 2)
    reload:SetScript("OnClick", function()
        ns.Sounds.Play("click")
        if InCombatLockdown and InCombatLockdown() then
            ns:Print(L["Reload after combat ends."])
        elseif ReloadUI then
            ReloadUI()
        end
    end)
    reloadBar:Hide()

    frame:SetScript("OnShow", function()
        ns.Sounds.Play("open")
        if reloadNeeded then reloadBar:Show() end
    end)
    frame:SetScript("OnHide", function() ns.Sounds.Play("close") end)
end

-- The list: sections in the order their first page registered, the default one first -----------
local function buildSections()
    sections, byKey = {}, {}
    local byHeader = {}
    local function sectionFor(header)
        if not byHeader[header] then
            byHeader[header] = { header = header, nodes = {} }
            table.insert(sections, byHeader[header])
        end
        return byHeader[header]
    end
    sectionFor(DEFAULT_SECTION)
    for _, page in ipairs(ns.SettingsUI.GetPages()) do
        local node = { name = page.name, build = page.build, icon = page.icon, description = page.description }
        byKey[page.name] = node
        table.insert(sectionFor(page.section or DEFAULT_SECTION).nodes, node)
    end
end

local headers = {}      -- pool of section headers
local function sectionHeader(index)
    headers[index] = headers[index] or theme.Header(nav)
    return headers[index]
end

local function createRow(node)
    local row = theme.Row(nav, node.name, node.icon)
    row:SetHeight(theme.layout.rowHeight or ROW)
    row:SetScript("OnClick", function()
        ns.Sounds.Play("click")
        Window.Select(node.name)
    end)
    node.row = row
    return row
end

-- Lay out the list: a header per section, a row per page under it.
function Window.RefreshNav()
    if not (frame and sections) then return end
    for _, node in pairs(byKey) do
        if node.row then node.row:Hide() end
    end
    for _, header in pairs(headers) do header:Hide() end
    local layout = theme.layout
    local rowHeight, rowGap = layout.rowHeight or ROW, layout.rowGap or 2
    local y, shown = -34, 0      -- the search box sits above the list
    for _, section in ipairs(sections) do
        if #section.nodes > 0 then
            shown = shown + 1
            -- some looks leave the first group without a header (the page's own title says enough)
            if not (theme.hideFirstHeader and shown == 1) then
                local header = sectionHeader(shown)
                header:ClearAllPoints()
                header:SetPoint("TOPLEFT", nav, "TOPLEFT", 0, y)
                header:SetPoint("TOPRIGHT", nav, "TOPRIGHT", -(layout.navInset or 24), y)
                header.text:SetText(section.header)
                header:Show()
                y = y - (layout.headerHeight or 36)
            end
            for _, node in ipairs(section.nodes) do
                local row = node.row or createRow(node)
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", nav, "TOPLEFT", 0, y)
                row:SetPoint("TOPRIGHT", nav, "TOPRIGHT", -(layout.navInset or 24), y)
                row:Show()
                theme.SetRowState(row, node.name == selected)
                y = y - rowHeight - rowGap
            end
            y = y - (layout.sectionGap or 14)
        end
    end
end

-- The window is built on first use. If that fails, say what failed (and keep saying it) instead of leaving a half-built window
-- that breaks on every later click.
local buildError
local buildSearch      -- defined with the search, further down
local function ensureBuilt()
    if frame then return end
    local ok, err = pcall(function()
        createFrame()
        buildSections()
        buildSearch()
        restorePosition()
    end)
    if not ok then
        buildError = tostring(err)
        if geterrorhandler then geterrorhandler()(err) end
        if frame and frame.Hide then frame:Hide() end
    end
end

local function createPage(node)
    -- holder: positioned and shown. content: the scroll child the page builds into.
    local holder = CreateFrame("Frame", nil, pageArea)
    holder:Hide()
    local _, content = ns.Widgets.Scroll(holder)
    local page = { holder = holder, content = content, built = false }
    pageFrames[node.name] = page
    return page
end

-- the header: icon, title, description, rule; returns how far down the page starts
local function layoutHeader(node, holder)
    local hasDesc = node.description ~= nil
    local hasIcon = pageIcon ~= nil and node.icon ~= nil
    local titleY = hasDesc and -12 or (hasIcon and -14 or -22)
    local dividerY = hasDesc and -84 or (hasIcon and -62 or -50)
    local titleX = hasIcon and 62 or 7
    if pageIcon then
        if hasIcon then pageIcon.SetIcon(node.icon) else pageIcon.Hide() end
    end
    pageTitle:ClearAllPoints()
    pageTitle:SetPoint("TOPLEFT", pageArea, "TOPLEFT", titleX, titleY)
    pageTitle:SetText(node.name)
    pageDesc:ClearAllPoints()
    if hasDesc then
        pageDesc:SetPoint("TOPLEFT", pageArea, "TOPLEFT", titleX, -40)
        pageDesc:SetPoint("TOPRIGHT", pageArea, "TOPRIGHT", -20, -42)
        pageDesc:SetText(node.description)
        pageDesc:Show()
    else
        pageDesc:SetText("")
        pageDesc:Hide()
    end
    theme.PlaceDivider(pageDivider, pageArea, dividerY)
    holder:ClearAllPoints()
    holder:SetPoint("TOPLEFT", pageArea, "TOPLEFT", 0, dividerY - 8)
    holder:SetPoint("BOTTOMRIGHT", pageArea, "BOTTOMRIGHT", 0, 0)
end

-- builds a page's rows once; "selected" names the page meanwhile (sections remember their fold under it)
function Window.BuildPage(node, page)
    if page.built then return end
    page.built = true
    local before = selected
    selected = node.name
    local ok, err = pcall(node.build, page.content)
    if not ok then geterrorhandler()(err) end
    -- a page that used a Stack closes its last open section box
    if page.content.stack then page.content.stack:EndSection() end
    selected = before
end

function Window.Select(name)
    ensureBuilt()
    local node = byKey[name]
    if not node then return end
    selected = node.name

    local page = pageFrames[node.name] or createPage(node)
    for other, otherPage in pairs(pageFrames) do
        if other ~= node.name then otherPage.holder:Hide() end
    end
    layoutHeader(node, page.holder)
    resetInfo()
    Window.BuildPage(node, page)
    page.holder:Show()
    if page.content.stack then page.content.stack:Refresh() end
    if page.content.Remeasure then page.content:Remeasure() end
    if page.content.Refresh then page.content:Refresh() end
    Window.RefreshNav()
end

function Window.Selected() return selected end

-- builds a page again (a section was folded or opened)
function Window.Rebuild(name)
    local page = pageFrames[name]
    if page then
        page.holder:Hide()
        pageFrames[name] = nil
        ns.Widgets.IndexForget(name)
    end
    Window.Select(name)
end

-- Search ---------------------------------------------------------------------------------------
-- Typing in the box above the page list shows every option whose title, text, tags, section or page holds the
-- words; clicking a result opens its page. Every page is built (hidden) the first time, so each option is known.
local searchBox, resultsFrame
local resultRows = {}
local ROW_H = 36

function Window.BuildAll()
    for _, section in ipairs(sections or {}) do
        for _, node in ipairs(section.nodes) do
            local page = pageFrames[node.name] or createPage(node)
            Window.BuildPage(node, page)
        end
    end
end

local function matches(entry, words)
    local hay = ((entry.title or "") .. " " .. (entry.desc or "") .. " " .. (entry.section or "") .. " " ..
        (entry.page or "") .. " " .. table.concat(entry.tags or {}, " ")):lower()
    for _, word in ipairs(words) do
        if not hay:find(word, 1, true) then return false end
    end
    return true
end

local function resultRow(i)
    if resultRows[i] then return resultRows[i] end
    local row = CreateFrame("Button", nil, resultsFrame)
    row:SetHeight(ROW_H)
    row:SetPoint("TOPLEFT", resultsFrame, "TOPLEFT", 8, -34 - (i - 1) * (ROW_H + 2))
    row:SetPoint("TOPRIGHT", resultsFrame, "TOPRIGHT", -8, -34 - (i - 1) * (ROW_H + 2))
    row.hover = row:CreateTexture(nil, "BACKGROUND")
    row.hover:SetAllPoints()
    row.hover:SetColorTexture(0.65, 0.49, 0.27, 0.26)
    row.hover:Hide()
    row.title = ns.Skin.CreateLabel(row, "heading", "")
    row.title:SetPoint("TOPLEFT", row, "TOPLEFT", 10, -4)
    row.path = ns.Skin.CreateLabel(row, "body", "")
    row.path:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 10, 4)
    row:SetScript("OnEnter", function() row.hover:Show() end)
    row:SetScript("OnLeave", function() row.hover:Hide() end)
    row:SetScript("OnClick", function()
        ns.Sounds.Play("click")
        if searchBox then searchBox:SetText("") end
        Window.Select(row.page)
    end)
    resultRows[i] = row
    return row
end

function Window.Search(text)
    if not (frame and resultsFrame) then return end
    text = (text or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then
        resultsFrame:Hide()
        if selected then Window.Select(selected) end
        return
    end
    Window.BuildAll()
    for _, page in pairs(pageFrames) do page.holder:Hide() end
    local words = {}
    for word in text:gmatch("%S+") do words[#words + 1] = word end
    local found = 0
    for _, entry in ipairs(ns.Widgets.index) do
        if matches(entry, words) and found < 40 then
            found = found + 1
            local row = resultRow(found)
            row.page = entry.page
            row.title:SetText(entry.title or "")
            row.path:SetText(entry.page .. (entry.section and (" > " .. entry.section) or ""))
            row:Show()
        end
    end
    for i = found + 1, #resultRows do resultRows[i]:Hide() end
    resultsFrame.heading:SetText(found > 0 and L["%d found for \"%s\""]:format(found, text) or L["Nothing found."])
    if pageIcon then pageIcon.Hide() end
    pageTitle:SetText(L["Search"])
    pageDesc:SetText("")
    resultsFrame:Show()
end

buildSearch = function()
    local layout = theme.layout
    resultsFrame = CreateFrame("Frame", nil, pageArea)
    resultsFrame:SetAllPoints(pageArea)
    resultsFrame:SetFrameLevel(pageArea:GetFrameLevel() + 5)
    resultsFrame.heading = ns.Skin.CreateLabel(resultsFrame, "body", "")
    resultsFrame.heading:SetPoint("TOPLEFT", resultsFrame, "TOPLEFT", 10, -90)
    resultsFrame:Hide()
    local ok, box = pcall(CreateFrame, "EditBox", nil, nav, "SearchBoxTemplate")
    if not (ok and type(box) == "table") then
        ok, box = pcall(CreateFrame, "EditBox", nil, nav, "InputBoxTemplate")
    end
    if not (ok and type(box) == "table") then return end
    box:SetSize((layout.navWidth or NAV_WIDTH) - (layout.navInset or 24) - 6, 22)
    box:SetPoint("TOPLEFT", nav, "TOPLEFT", 8, -4)
    box:SetAutoFocus(false)
    box:SetScript("OnTextChanged", function(self) Window.Search(self:GetText()) end)
    box:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    searchBox = box
end

function Window.Show(name)
    ensureBuilt()
    if buildError then
        ns:Print(L["The settings window could not be built:"], buildError)
        return
    end
    -- Close Blizzard's Settings window if the launcher button was used.
    if SettingsPanel and SettingsPanel:IsShown() and HideUIPanel then
        pcall(HideUIPanel, SettingsPanel)
    end
    frame:Show()
    local first = sections[1] and sections[1].nodes[1]
    Window.Select(name or selected or (first and first.name))
end

function Window.Toggle()
    ensureBuilt()
    if frame:IsShown() then frame:Hide() else Window.Show() end
end

-- An option that needs a reload calls this once it has changed.
function Window.NeedReload()
    reloadNeeded = true
    if reloadBar then reloadBar:Show() end
end

function Window.GetFrame() return frame end
function Window.GetTheme() return theme end
function Window.IsShown() return frame ~= nil and frame:IsShown() end

function Window.ResetPosition()
    ensureBuilt()
    ns.db.window = nil
    restorePosition()
end
