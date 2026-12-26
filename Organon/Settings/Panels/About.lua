-- Organon: About, a card opened from the logo in the window's header (or /organon about): version, license, privacy.
-- It is not a page of the list: the list holds only things to set.
local _, ns = ...
local L = ns.L

local About = {}
ns.About = About

local card

local function content(page)
    local stack = ns.Widgets.Stack(page, { x = 8, y = -8 })

    stack:Section(L["Organon"])
    stack:Paragraph(L["Organon is a quiet set of corrections to the interface. Each begins with one small irritation, worked over until the fix looks like something the game always had. If it still looks added, it is not finished."])
    stack:Paragraph(L["It is built from Blizzard's own atlas and nothing else, so it asks for no attention. An instrument of intuition."])
    stack:Row(L["Version"], ns.version, { desc = L["The version of Organon you are running."] })
    stack:Row(L["Author"], ns.author)

    stack:Section(L["License"])
    stack:Paragraph(L["Organon is free software under the GNU General Public License, version 3 or later. You may use, share and change it under the terms of that license. It comes with no warranty."])
    stack:Paragraph(L["The full license text is the LICENSE file in Organon's folder."])
    stack:Paragraph(L["Organon uses Blizzard's own interface art, icons, fonts and sounds from the game client. The only artwork it bundles is its own logo (Media/logo.tga). It bundles no fonts. Its one bundled library is LibEditMode (Libs/LibEditMode, with its own license file)."])
    stack:Paragraph(L["With FlareUI loaded, the window imitates FlareUI's look. Organon only checks that FlareUI is loaded; it uses none of its files, fonts or libraries."])

    stack:Section(L["Privacy"])
    stack:Paragraph(L["Organon collects nothing. It has no analytics or tracking, sends no data anywhere and does not talk to other players' addons."])
    stack:Paragraph(L["Its settings are saved only in your own SavedVariables file on this computer (OrganonDB)."])
    stack:EndSection()
end

local function edge(parent, a, b, w, h)
    local line = parent:CreateTexture(nil, "BORDER")
    line:SetColorTexture(0.65, 0.49, 0.27, 1)
    line:SetPoint(a, parent, a)
    line:SetPoint(b, parent, b)
    if w then line:SetWidth(w) end
    if h then line:SetHeight(h) end
end

local function build()
    local window = ns.SettingsWindow.GetFrame()
    if not window then return end
    card = CreateFrame("Frame", "OrganonAboutCard", window)
    card:SetSize(560, 470)
    card:SetPoint("CENTER", window, "CENTER", 0, 0)
    card:SetFrameStrata("DIALOG")
    card:EnableMouse(true)
    card:Hide()
    local back = card:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(0.06, 0.05, 0.04, 0.98)
    edge(card, "TOPLEFT", "TOPRIGHT", nil, 2)
    edge(card, "BOTTOMLEFT", "BOTTOMRIGHT", nil, 2)
    edge(card, "TOPLEFT", "BOTTOMLEFT", 2, nil)
    edge(card, "TOPRIGHT", "BOTTOMRIGHT", 2, nil)
    local title = card:CreateFontString(nil, "ARTWORK", ns.Fonts.Get("pageTitle"))
    title:SetPoint("TOPLEFT", card, "TOPLEFT", 18, -14)
    title:SetText(L["About"])
    local close = CreateFrame("Button", nil, card, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", card, "TOPRIGHT", -4, -4)
    close:SetScript("OnClick", function() card:Hide() end)
    local holder = CreateFrame("Frame", nil, card)
    holder:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -52)
    holder:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -12, 12)
    local _, page = ns.Widgets.Scroll(holder)
    local ok, err = pcall(content, page)
    if not ok then geterrorhandler()(err) end
    if page.stack then page.stack:Refresh() end
    if page.Remeasure then page:Remeasure() end
    if UISpecialFrames then table.insert(UISpecialFrames, "OrganonAboutCard") end
end

function About.Show()
    ns.SettingsWindow.Show()
    if not card then build() end
    if card then card:Show() end
end

function About.Toggle()
    if card and card:IsShown() then card:Hide() else About.Show() end
end

function About.GetFrame() return card end
