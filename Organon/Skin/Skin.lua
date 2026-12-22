-- Organon: the one place that decides how Organon frames look. We inherit Blizzard templates instead of
-- drawing our own; each list is tried in order and a plain frame is the last resort.
local _, ns = ...

local Skin = {}
ns.Skin = Skin

local TEMPLATES = {
    panel = { "SettingsFrameTemplate", "ButtonFrameTemplate", "BasicFrameTemplateWithInset" },
}

-- Returns the frame and the template that worked (nil for the plain fallback).
function Skin.CreateFrame(kind, name, parent)
    for _, template in ipairs(TEMPLATES[kind] or {}) do
        local ok, frame = pcall(CreateFrame, "Frame", name, parent or UIParent, template)
        if ok and type(frame) == "table" then return frame, template end
    end
    return CreateFrame("Frame", name, parent or UIParent), nil
end

function Skin.CreateButton(parent, text, width, height)
    local ok, button = pcall(CreateFrame, "Button", nil, parent, "UIPanelButtonTemplate")
    if not ok or type(button) ~= "table" then
        button = CreateFrame("Button", nil, parent)
        button.Text = button:CreateFontString(nil, "OVERLAY", ns.Fonts.Get("body"))
        button.Text:SetPoint("CENTER")
    end
    button:SetSize(width or 120, height or 22)
    if button.SetText then button:SetText(text) elseif button.Text then button.Text:SetText(text) end
    return button
end

function Skin.CreateLabel(parent, role, text)
    local label = parent:CreateFontString(nil, "ARTWORK", ns.Fonts.Get(role))
    label:SetText(text or "")
    label:SetJustifyH("LEFT")
    return label
end
