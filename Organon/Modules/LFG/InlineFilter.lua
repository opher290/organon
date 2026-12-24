-- Organon: the Inline Filter. One Filter button in the band under the Group Browser's Category and Activity
-- dropdowns (a strip of Blizzard's own art that is there with or without a listing). It uses the same button
-- Blizzard's Professions window uses for its Filter, and opens a menu in the gear menu's look:
--   Groups > the group filters, Players > roles and Classes > every class, Playstyle > the four styles, Reset.
-- Nothing of Blizzard's layout or functions is changed. Off by default (OrganonDB.lfg.inlineFilter).
local _, ns = ...
local L = ns.L

local Inline = {}
ns.LFGInlineFilter = Inline

local GROUP_ROWS = {
    { "tankAvailable", L["Tank role available"] },
    { "healerAvailable", L["Healer role available"] },
    { "damageAvailable", L["Damage role available"] },
    { "hasTank", L["Has tank"] },
    { "hasHealer", L["Has healer"] },
    { "noBosses", L["No bosses defeated"] },
}
local PLAYER_ROLES = { { "tank", L["Tank"] }, { "healer", L["Healer"] }, { "damage", L["Damage"] } }

local function className(class)
    local names = _G.LOCALIZED_CLASS_NAMES_MALE
    local name = names and names[class]
    if name then return name end
    return class:sub(1, 1) .. class:sub(2):lower()
end

local function refreshResponse() return MenuResponse and MenuResponse.Refresh end

-- The menu, built fresh each time it opens, so every box shows the filters as they are now.
function Inline.BuildMenu(root)
    local F = ns.LFGFilters

    local groups = root:CreateButton(L["Groups"])
    for _, row in ipairs(GROUP_ROWS) do
        local key = row[1]
        groups:CreateCheckbox(row[2], function() return F.GetGroup(key) end,
            function() F.SetGroup(key, not F.GetGroup(key)); return refreshResponse() end)
    end

    local players = root:CreateButton(L["Players"])
    for _, row in ipairs(PLAYER_ROLES) do
        local key = row[1]
        players:CreateCheckbox(row[2], function() return F.GetPlayerRole(key) end,
            function() F.SetPlayerRole(key, not F.GetPlayerRole(key)); return refreshResponse() end)
    end
    players:CreateDivider()
    local classes = players:CreateButton(L["Classes"])
    classes:CreateButton(L["Select all"], function() F.SetAllClasses(true); return refreshResponse() end)
    classes:CreateButton(L["Unselect all"], function() F.SetAllClasses(false); return refreshResponse() end)
    classes:CreateDivider()
    for _, class in ipairs(F.CLASSES) do
        classes:CreateCheckbox(className(class), function() return F.ClassEnabled(class) end,
            function() F.SetClass(class, not F.ClassEnabled(class)); return refreshResponse() end)
    end

    local style = root:CreateButton(L["Playstyle"])
    style:CreateRadio(L["All"], function() return F.GetPlaystyle() == nil end, function() F.SetPlaystyle(nil) end)
    for _, id in ipairs(ns.LFGGearMenu.PLAYSTYLES) do
        style:CreateRadio(ns.LFGGearMenu.PlaystyleName(id), function() return F.GetPlaystyle() == id end,
            function() F.SetPlaystyle(id) end)
    end

    root:CreateDivider()
    root:CreateButton(L["Reset filters"], function() F.Reset() end)
end

local button

local function label() return L["Filter"] end

Inline.Label = label

-- True when no filter is on. The button's red X (the one Professions shows) appears when this is false.
function Inline.IsDefault() return ns.LFGFilters.Count() == 0 end

local function centreText()
    local text = button and button.Text
    if text and text.ClearAllPoints then
        text:ClearAllPoints()
        text:SetPoint("LEFT", button, "LEFT", 12, 0)
        if text.SetJustifyH then text:SetJustifyH("LEFT") end
    end
end

function Inline.Refresh()
    if not button then return end
    if button.SetDefaultText then button:SetDefaultText(label()) elseif button.SetText then button:SetText(label()) end
    if button.ValidateResetState then button:ValidateResetState() end
    centreText()
end

-- The toolbar: the stock Category dropdown, Activity dropdown and refresh button sit in one row under the title.
-- The Filter button takes the refresh button's old place, the refresh button moves in beside the gear, and the
-- Activity dropdown gives up exactly the width the Filter button needs. Nothing is replaced, only re-anchored.
-- The frames are found by position, so no private field names are relied on.
local GAP = 8
local FILTER_WIDTH = 75
local SHIFT = 18   -- the whole row moves this far to the left

local function toolbar(browse)
    local bar, gear = browse.BarTop, _G.LFGBrowseFrameOptionsButton
    if not (bar and bar.GetTop and gear and gear.GetRight and browse.GetChildren) then return end
    local barTop, found = bar:GetTop(), {}
    if not barTop then return end
    for _, child in ipairs({ browse:GetChildren() }) do
        if child ~= button and child ~= gear and child ~= browse.ScrollBox and child.IsShown and child:IsShown()
           and child.GetLeft and child.GetTop and child.GetWidth then
            local left, top, width = child:GetLeft(), child:GetTop(), child:GetWidth()
            if left and top and width and width < 400 and top >= barTop and top - barTop < 80 then
                found[#found + 1] = child
            end
        end
    end
    if #found ~= 3 then return end
    table.sort(found, function(x, y) return x:GetLeft() < y:GetLeft() end)
    return found[1], found[2], found[3], gear
end

function Inline.Place()
    local browse = _G.LFGBrowseFrame
    if not (button and browse and browse.ScrollBox) then return end
    local category, activity, refresh, gear = toolbar(browse)
    button:ClearAllPoints()
    if not category then
        button:SetPoint("BOTTOMRIGHT", browse.ScrollBox, "TOPRIGHT", -26, 6)
        return
    end
    local frameTop, frameLeft, frameRight = browse:GetTop(), browse:GetLeft(), browse:GetRight()
    local refreshTop, gearLeft = refresh:GetTop(), gear:GetLeft()
    local categoryLeft, categoryTop = category:GetLeft(), category:GetTop()
    local activityLeft, activityTop = activity:GetLeft(), activity:GetTop()
    local refreshWidth = refresh:GetWidth()
    if not (frameTop and frameLeft and frameRight and refreshTop and gearLeft and categoryLeft and categoryTop
            and activityLeft and activityTop and refreshWidth) then return end

    -- Category and Activity: both shift left, so every control gets more room (offsets are from the frame's
    -- left edge, so running this again lands on the same spot)
    if not browse.organonShift then
        browse.organonShift = { category = categoryLeft - frameLeft, activity = activityLeft - frameLeft,
            gap = (activityLeft - categoryLeft) - category:GetWidth() }
    end
    local base = browse.organonShift
    local catX = base.category - SHIFT
    local gap = base.gap > 0 and base.gap or GAP
    local actX = catX + category:GetWidth() + gap
    category:ClearAllPoints()
    category:SetPoint("TOPLEFT", browse, "TOPLEFT", catX, categoryTop - frameTop)
    -- refresh: its right edge stops just left of the gear so they no longer overlap
    refresh:ClearAllPoints()
    refresh:SetPoint("TOPRIGHT", browse, "TOPLEFT", gearLeft - frameLeft + 5, refreshTop - frameTop)
    -- Filter: directly to the left of refresh, as high as the Activity dropdown
    button:SetSize(FILTER_WIDTH, activity:GetHeight() or 24)
    button:SetPoint("RIGHT", refresh, "LEFT", -GAP, 0)
    -- Activity: ends one gap before the Filter button
    local buttonLeft = gearLeft + 5 - refreshWidth - GAP - FILTER_WIDTH
    local width = buttonLeft - gap - (frameLeft + actX)
    activity:ClearAllPoints()
    activity:SetPoint("TOPLEFT", browse, "TOPLEFT", actX, activityTop - frameTop)
    if width > 60 then activity:SetWidth(width) end
end

local function create()
    local browse = _G.LFGBrowseFrame
    if not (browse and browse.ScrollBox) then return false end
    local ok, made = pcall(CreateFrame, "DropdownButton", "OrganonLFGInlineFilter", browse, "WowStyle1FilterDropdownTemplate")
    if ok and made and made.SetupMenu then
        button = made
        button:SetupMenu(function(_, root) Inline.BuildMenu(root) end)
        if button.SetIsDefaultCallback then button:SetIsDefaultCallback(Inline.IsDefault) end
        if button.SetDefaultCallback then button:SetDefaultCallback(function() ns.LFGFilters.Reset() end) end
    else
        -- no Professions-style dropdown template: a plain button that opens the same menu
        button = CreateFrame("Button", "OrganonLFGInlineFilter", browse, "UIPanelButtonTemplate")
        button:SetScript("OnClick", function(self)
            if MenuUtil and MenuUtil.CreateContextMenu then
                MenuUtil.CreateContextMenu(self, function(_, root) Inline.BuildMenu(root) end)
            end
        end)
    end
    button:SetSize(FILTER_WIDTH, 24)
    -- the template sizes itself to its text plus padding every time its menu is set up (resizeToText);
    -- that is what made the button jump wider on click, so it is switched off and the width stays fixed
    button.resizeToText = false
    button:SetWidth(FILTER_WIDTH)
    button:SetFrameLevel((browse:GetFrameLevel() or 1) + 10)
    browse:HookScript("OnShow", function() Inline.Place(); C_Timer.After(0, Inline.Place) end)
    ns.LFGFilters.OnChanged(Inline.Refresh)
    Inline.Place()
    Inline.Refresh()
    return true
end

function Inline.IsOn()
    return ns.db and ns.db.lfg and ns.db.lfg.inlineFilter == true
end

-- Shows or hides the button to match the setting; builds it the first time it is wanted.
function Inline.Update()
    if Inline.IsOn() then
        ns.LFGGearMenu.Start()   -- the filtering hooks run for this feature too
        if not button then create() end
        if button then Inline.Place(); Inline.Refresh(); button:Show() end
    elseif button then
        button:Hide()
    end
end

function Inline.Start(attempt)
    attempt = attempt or 1
    if not Inline.IsOn() then return end
    Inline.Update()
    if not button and attempt < 10 then C_Timer.After(2, function() Inline.Start(attempt + 1) end) end
end
