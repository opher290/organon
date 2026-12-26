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
    } }) + 4
end)

-- the Filter button in the band under the dropdowns, and the menu it opens (Groups, Players, Playstyle)
local inlinePreview = P.New(function(canvas)
    local F = ns.LFGFilters
    local w, h = 118, 22
    local x = canvas.width - w - 8
    canvas:Fill("inline.btn", x, 4, w, h, 0.10, 0.07, 0.04, 1)
    canvas:Outline("inline.btnedge", x, 4, w, h, 0.55, 0.40, 0.20, 1)
    local count = F.Count()
    canvas:Text("inline.label", L["Filter"], x + 12, 9, "heading", { 1, 0.82, 0 })
    if count > 0 then canvas:Text("inline.x", "x", x + w - 6, 0, "small", { 0.9, 0.15, 0.1 }, "RIGHT") end
    canvas:Text("inline.arrow", ">", x + w - 14, 9, "small", { 0.85, 0.55, 0.16 }, "RIGHT")
    return P.Menu(canvas, "inline.menu", 32, { width = 200, rows = {
        { text = L["Groups"], kind = "submenu", value = F.GroupCount() > 0 and tostring(F.GroupCount()) or nil },
        { text = L["Players"], kind = "submenu", value = F.PlayerCount() > 0 and tostring(F.PlayerCount()) or nil, hot = true },
        { text = L["Playstyle"], kind = "submenu", value = playstyleName() },
        { kind = "divider" },
        { text = L["Reset filters"], kind = "button" },
    } }) + 4
end)

-- the Create Listing Playstyle dropdown with the added "Remember my choice" checkbox
local memoryPreview = P.New(function(canvas)
    return P.Menu(canvas, "memory", 4, { width = 200, rows = {
        { text = L["Learning"], kind = "radio" },
        { text = L["Relaxed"], kind = "radio", checked = true },
        { text = L["Competitive"], kind = "radio" },
        { text = L["Carry offered"], kind = "radio" },
        { kind = "divider" },
        { text = L["Remember my choice"], kind = "check", checked = ns.db.lfg.rememberPlaystyle == true, hot = true },
    } }) + 4
end)

ns.SettingsUI.AddPage(L["Looking for Group"], function(content)
    local stack = ns.Widgets.Stack(content, { x = 8, y = -8 })
    local function gearOn() return ns.LFGGearMenu.IsEnabled() end
    stack:Section(L["Group Browser"])
    stack:Checkbox(L["Gear menu filters"], gearOn,
        function(value) ns.db.lfg.gearMenu = value end, true, {
            desc = L["Adds Organon's filters to the Group Browser's gear menu, under `Show All Level Ranges`:\n* Playstyle: only groups of one playstyle\n* Reset filters: clears every Organon filter"],
            tip = L["The first time you open the gear menu after a reload, close it and open it once more."],
            default = L["Off"], reload = true, preview = gearPreview, half = true,
        })
    stack:Checkbox(L["Inline Filter"],
        function() return ns.db.lfg.inlineFilter == true end,
        function(value) ns.db.lfg.inlineFilter = value; ns.LFGInlineFilter.Update() end, true, {
            desc = L["A Filter button in the toolbar beside the Activity dropdown (which gets a little shorter), and the refresh button moves in beside the gear. Its menu:\n* Groups: role available, has tank, has healer, no bosses defeated\n* Players: Tank, Healer, Damage, and the Classes to show\n* Playstyle: only groups of one playstyle"],
            tip = L["The button shows how many filters are on. Filters apply to Blizzard's own list, so nothing is listed twice."],
            default = L["Off"], reload = true, preview = inlinePreview, half = true,
        })
    stack:Section(L["Create Listing"])
    stack:Checkbox(L["Remember playstyle"],
        function() return ns.db.lfg.playstyleMemory == true end,
        function(value) ns.db.lfg.playstyleMemory = value; ns.LFGPlaystyleMemory.Start() end, true, {
            desc = L["Adds a `Remember my choice` checkbox to the bottom of the Playstyle dropdown on the Create Listing tab. While it is ticked, the playstyle you pick is saved and picked again for you on every new listing."],
            tip = L["You can still change it any time. Untick the box to stop remembering."],
            default = L["Off"], reload = true, preview = memoryPreview,
        })
end, L["Interface"], "Interface\\Icons\\INV_Misc_Eye_01", L["Filters for Blizzard's Group Browser."])
