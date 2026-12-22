-- Organon: the Appearance page: which look Organon's window takes.
local _, ns = ...
local L = ns.L

-- The Info Panel's live preview: the same open page row drawn in each look, so the choice can be seen before it
-- is made. Built once, the first time the pointer is over the option.
local function lookPreview(host)
    local frame = CreateFrame("Frame", nil, host)
    frame:SetAllPoints(host)
    local looks = {
        { theme = ns.Themes.vanilla, label = L["Blizzard look"] },
        { theme = ns.Themes.flareui, label = L["FlareUI look"] },
    }
    for index, look in ipairs(looks) do
        local label = ns.Skin.CreateLabel(frame, "small", look.label)
        label:SetPoint("TOPLEFT", frame, "TOPLEFT", 6, -6 - (index - 1) * 56)
        local row = look.theme.Row(frame, L["About"], "Interface\\Icons\\INV_Misc_Note_01")
        row:SetSize(200, look.theme.layout.rowHeight or 20)
        row:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -6)
        look.theme.SetRowState(row, true)
    end
    return frame
end

ns.SettingsUI.AddPage(L["Appearance"], function(content)
    local stack = ns.Widgets.Stack(content, { x = 8, y = -8 })
    local available = ns.Appearance.FlareUIAvailable()

    stack:Section(L["Look"])
    stack:Checkbox(L["FlareUI Look"], ns.Appearance.GetFlareUILook, ns.Appearance.SetFlareUILook, available, {
        desc = L["Draws Organon's windows in FlareUI's style when FlareUI is loaded. Off, or without FlareUI, they look like Blizzard's own Settings."],
        tip = available and L["A change takes effect after /reload."] or L["FlareUI is not loaded, so the Blizzard look is used."],
        preview = lookPreview, previewHeight = 124, reload = true, default = L["On"],
    })
end, nil, "Interface\\Icons\\INV_Misc_Gear_01", L["How Organon's own windows look."])
