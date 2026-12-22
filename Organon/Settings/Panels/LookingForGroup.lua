-- Organon: the Looking for Group page. One opt-in switch per feature, all off until the player turns them on.
-- Each option's Info Panel shows a live preview of what it adds to Blizzard's Group Browser (Settings/Preview.lua),
-- drawn from the filters as they are set now.
local _, ns = ...
local L = ns.L
local P = ns.Preview

local GROUP_ROWS = {
    { "tankAvailable", L["Tank role available"] },
    { "healerAvailable", L["Healer role available"] },
    { "damageAvailable", L["Damage role available"] },
    { "hasTank", L["Has tank"] },
    { "hasHealer", L["Has healer"] },
    { "noBosses", L["No bosses defeated"] },
}
local PLAYER_ROLES = { { "tank", L["Tank"] }, { "healer", L["Healer"] }, { "damage", L["Damage"] } }
local PLAYSTYLE_NAMES = { L["Learning"], L["Relaxed"], L["Competitive"], L["Carry offered"] }

local function playstyleName()
    local id = ns.LFGFilters.GetPlaystyle()
    if not id then return L["All"] end
    return _G["GROUP_FINDER_GENERAL_PLAYSTYLE" .. id] or PLAYSTYLE_NAMES[id] or tostring(id)
end

-- the gear menu as it opens with the feature on: Blizzard's own entry, then ours
local gearPreview = P.New(function(canvas)
    return P.Menu(canvas, "gear", 4, { width = 220, rows = {
        { text = L["Show All Level Ranges"], kind = "check" },
        { kind = "divider" },
        { text = L["Playstyle"], kind = "submenu", value = playstyleName(), hot = true },
        { kind = "divider" },
        { text = L["Reset filters"], kind = "button" },
        { kind = "divider" },
        { text = L["Show Group filters"], kind = "check", checked = ns.db.lfg.showGroupBar == true },
        { text = L["Show Player filters"], kind = "check", checked = ns.db.lfg.showPlayerBar == true },
    } }) + 4
end)

-- the Groups header with its filter button, and the menu it opens
local groupPreview = P.New(function(canvas)
    local F = ns.LFGFilters
    local y = P.CategoryHeader(canvas, "groups", 4, L["Groups"], F.GroupCount())
    local rows = {}
    for _, row in ipairs(GROUP_ROWS) do
        rows[#rows + 1] = { text = row[2], kind = "check", checked = F.GetGroup(row[1]) }
    end
    rows[#rows + 1] = { kind = "divider" }
    rows[#rows + 1] = { text = L["Reset filters"], kind = "button" }
    return P.Menu(canvas, "groupmenu", y + 6, { title = L["Group Filters"], width = 210, rows = rows }) + 4
end)

local playerPreview = P.New(function(canvas)
    local F = ns.LFGFilters
    local y = P.CategoryHeader(canvas, "players", 4, L["Players"], F.PlayerCount())
    local rows = {}
    for _, row in ipairs(PLAYER_ROLES) do
        rows[#rows + 1] = { text = row[2], kind = "check", checked = F.GetPlayerRole(row[1]) }
    end
    rows[#rows + 1] = { kind = "divider" }
    rows[#rows + 1] = { text = L["Classes"], kind = "submenu",
        value = F.ClassesRestricted() and L["Some"] or L["All"] }
    rows[#rows + 1] = { kind = "divider" }
    rows[#rows + 1] = { text = L["Reset filters"], kind = "button" }
    return P.Menu(canvas, "playermenu", y + 6, { title = L["Player Filters"], width = 210, rows = rows }) + 4
end)

ns.SettingsUI.AddPage(L["Looking for Group"], function(content)
    local stack = ns.Widgets.Stack(content, { x = 8, y = -8 })
    local function gearOn() return ns.LFGGearMenu.IsEnabled() end
    stack:Section(L["Group Browser"])
    stack:Checkbox(L["Gear menu filters"], gearOn,
        function(value) ns.db.lfg.gearMenu = value end, true, {
            desc = L["Adds Organon's filters to the Group Browser's gear menu, under `Show All Level Ranges`:\n* Playstyle: only groups of one playstyle\n* Reset filters: clears every Organon filter\n* Show Group filters, Show Player filters: the filter buttons in the list's headers"],
            tip = L["The first time you open the gear menu after a reload, close it and open it once more."],
            default = L["Off"], reload = true, preview = gearPreview,
        })
    stack:Checkbox(L["Show Group filters"],
        function() return ns.db.lfg.showGroupBar == true end,
        function(value) ns.db.lfg.showGroupBar = value; ns.LFGGearMenu.UpdateBars() end, gearOn, {
            desc = L["A filter button in the list's `Groups` header. Each ticked filter narrows the list:\n* Role available: the group still has room for that role\n* Has tank, Has healer: the group already has one\n* No bosses defeated: a fresh run"],
            tip = L["The header shows how many filters are on. With every group hidden, the button waits at the top of the list."],
            default = L["Off"], needs = L["Gear menu filters"], preview = groupPreview,
        })
    stack:Checkbox(L["Show Player filters"],
        function() return ns.db.lfg.showPlayerBar == true end,
        function(value) ns.db.lfg.showPlayerBar = value; ns.LFGGearMenu.UpdateBars() end, gearOn, {
            desc = L["A filter button in the list's `Players` header:\n* Tank, Healer, Damage: only players who offer a ticked role\n* Classes: the classes to show (all by default)"],
            default = L["Off"], needs = L["Gear menu filters"], preview = playerPreview,
        })
end, L["Interface"], "Interface\\Icons\\INV_Misc_Eye_01", L["Filters for Blizzard's Group Browser."])
