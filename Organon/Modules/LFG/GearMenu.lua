-- Organon: adds Playstyle and Reset filters to the gear menu of Blizzard's Group Browser
-- (LFGBrowseFrameOptionsButton), under "Show All Level Ranges". Off by default (OrganonDB.lfg.gearMenu).
--
-- Blizzard's own extension point is Menu.ModifyMenu(tag, callback): the menu system calls our callback with
-- the menu root every time it builds that menu, and nothing of Blizzard's is replaced. (An earlier version
-- wrapped the button's menu generator instead; that tainted the Group Browser's code and its list stopped
-- loading.) The gear menu's tag is not documented, so we read it from the menu the first time it opens and
-- keep it in OrganonDB.lfg.menuTag.
local _, ns = ...
local L = ns.L

local GearMenu = {}
ns.LFGGearMenu = GearMenu

local PLAYSTYLES = { 1, 2, 3, 4 }
local FALLBACK_PLAYSTYLE = { L["Learning"], L["Relaxed"], L["Competitive"], L["Carry offered"] }

local function playstyleName(id)
    return _G["GROUP_FINDER_GENERAL_PLAYSTYLE" .. id] or FALLBACK_PLAYSTYLE[id] or tostring(id)
end

function GearMenu.IsEnabled()
    return ns.db and ns.db.lfg and ns.db.lfg.gearMenu == true
end

