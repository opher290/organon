-- Organon: the Player Filters button in Blizzard's "Players" header (see HeaderButton.lua).
-- Roles a player offers, and a Classes list (Select all / Unselect all / Reset) in the gear menu's look.
-- Shown when OrganonDB.lfg.showPlayerBar is on (and the gear menu feature is enabled).
local _, ns = ...
local L = ns.L

local ROLES = {
    { "tank", L["Tank"] },
    { "healer", L["Healer"] },
    { "damage", L["Damage"] },
}

local function className(class)
    local names = _G.LOCALIZED_CLASS_NAMES_MALE
    local name = names and names[class]
    if name then return name end
    return class:sub(1, 1) .. class:sub(2):lower()
end

ns.LFGPlayerBar = ns.LFGHeaderButton.Create({
    name = "OrganonLFGPlayerFilterButton",
    headerText = L["Players"],
    title = L["Player Filters"],
    fallbackX = -62,
    isOn = function() return ns.LFGGearMenu.IsEnabled() and ns.db.lfg.showPlayerBar == true end,
    count = function() return ns.LFGFilters.PlayerCount() end,
    buildMenu = function(root)
        local F = ns.LFGFilters
        for _, row in ipairs(ROLES) do
            local key = row[1]
            root:CreateCheckbox(row[2],
                function() return F.GetPlayerRole(key) end,
                function()
                    F.SetPlayerRole(key, not F.GetPlayerRole(key))
                    return MenuResponse and MenuResponse.Refresh
                end)
        end
        root:CreateDivider()
        local classes = root:CreateButton(L["Classes"])
        classes:CreateButton(L["Select all"], function() F.SetAllClasses(true); return MenuResponse and MenuResponse.Refresh end)
        classes:CreateButton(L["Unselect all"], function() F.SetAllClasses(false); return MenuResponse and MenuResponse.Refresh end)
        classes:CreateDivider()
        for _, class in ipairs(F.CLASSES) do
            classes:CreateCheckbox(className(class),
                function() return F.ClassEnabled(class) end,
                function()
                    F.SetClass(class, not F.ClassEnabled(class))
                    return MenuResponse and MenuResponse.Refresh
                end)
        end
        classes:CreateDivider()
        classes:CreateButton(L["Reset"] , function() F.SetAllClasses(true) end)
        root:CreateDivider()
        root:CreateButton(L["Reset filters"], function() F.Reset() end)
    end,
})
