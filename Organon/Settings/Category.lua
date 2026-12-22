-- Organon: the settings registry. Features add pages to Organon's own movable window
-- (Settings/Window.lua) with ns.SettingsUI.AddPage; Blizzard's Settings window cannot be moved, so it
-- only gets one small launcher page with a button that opens ours.
--
--   ns.SettingsUI.AddPage(L["About"], function(content) ... end)            under the "Organon" header
--   ns.SettingsUI.AddPage(L["Chat"], build, L["Extensions"], iconPath)       under a header of its own, with an icon
--   ns.SettingsUI.AddPage(L["Chat"], build, nil, iconPath, L["What this page is for."])   with a description
--
-- build(content) runs once, the first time the page opens, with a frame the size of the page area.
local _, ns = ...
local L = ns.L

local SettingsUI = {}
ns.SettingsUI = SettingsUI

local pages = {}    -- in registration order: { name, build, section }

-- icon (optional): a texture path shown beside the page in the list and in the FlareUI look's page header.
-- description (optional): one or two lines under the page title.
function SettingsUI.AddPage(name, build, section, icon, description)
    table.insert(pages, { name = name, build = build, section = section, icon = icon, description = description })
end

function SettingsUI.GetPages()
    return pages
end

function SettingsUI.Open(name)
    ns.SettingsWindow.Show(name)
end

-- Launcher page inside Blizzard's Settings: a title and one button.
local function buildLauncher(frame)
    local title = ns.Skin.CreateLabel(frame, "title", L["Organon"])
    title:SetPoint("TOPLEFT", 16, -16)
    local text = ns.Skin.CreateLabel(frame, "body", L["Organon settings open in their own window, which you can move."])
    text:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -14)
    local button = ns.Skin.CreateButton(frame, L["Open Organon settings"], 200, 28)
    button:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -18)
    button:SetScript("OnClick", function() ns.SettingsWindow.Show() end)
end

function SettingsUI.RegisterLauncher()
    if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
    local canvas = CreateFrame("Frame")
    canvas.name = L["Organon"]
    canvas:Hide()
    local built = false
    canvas:SetScript("OnShow", function(self)
        if not built then
            built = true
            buildLauncher(self)
        end
    end)
    canvas.OnCommit, canvas.OnDefault, canvas.OnRefresh = function() end, function() end, function() end
    Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(canvas, L["Organon"]))
end