-- Adds our entries to a menu root (Blizzard's rootDescription).
function GearMenu.Extend(root)
    local Filters = ns.LFGFilters
    root:CreateDivider()

    local style = root:CreateButton(L["Playstyle"])
    style:CreateRadio(L["All"], function() return Filters.GetPlaystyle() == nil end, function() Filters.SetPlaystyle(nil) end)
    for _, id in ipairs(PLAYSTYLES) do
        style:CreateRadio(playstyleName(id), function() return Filters.GetPlaystyle() == id end, function() Filters.SetPlaystyle(id) end)
    end

    root:CreateDivider()
    root:CreateButton(L["Reset filters"], function() Filters.Reset() end)
end

-- The filtering itself (the sort hook) runs when the gear menu feature or the Inline Filter button is on.
function GearMenu.FilterEnabled()
    return ns.db and ns.db.lfg and (ns.db.lfg.gearMenu == true or ns.db.lfg.inlineFilter == true)
end

GearMenu.PLAYSTYLES = PLAYSTYLES
GearMenu.PlaystyleName = playstyleName

local registered = {}

local function register(tag)
    if type(tag) ~= "string" or registered[tag] then return false end
    if not (Menu and Menu.ModifyMenu) then return false end
    registered[tag] = true
    Menu.ModifyMenu(tag, function(_, root)
        if not GearMenu.IsEnabled() then return end
        local ok, err = pcall(GearMenu.Extend, root)
        if not ok then geterrorhandler()(err) end
    end)
    return true
end
GearMenu.Register = register

local function readTag(button)
    if type(button.GetMenuDescription) ~= "function" then return nil end
    local ok, description = pcall(button.GetMenuDescription, button)
    if not ok or type(description) ~= "table" then return nil end
    return description.tag
end

-- Hooks are secure post-hooks: they run after Blizzard's code and cannot taint it.
function GearMenu.Hook(button)
    button = button or _G.LFGBrowseFrameOptionsButton
    if not button then return false end
    if button.organonGearMenu then return true end
    local saved = ns.db and ns.db.lfg and ns.db.lfg.menuTag
    if saved then register(saved) end
    local function learn(self)
        local tag = readTag(self)
        if tag and tag ~= ns.db.lfg.menuTag then
            ns.db.lfg.menuTag = tag
            register(tag)
        end
    end
    local hooked = false
    for _, name in ipairs({ "OpenMenu", "GenerateMenu", "ToggleMenu" }) do
        if type(button[name]) == "function" then
            hooksecurefunc(button, name, learn)
            hooked = true
        end
    end
    button.organonGearMenu = hooked
    return hooked
end

-- Playstyle: each search result carries generalPlaystyle. Blizzard sorts the result list right before it
-- builds the rows (LFGBrowseUtil_SortSearchResults), so a secure post-hook there can drop the groups that
-- do not match; the rows are then built from the trimmed list. Only a plain list of result ids is changed.
-- Does a group pass the ticked Group Filters? Roles still open come from the member counts when the game
-- gives them (TANK_REMAINING and so on); otherwise a five-player group needs 1 tank, 1 healer and 3 damage.
local FIVE_PLAYER_ROLES = { TANK = 1, HEALER = 1, DAMAGER = 3 }

local function roleOpen(counts, role, size)
    local remaining = counts[role .. "_REMAINING"]
    if type(remaining) == "number" then return remaining > 0 end
    if size == 5 then return (counts[role] or 0) < FIVE_PLAYER_ROLES[role] end
    return true
end

function GearMenu.GroupMatches(id, info)
    local F = ns.LFGFilters
    local counts = {}
    if C_LFGList.GetSearchResultMemberCounts then
        local ok, value = pcall(C_LFGList.GetSearchResultMemberCounts, id)
        if ok and type(value) == "table" then counts = value end
    end
    local size = 5
    if F.GetGroup("tankAvailable") and not roleOpen(counts, "TANK", size) then return false end
    if F.GetGroup("healerAvailable") and not roleOpen(counts, "HEALER", size) then return false end
    if F.GetGroup("damageAvailable") and not roleOpen(counts, "DAMAGER", size) then return false end
    if F.GetGroup("hasTank") and (counts.TANK or 0) < 1 then return false end
    if F.GetGroup("hasHealer") and (counts.HEALER or 0) < 1 then return false end
    if F.GetGroup("noBosses") and C_LFGList.GetSearchResultEncounterInfo then
        local ok, encounters = pcall(C_LFGList.GetSearchResultEncounterInfo, id)
        if ok and type(encounters) == "table" and #encounters > 0 then return false end
    end
    return true
end

-- Which result ids are Players (category 1) rather than Groups (category 2): Blizzard's list rows know. The ids
-- are learned from the list after it is built; ids not seen yet only get the playstyle filter (so nothing is
-- dropped by mistake before it is known), then the list is rebuilt once with everything known.
local categoryOf = {}
GearMenu.categoryOf = categoryOf
local needsLearn = false

local function learnCategories()
    GearMenu.learnCalls = (GearMenu.learnCalls or 0) + 1
    local frame = _G.LFGBrowseFrame
    local scroll = frame and frame.ScrollBox
    local provider = scroll and scroll.GetDataProvider and scroll:GetDataProvider()
    if not (provider and provider.Enumerate) then return end
    local learned = 0
    local ok, err = pcall(function()
        for _, node in provider:Enumerate(nil, nil, false) do
            local data = type(node) == "table" and (node.GetData and node:GetData() or node.data or node)
            if type(data) == "table" and data.resultID and data.category then
                if categoryOf[data.resultID] ~= data.category then learned = learned + 1 end
                categoryOf[data.resultID] = data.category
            end
        end
    end)
    GearMenu.learnError = (not ok) and tostring(err) or nil
    if not ok then geterrorhandler()(err) end
    -- Rebuild only when something new was learned. Rows the filters already hid never reach the list, so
    -- they can't be learned; without this check they asked for a rebuild every time, forever.
    if needsLearn then
        needsLearn = false
        if learned > 0 then C_Timer.After(0, GearMenu.Refresh) end
    end
end

local function offersRole(info, leader, key)
    local roles = leader.lfgRoles
    if type(roles) == "table" then
        local value = roles[key] or roles[key:upper()]
        if key == "damage" then value = value or roles.dps or roles.DPS or roles.DAMAGER end
        if key == "tank" then value = value or roles.TANK end
        if key == "healer" then value = value or roles.HEALER end
        if value then return true end
    end
    local assigned = leader.assignedRole
    return (key == "tank" and assigned == "TANK") or (key == "healer" and assigned == "HEALER") or (key == "damage" and assigned == "DAMAGER")
end

function GearMenu.PlayerMatches(id, info)
    local F = ns.LFGFilters
    if not C_LFGList.GetSearchResultLeaderInfo then return true end
    local ok, leader = pcall(C_LFGList.GetSearchResultLeaderInfo, id)
    if not ok or type(leader) ~= "table" then return true end
    if F.ClassesRestricted() and leader.classFilename and not F.ClassEnabled(leader.classFilename) then return false end
    local wantRoles = false
    local match = false
    for _, key in ipairs(F.PLAYER_ROLES) do
        if F.GetPlayerRole(key) then
            wantRoles = true
            if offersRole(info, leader, key) then match = true end
        end
    end
    if wantRoles and not match then return false end
    return true
end

function GearMenu.FilterResults(results)
    local F = ns.LFGFilters
    GearMenu.sortCalls = (GearMenu.sortCalls or 0) + 1
    if not GearMenu.FilterEnabled() or type(results) ~= "table" then return end
    GearMenu.lastTotal = #results
    local want = F.GetPlaystyle()
    local playerFilters = F.PlayerCount() > 0
    if want == nil and F.GroupCount() == 0 and not playerFilters then return end
    local kept = 0
    local count = #results
    for i = 1, count do
        local id = results[i]
        local ok, info = pcall(C_LFGList.GetSearchResultInfo, id)
        local keep = true
        if ok and type(info) == "table" then
            if want ~= nil and info.generalPlaystyle ~= want then keep = false end
            local category = categoryOf[id]
            if category == nil and (playerFilters or F.GroupCount() > 0) then needsLearn = true end
            if keep and category == 2 and F.GroupCount() > 0 then keep = GearMenu.GroupMatches(id, info) end
            if keep and category == 1 and playerFilters then keep = GearMenu.PlayerMatches(id, info) end
        end
        if keep then
            kept = kept + 1
            results[kept] = id
        end
    end
    for i = count, kept + 1, -1 do results[i] = nil end
    GearMenu.lastKept = kept
end

local sortHooked = false
function GearMenu.IsSortHooked() return sortHooked end
function GearMenu.HookResults()
    if sortHooked then return true end
    if type(_G.LFGBrowseUtil_SortSearchResults) ~= "function" then return false end
    hooksecurefunc("LFGBrowseUtil_SortSearchResults", GearMenu.FilterResults)
    local frame = _G.LFGBrowseFrame
    if frame and type(frame.UpdateResults) == "function" then hooksecurefunc(frame, "UpdateResults", learnCategories) end
    sortHooked = true
    return true
end

-- Rebuild the visible list from the current results, so a new pick shows without searching again.
function GearMenu.Refresh()
    local frame = _G.LFGBrowseFrame
    if GearMenu.FilterEnabled() and frame and frame:IsShown() and type(frame.UpdateResultList) == "function" then
        local ok, err = pcall(frame.UpdateResultList, frame)
        if not ok then geterrorhandler()(err) end
    end
end
ns.LFGFilters.OnChanged(function() GearMenu.Refresh() end)

-- Only touches Blizzard's frame when the feature is on. The Group Browser may load after us, so retry a few times.
function GearMenu.Start(attempt)
    if not GearMenu.FilterEnabled() then return end
    attempt = attempt or 1
    local hooked = (not GearMenu.IsEnabled()) or GearMenu.Hook()
    local sorted = GearMenu.HookResults()
    if hooked and sorted then return end
    if attempt < 10 then
        C_Timer.After(2, function() GearMenu.Start(attempt + 1) end)
    end
end

-- /organon lfg: what Organon found, for reporting a problem. Prints no personal data.
function ns.commands.lfg()
    local button = _G.LFGBrowseFrameOptionsButton
    ns:Print("LFGBrowseFrameOptionsButton:", button and "found" or "missing")
    if button then
        ns:Print("OpenMenu:", type(button.OpenMenu), "GenerateMenu:", type(button.GenerateMenu), "hooked:", tostring(button.organonGearMenu == true))
        ns:Print("menu tag:", tostring(ns.db.lfg.menuTag), "(learned the first time the gear menu opens)")
        ns:Print("GetMenuDescription:", type(button.GetMenuDescription))
    end
    ns:Print("Playstyle filter:", tostring(ns.LFGFilters.GetPlaystyle()))
    ns:Print("Menu.ModifyMenu:", type(Menu and Menu.ModifyMenu), "C_LFGList:", type(C_LFGList))
    if C_LFGList then
        local names = {}
        for key in pairs(C_LFGList) do table.insert(names, key) end
        table.sort(names)
        ns:Print("C_LFGList:", table.concat(names, ", "))
    end
end

-- /organon lfg result: the fields of the first search result, to find where playstyle and language live.
function ns.commands.result()
    if not (C_LFGList and C_LFGList.GetSearchResults) then ns:Print("no C_LFGList.GetSearchResults") return end
    local ok, count, results = pcall(C_LFGList.GetSearchResults)
    local id = ok and type(results) == "table" and results[1]
    if not id then ns:Print("no search results; open the Group Browser and search first") return end
    local okInfo, info = pcall(C_LFGList.GetSearchResultInfo, id)
    if not (okInfo and type(info) == "table") then ns:Print("GetSearchResultInfo gave nothing") return end
    local keys = {}
    for key, value in pairs(info) do
        if type(value) ~= "table" and key ~= "name" and key ~= "comment" and key ~= "leaderName" then
            table.insert(keys, key .. "=" .. tostring(value))
        end
    end
    table.sort(keys)
    ns:Print("first result:", table.concat(keys, ", "))
end

-- /organon browse: the Group Browser's functions and fields, to find where its list is built.
local function printNames(label, names)
    table.sort(names)
    local line = ""
    for _, name in ipairs(names) do
        if #line + #name > 230 then ns:Print(label, line); line = "" end
        line = line .. name .. " "
    end
    if line ~= "" then ns:Print(label, line) end
end

function ns.commands.browse()
    local globals = {}
    for key, value in pairs(_G) do
        if type(key) == "string" and type(value) == "function" and (key:find("^LFGBrowse") or key:find("^LFGList") or key:find("^LFGParent") or key:find("^LFGListing")) then
            table.insert(globals, key)
        end
    end
    printNames("global functions:", globals)
    for _, name in ipairs({ "LFGBrowseFrame", "LFGBrowseFrameScrollBox" }) do
        local frame = _G[name]
        if type(frame) == "table" then
            local fields = {}
            for key, value in pairs(frame) do
                if type(key) == "string" then table.insert(fields, key .. (type(value) == "function" and "()" or ("=" .. type(value)))) end
            end
            printNames(name .. ":", fields)
        else
            ns:Print(name, "missing")
        end
    end
end

-- /organon members: the member counts and encounter info of the first search result.
function ns.commands.members()
    if not (C_LFGList and C_LFGList.GetSearchResults) then return end
    local ok, count, results = pcall(C_LFGList.GetSearchResults)
    local id = ok and type(results) == "table" and results[1]
    if not id then ns:Print("no search results; open the Group Browser and search first") return end
    for _, name in ipairs({ "GetSearchResultMemberCounts", "GetSearchResultEncounterInfo" }) do
        local fn = C_LFGList[name]
        if fn then
            local okCall, value = pcall(fn, id)
            local parts = {}
            if type(value) == "table" then
                for key, v in pairs(value) do table.insert(parts, tostring(key) .. "=" .. tostring(v)) end
                table.sort(parts)
            end
            ns:Print(name .. ":", okCall and (type(value) == "table" and table.concat(parts, ", ") or tostring(value)) or "error")
        else
            ns:Print(name, "missing")
        end
    end
end

-- /organon header: how Blizzard builds a "Groups" header row, so the Group Filters bar can use the same art.
local function describeRegion(region)
    local kind = region:GetObjectType()
    local parts = { kind }
    if kind == "Texture" then
        local atlas = region.GetAtlas and region:GetAtlas()
        table.insert(parts, atlas and ("atlas=" .. atlas) or ("file=" .. tostring(region:GetTexture())))
    elseif kind == "FontString" then
        table.insert(parts, "text=" .. tostring(region:GetText()))
    end
    table.insert(parts, string.format("%dx%d", region:GetWidth() or 0, region:GetHeight() or 0))
    return table.concat(parts, " ")
end

function ns.commands.header()
    local scroll = _G.LFGBrowseFrame and _G.LFGBrowseFrame.ScrollBox
    if not (scroll and scroll.ForEachFrame) then ns:Print("Group Browser list not found") return end
    local found
    scroll:ForEachFrame(function(frame)
        if not found and frame.CategoryLabel and frame.CategoryLabel.IsShown and frame.CategoryLabel:IsShown() then found = frame end
    end)
    if not found then ns:Print("no header row on screen; open the Group Browser with groups listed") return end
    ns:Print("header row:", found:GetObjectType(), string.format("%dx%d", found:GetWidth() or 0, found:GetHeight() or 0), "name:", tostring(found:GetName()))
    for _, region in ipairs({ found:GetRegions() }) do ns:Print("  region:", describeRegion(region)) end
    for _, child in ipairs({ found:GetChildren() }) do
        ns:Print("  child:", describeRegion(child), "name:", tostring(child:GetName()))
        for _, region in ipairs({ child:GetRegions() }) do ns:Print("    region:", describeRegion(region)) end
    end
    for key, value in pairs(found) do
        if type(key) == "string" and type(value) == "table" then ns:Print("  field:", key) end
    end
end

-- /organon player: what the last list row on screen (a Players row when players are at the bottom) holds.
function ns.commands.player(arg)
    local wantGroup = type(arg) == "string" and arg:lower():find("group", 1, true) ~= nil
    local scroll = _G.LFGBrowseFrame and _G.LFGBrowseFrame.ScrollBox
    if not (scroll and scroll.ForEachFrame) then ns:Print("Group Browser list not found") return end
    local shown
    scroll:ForEachFrame(function(frame)
        local label = frame.CategoryLabel
        if not (label and label.IsShown and label:IsShown()) then
            if wantGroup then shown = shown or frame else shown = frame end
        end
    end)
    if not shown then ns:Print("no list row on screen") return end
    local fields = {}
    for key, value in pairs(shown) do
        if type(key) == "string" then
            local kind = type(value)
            table.insert(fields, key .. (kind == "function" and "()" or kind == "table" and "=table" or ("=" .. tostring(value))))
        end
    end
    table.sort(fields)
    printNames("row fields:", fields)
    local node = shown.GetElementData and shown:GetElementData()
    local function dump(label, value)
        if type(value) ~= "table" then ns:Print(label, tostring(value)) return end
        local parts = {}
        for key, v in pairs(value) do
            if type(v) ~= "function" then table.insert(parts, tostring(key) .. "=" .. (type(v) == "table" and "table" or tostring(v))) end
        end
        table.sort(parts)
        printNames(label, parts)
    end
    if type(node) == "table" then
        dump("node.data:", node.data)
        local parent = node.parent
        if type(parent) == "table" then
            dump("parent.data:", parent.data)
            local up = parent.parent
            if type(up) == "table" then dump("parent.parent.data:", up.data) end
        end
    end
    local data = nil
    if type(data) == "table" then
        local parts = {}
        for key, value in pairs(data) do table.insert(parts, tostring(key) .. "=" .. tostring(value)) end
        table.sort(parts)
        printNames("row data:", parts)
    else
        ns:Print("row data:", tostring(data))
    end
    local id = shown.resultID
    if id and C_LFGList then
        for _, name in ipairs({ "GetSearchResultInfo", "GetSearchResultPlayerInfo", "GetSearchResultLeaderInfo", "GetSearchResultMemberCounts" }) do
            local fn = C_LFGList[name]
            local ok, value = false, nil
            if fn then ok, value = pcall(fn, id) end
            local parts = {}
            if type(value) == "table" then
                for key, v in pairs(value) do table.insert(parts, tostring(key) .. "=" .. tostring(v)) end
                table.sort(parts)
            end
            printNames(name .. "(" .. tostring(id) .. "):", ok and (#parts > 0 and parts or { tostring(value) }) or { "error or missing" })
        end
        local ok, count, list = pcall(C_LFGList.GetSearchResults)
        if ok and type(list) == "table" then
            local found = false
            for _, v in ipairs(list) do if v == id then found = true end end
            ns:Print("row id is in GetSearchResults:", tostring(found), "of", tostring(#list))
        end
    end
    if false then
        local names = {}
        for key, value in pairs(C_LFGList) do
            if type(value) == "function" and (key:find("Player") or key:find("Browse") or key:find("Applicant") or key:find("Advert") or key:find("Search")) then table.insert(names, key) end
        end
        table.sort(names)
        printNames("C_LFGList related:", names)
    end
end

-- /organon filters: whether the filtering is wired up, and what it has learned about the rows.
function ns.commands.filters()
    local F = ns.LFGFilters
    local counts = { [1] = 0, [2] = 0, other = 0 }
    for _, category in pairs(GearMenu.categoryOf) do
        if counts[category] then counts[category] = counts[category] + 1 else counts.other = counts.other + 1 end
    end
    ns:Print("enabled:", tostring(GearMenu.IsEnabled()), "sort hooked:", tostring(GearMenu.IsSortHooked and GearMenu.IsSortHooked()),
        "learn calls:", tostring(GearMenu.learnCalls or 0), "learn error:", tostring(GearMenu.learnError))
    ns:Print("learned groups:", counts[2], "players:", counts[1], "other:", counts.other, "| active group:", F.GroupCount(), "player:", F.PlayerCount(), "playstyle:", tostring(F.GetPlaystyle()))
    ns:Print("sort calls:", tostring(GearMenu.sortCalls or 0), "last kept/total:", tostring(GearMenu.lastKept), "/", tostring(GearMenu.lastTotal))
end

-- /organon listing: what the Create Listing tab has for its Playstyle dropdown (for the "remember my choice" feature).
function ns.commands.listing()
    local view = _G.LFGListingFrame and _G.LFGListingFrame.ActivityView
    if not view then ns:Print("LFGListingFrame.ActivityView is missing.") return end
    local lines = {}
    for key, value in pairs(view) do
        local k = tostring(key)
        if type(value) == "table" and value.GetObjectType then
            lines[#lines + 1] = k .. "=" .. value:GetObjectType() .. ((value.GetName and value:GetName()) and (" " .. value:GetName()) or "")
        elseif type(value) == "function" then lines[#lines + 1] = "fn " .. k
        else lines[#lines + 1] = k .. "=" .. tostring(value) end
    end
    table.sort(lines)
    ns:Print("ActivityView (" .. #lines .. "):")
    for _, line in ipairs(lines) do ns:Print("  " .. line) end
    for key, value in pairs(view) do
        if type(value) == "table" and value.GetMenuDescription then
            local ok, desc = pcall(value.GetMenuDescription, value)
            ns:Print("dropdown", tostring(key), "menu tag:", ok and desc and tostring(desc.tag) or "n/a",
                "text:", value.GetText and tostring(value:GetText()) or "?")
            if ok and desc and desc.EnumerateElementDescriptions then
                for _, element in desc:EnumerateElementDescriptions() do
                    ns:Print("   item:", element.text and tostring(element.text) or "?", "Pick:", type(element.Pick),
                        "IsSelected:", type(element.IsSelected), "data:", tostring(element.data))
                end
            end
        end
    end
    for _, name in ipairs({ "GetEntryCreationDefaultPlaystyle", "SetEntryCreationDefaultPlaystyle", "GetGeneralPlaystyle", "GetPlaystyleString" }) do
        if C_LFGList and C_LFGList[name] then ns:Print("C_LFGList." .. name) end
    end
end
