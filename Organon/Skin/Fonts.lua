-- Organon: Blizzard font objects, and in the FlareUI look Blizzard's own font file at FlareUI's sizes. No other fonts.
local _, ns = ...

local Fonts = {
    title      = "GameFontNormalLarge",
    heading    = "GameFontNormal",            -- gold
    body       = "GameFontHighlight",         -- white
    small      = "GameFontHighlightSmall",
    disabled   = "GameFontDisable",
    navHeader  = "GameFontHighlightMedium",
    pageTitle  = "GameFontHighlightHuge",
    section    = "GameFontHighlightLarge",    -- section header, white like Blizzard's settings
    subsection = "GameFontHighlight",
    navActive  = "GameFontNormalMed3",        -- the open page in the FlareUI look
    navRow     = "GameFontHighlightMedium",
    pageTitleGold = "GameFontNormalHuge",
}
ns.Fonts = Fonts

-- The FlareUI look's text sizes, as /fui sets them: 13 body, 12 small, 11 group labels, 17 section titles, 22
-- page titles, all in the game's own Friz Quadrata face (Fonts\\FRIZQT__.TTF) with Blizzard's 1px shadow. The font
-- objects are Organon's own (named OrganonFont...), never copies of FlareUI's or Blizzard's, so nothing else changes.
local FACE = "Fonts\\FRIZQT__.TTF"
local GOLD, TITLE, WHITE, GREY, MUTED = { 1, 0.82, 0 }, { 1, 0.82, 0 }, { 1, 1, 1 }, { 0.5, 0.5, 0.5 }, { 0.64, 0.6, 0.54 }
local function makeFont(name, size, color)
    local font = _G[name]
    if not font and CreateFont then font = CreateFont(name) end
    if not font then return nil end
    font:SetFont(FACE, size, "")
    font:SetTextColor(color[1], color[2], color[3])
    font:SetShadowColor(0, 0, 0, 1)
    font:SetShadowOffset(1, -1)
    return name
end

function Fonts.UseFlareUI()
    local body = makeFont("OrganonFontBody", 13, WHITE)
    if not body then return end
    Fonts.body, Fonts.subsection, Fonts.navRow, Fonts.navActive = body, body, body, body
    Fonts.heading = makeFont("OrganonFontGold", 13, GOLD)
    Fonts.disabled = makeFont("OrganonFontGrey", 13, GREY)
    Fonts.small = makeFont("OrganonFontSmall", 12, WHITE)
    Fonts.navHeader = makeFont("OrganonFontMuted", 11, MUTED)
    Fonts.title = makeFont("OrganonFontLarge", 17, TITLE)
    Fonts.section = Fonts.title
    Fonts.pageTitle = makeFont("OrganonFontHuge", 22, TITLE)
    Fonts.pageTitleGold = Fonts.pageTitle
end

function Fonts.Get(role)
    local name = Fonts[role] or Fonts.body
    return _G[name] and name or "GameFontNormal"
end
