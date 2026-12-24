-- Organon: the About page: version, license and privacy.
local _, ns = ...
local L = ns.L

ns.SettingsUI.AddPage(L["About"], function(content)
    local stack = ns.Widgets.Stack(content, { x = 8, y = -8 })

    stack:Section(L["Organon"])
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
end, nil, "Interface\\AddOns\\Organon\\Media\\logo.tga", L["Version, license and privacy information."])
