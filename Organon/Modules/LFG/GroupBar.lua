-- Organon: the Group Filters button in Blizzard's "Groups" header (see HeaderButton.lua).
-- Shown when OrganonDB.lfg.showGroupBar is on (and the gear menu feature is enabled).
local _, ns = ...
local L = ns.L

local ROWS = {
    { "tankAvailable", L["Tank role available"] },
    { "healerAvailable", L["Healer role available"] },
    { "damageAvailable", L["Damage role available"] },
    { "hasTank", L["Has tank"] },
    { "hasHealer", L["Has healer"] },
    { "noBosses", L["No bosses defeated"] },
}

ns.LFGGroupBar = ns.LFGHeaderButton.Create({
    name = "OrganonLFGGroupFilterButton",
    headerText = L["Groups"],
    title = L["Group Filters"],
    fallbackX = -34,
    isOn = function() return ns.LFGGearMenu.IsEnabled() and ns.db.lfg.showGroupBar == true end,
    count = function() return ns.LFGFilters.GroupCount() end,
    buildMenu = function(root)
        for _, row in ipairs(ROWS) do
            local key = row[1]
            root:CreateCheckbox(row[2],
                function() return ns.LFGFilters.GetGroup(key) end,
                function()
                    ns.LFGFilters.SetGroup(key, not ns.LFGFilters.GetGroup(key))
                    return MenuResponse and MenuResponse.Refresh
                end)
        end
        root:CreateDivider()
        root:CreateButton(L["Reset filters"], function() ns.LFGFilters.Reset() end)
    end,
})
