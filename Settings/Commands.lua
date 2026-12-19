local _, ns = ...
local L = ns.L

--------------------------------------------------
-- /organon
-- Organon's settings, until it has a panel of its own. Each option names its saved key, so it maps
-- onto a FlareUI settings row (S:Row in Settings/Pages) when the feature moves upstream.
--   /organon                 lists the options and whether each is on
--   /organon <option>        switches one on or off
--------------------------------------------------
ns.OPTIONS = {
    { key = "mounted", module = "CooldownManagerHide", section = "cooldownmanager", field = "hideMounted",
      label = L["Hide While Mounted"], desc = L["Hides the Cooldown Manager while you ride, fly or travel in a travel form."] },
    { key = "outofcombat", module = "CooldownManagerHide", section = "cooldownmanager", field = "hideOutOfCombat",
      label = L["Hide Out of Combat"], desc = L["Shows the Cooldown Manager only while you're in a fight."] },
}

local function OptionValue(option)
    local section = ns.db and ns.db.profile[option.section]
    return section and section[option.field] and true or false
end

local function List()
    ns.Print(L["Options (FlareUI "] .. ns.FlareUIVersion() .. ")")
    for _, option in ipairs(ns.OPTIONS) do
        local on = OptionValue(option)
        DEFAULT_CHAT_FRAME:AddMessage(("  |cffffd100%s|r %s: %s"):format(option.key,
            on and "|cff40ff40" .. L["On"] .. "|r" or "|cff808080" .. L["Off"] .. "|r", option.label))
        DEFAULT_CHAT_FRAME:AddMessage("    " .. option.desc)
    end
end

function ns.Toggle(key)
    for _, option in ipairs(ns.OPTIONS) do
        if option.key == key then
            local section = ns.db.profile[option.section]
            section[option.field] = not section[option.field]
            local module = ns.modules[option.module]
            if module then
                if module.Init and not module.frame then module:Init() end
                if module.Refresh then module:Refresh() end
            end
            ns.Print(option.label .. ": " .. (section[option.field] and L["On"] or L["Off"]))
            return true
        end
    end
    return false
end

SLASH_ORGANON1 = "/organon"
SlashCmdList.ORGANON = function(msg)
    local key = (msg or ""):lower():match("^%s*(%S*)")
    if key == "" then return List() end
    if not ns.Toggle(key) then
        ns.Print(L["No option called "] .. key .. ". " .. L["Type /organon for the list."])
    end
end
