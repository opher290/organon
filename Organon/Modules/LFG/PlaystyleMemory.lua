-- Organon: remembers the Playstyle chosen on the Create Listing tab. Adds a "Remember my choice" checkbox to the
-- bottom of Blizzard's own Playstyle dropdown (through Menu.ModifyMenu, the same way the gear menu is extended).
-- While it is ticked, your pick is saved and picked again for you whenever a new listing is started.
-- Off by default (OrganonDB.lfg.playstyleMemory); the ticked state is OrganonDB.lfg.rememberPlaystyle.
local _, ns = ...
local L = ns.L

local Memory = {}
ns.LFGPlaystyleMemory = Memory

local TAG = "MENU_LFG_FRAME_GROUP_PLAYSTYLE"
local registered, hooked = false, false
local lastRoot

function Memory.IsOn() return ns.db and ns.db.lfg and ns.db.lfg.playstyleMemory == true end
function Memory.Remembering() return Memory.IsOn() and ns.db.lfg.rememberPlaystyle == true end

local function dropdown()
    local frame = _G.LFGListingFrame
    return frame and frame.ActivityView and frame.ActivityView.PlayStyleDropdown
end

local function elements(root)
    local list = {}
    if root and root.EnumerateElementDescriptions then
        for _, element in root:EnumerateElementDescriptions() do
            if type(element) == "table" and element.data ~= nil then list[#list + 1] = element end
        end
    end
    return list
end

-- the value of the ticked playstyle in a menu description, nil when none is picked yet
local function selectedValue(root)
    for _, element in ipairs(elements(root)) do
        if type(element.IsSelected) == "function" then
            local ok, selected = pcall(element.IsSelected, element)
            if ok and selected then return element.data end
        end
    end
end
Memory.SelectedValue = selectedValue

function Memory.Save(root)
    if not Memory.Remembering() then return end
    local value = selectedValue(root)
    if value then ns.db.lfg.savedPlaystyle = value end
end

-- picks the saved playstyle for the player, only when nothing has been picked yet
function Memory.Apply()
    if not Memory.Remembering() then return end
    local saved = ns.db.lfg.savedPlaystyle
    local button = dropdown()
    if not (saved and button and button.GetMenuDescription) then return end
    local ok, root = pcall(button.GetMenuDescription, button)
    if not ok or not root or selectedValue(root) then return end
    for _, element in ipairs(elements(root)) do
        if element.data == saved and type(element.Pick) == "function" then
            local context = _G.MenuInputContext and _G.MenuInputContext.None
            local name = _G.MenuInputButtonName and _G.MenuInputButtonName.Left
            pcall(element.Pick, element, context, name)
            return
        end
    end
end

local function extend(_, root)
    if not Memory.IsOn() then return end
    lastRoot = root
    root:CreateDivider()
    root:CreateCheckbox(L["Remember my choice"],
        function() return ns.db.lfg.rememberPlaystyle == true end,
        function()
            ns.db.lfg.rememberPlaystyle = not (ns.db.lfg.rememberPlaystyle == true)
            Memory.Save(root)
            return MenuResponse and MenuResponse.Refresh
        end)
end

local function hookFrames()
    if hooked then return true end
    local button = dropdown()
    local view = _G.LFGListingFrame and _G.LFGListingFrame.ActivityView
    if not (button and view and view.HookScript) then return false end
    hooked = true
    view:HookScript("OnShow", function() C_Timer.After(0.2, Memory.Apply) end)
    if button.RegisterCallback and _G.DropdownButtonMixin and DropdownButtonMixin.Event then
        pcall(button.RegisterCallback, button, DropdownButtonMixin.Event.OnMenuClose, function() Memory.Save(lastRoot) end, Memory)
    end
    C_Timer.After(0.2, Memory.Apply)
    return true
end

function Memory.Start(attempt)
    if not Memory.IsOn() then return end
    attempt = attempt or 1
    if not registered and Menu and Menu.ModifyMenu then
        Menu.ModifyMenu(TAG, extend)
        registered = true
    end
    if hookFrames() then return end
    if attempt < 10 then C_Timer.After(2, function() Memory.Start(attempt + 1) end) end
end
