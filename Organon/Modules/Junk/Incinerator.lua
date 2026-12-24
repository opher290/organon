-- Organon: the Junk Incinerator. A way to destroy an item on purpose, always after a confirmation, and an
-- auto-incinerate list of items destroyed the moment they reach the bags.
--
-- The engine (prompts, list, delete) works on any bag addon. Where the player reaches it is a placement:
--   "menu": entries added to the portrait menu of Blizzard's bags (Sorting, Backpack, Bag 1...). FlareUI uses
--           Blizzard's bag frames, so it has the same menu.
--   "sort": a button in the sort button's own style, to the left of the sort button.
-- Only one placement shows at a time (Organon DB: junk.incinerator.placement). Nothing of Blizzard's is replaced:
-- menus are extended through Menu.ModifyMenu and frames are only hooked after the fact.
local _, ns = ...
local L = ns.L

local Inc = {}
ns.Incinerator = Inc

-- the brazier picture the player chose: Blizzard's own oven icon
local ICON = "Interface\\Icons\\achievement_cooking_masteroftheoven"
local ARM_SECONDS = 15
local PLATE_W, PLATE_H = 17, 16   -- covers the broom in the sort button's frame: the frame art has empty margin round its octagon,
local ICON_W, ICON_H = 17, 16     -- so the window inside the ring is about 17 x 16 of the button's 28 x 26
Inc.PLACEMENTS = {
    { id = "menu", label = L["Bag portrait menu"] },
    { id = "sort", label = L["Beside the sort button"] },
}

local button
local armed, armedAt = false, 0
local blocked = false

local function cfg() return ns.db and ns.db.junk and ns.db.junk.incinerator end

function Inc.Enabled()
    local c = cfg()
    return c ~= nil and c.enabled == true
end

function Inc.Placement()
    local c = cfg()
    if c and c.placement == "sort" then return "sort" end
    return "menu"
end

-- The list --------------------------------------------------------------------------------------
local function itemName(id)
    local name = C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(id)
    return name or ("item:" .. id)
end

function Inc.Count()
    local c, n = cfg(), 0
    if c then for _ in pairs(c.list) do n = n + 1 end end
    return n
end

-- { { id, name }, ... } by name
function Inc.Entries()
    local out, c = {}, cfg()
    if c then for id in pairs(c.list) do out[#out + 1] = { id = id, name = itemName(id) } end end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

function Inc.Has(id)
    local c = cfg()
    return c ~= nil and c.list[id] == true
end

function Inc.Add(id)
    local c = cfg()
    if not c or type(id) ~= "number" then return end
    c.list[id] = true
    Inc.Sweep()
end

function Inc.Remove(id)
    local c = cfg()
    if c then c.list[id] = nil end
end

function Inc.Clear()
    local c = cfg()
    if c then wipe(c.list) end
end

-- Arming: "click the item you want to incinerate" ------------------------------------------------
local function paintArmed()
    if button then button.edge:SetShown(armed) end
end

function Inc.IsArmed() return armed end

function Inc.Arm(on)
    armed = on and true or false
    armedAt = GetTime and GetTime() or 0
    paintArmed()
    if armed then
        ns:Print(L["Click the item you want to incinerate. Right-click or press Escape to cancel."])
        if C_Timer and C_Timer.After then
            local at = armedAt
            C_Timer.After(ARM_SECONDS, function() if armed and armedAt == at then Inc.Arm(false) end end)
        end
    end
end

-- The prompts -------------------------------------------------------------------------------------
-- The item is on the cursor while the first prompt is open (as in Blizzard's own delete prompt). Cancelling puts
-- it back where it came from.
local function cursorItem()
    local kind, id, link = GetCursorInfo()
    if kind == "item" then return id, link end
end

function Inc.Prompt()
    local id, link = cursorItem()
    if not id or not StaticPopup_Show then return false end
    armed = false
    paintArmed()
    StaticPopup_Show("ORGANON_INCINERATE", link or itemName(id), nil, { id = id, link = link })
    return true
end

function Inc.Confirm(data)
    local id = cursorItem()
    if not data or id ~= data.id then
        ns:Print(L["The item left your cursor, so nothing was incinerated."])
        return
    end
    DeleteCursorItem()
    ns:Print(string.format(L["Incinerated %s."], data.link or itemName(data.id)))
    if not Inc.Has(data.id) and StaticPopup_Show then
        StaticPopup_Show("ORGANON_INCINERATE_AUTO", data.link or itemName(data.id), nil, data)
    end
end

function Inc.Cancel(data, reason)
    if reason == "override" then return end
    if cursorItem() then ClearCursor() end
end

function Inc.RegisterPopups()
    if not _G.StaticPopupDialogs then return end
    StaticPopupDialogs["ORGANON_INCINERATE"] = {
        text = L["Incinerate %s?\nThis destroys the item."],
        button1 = L["Incinerate"],
        button2 = CANCEL or "Cancel",
        OnAccept = function(_, data) Inc.Confirm(data) end,
        OnCancel = function(_, data, reason) Inc.Cancel(data, reason) end,
        timeout = 0, whileDead = 1, hideOnEscape = 1,
    }
    StaticPopupDialogs["ORGANON_INCINERATE_AUTO"] = {
        text = L["Always incinerate %s?\nIt is destroyed with one click of the incinerator whenever it is in your bags. Take it off the list in the bag menu or the Junk Incinerator settings."],
        button1 = L["Add to list"],
        button2 = L["Just this once"],
        OnAccept = function(_, data) Inc.Add(data.id) end,
        timeout = 0, whileDead = 1, hideOnEscape = 1,
    }
end

-- Auto-incinerate ---------------------------------------------------------------------------------
-- One stack per pass: the game may refuse a second delete in one go. If it refuses altogether (deleting needs a
-- click) the stack goes back and the incinerator button deletes one on each click instead.
local function bagRange()
    local last = (NUM_BAG_SLOTS or 4)
    if Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag then last = math.max(last, Enum.BagIndex.ReagentBag) end
    return 0, last
end

local sweepQueued = false

function Inc.Pending()
    local c = cfg()
    if not c or not next(c.list) then return 0 end
    local n = 0
    local first, last = bagRange()
    for bag = first, last do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and c.list[info.itemID] and ns.JunkRules.GetMark(info.itemID) ~= "keep" then n = n + 1 end
        end
    end
    return n
end

local notifiedAt, notifiedCount = 0, 0
-- Tells the player once in a while that listed items are in their bags and a click will destroy them.
function Inc.Notify()
    if not Inc.Enabled() then return end
    local n = Inc.Pending()
    if n == 0 then notifiedCount = 0 return end
    local now = GetTime and GetTime() or 0
    if n > notifiedCount or now - notifiedAt > 120 then
        if n ~= notifiedCount or now - notifiedAt > 120 then
            ns:Print(string.format(L["%d listed stacks are in your bags. Click the incinerator to destroy them."], n))
        end
    end
    notifiedAt, notifiedCount = now, n
end

function Inc.Sweep()
    local c = cfg()
    if not c or not next(c.list) then return end
    if InCombatLockdown() or GetCursorInfo() then return end
    local first, last = bagRange()
    for bag = first, last do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and not info.isLocked and c.list[info.itemID] and ns.JunkRules.GetMark(info.itemID) ~= "keep" then
                C_Container.PickupContainerItem(bag, slot)
                local id = cursorItem()
                if id == info.itemID then DeleteCursorItem() end
                if GetCursorInfo() then
                    ClearCursor()
                    if not blocked then
                        blocked = true
                        ns:Print(L["The game would not let an addon destroy that automatically. Click the incinerator to destroy listed items one by one."])
                    end
                    return
                end
                blocked = false
                ns:Print(string.format(L["Incinerated %s (auto list)."], info.hyperlink or itemName(info.itemID)))
                local left = Inc.Pending()
                if left > 0 then ns:Print(string.format(L["%d more listed stacks: click again."], left)) end
                return
            end
        end
    end
end

-- The button --------------------------------------------------------------------------------------
local function tooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText(L["Junk Incinerator"], 1, 1, 1)
    GameTooltip:AddLine(L["Click it, then click an item, or drop an item on it. You are always asked first."], nil, nil, nil, true)
    local n = Inc.Count()
    if n > 0 then GameTooltip:AddLine(string.format(L["Auto-incinerate list (%d)"], n), 0.5, 0.5, 0.5) end
    GameTooltip:Show()
end

local function onClick(self, mouseButton)
    if mouseButton == "RightButton" then Inc.Arm(false) return end
    if cursorItem() then Inc.Prompt() return end
    if Inc.Pending() > 0 and not armed then Inc.Sweep() return end
    Inc.Arm(not armed)
end

-- A button in the sort button's own style (bags-button-autosort frame, the icon rounded inside it), as FlareUI
-- draws its own extra buttons by the sort button. `name` is optional.
function Inc.CreateButton(parent, w, h, name)
    local b = CreateFrame("Button", name, parent)
    b:SetSize(w or 28, h or 26)
    if ns.Atlas.Exists("bags-button-autosort-up") then
        b:SetNormalAtlas("bags-button-autosort-up")
        if ns.Atlas.Exists("bags-button-autosort-down") then b:SetPushedAtlas("bags-button-autosort-down") end
    else
        -- no sort-button frame art by that name: a thin grey border round the picture until the real one is copied
        b.fallbackEdge = {}
        for i = 1, 4 do
            local line = b:CreateTexture(nil, "OVERLAY", nil, 1)
            line:SetColorTexture(0.5, 0.5, 0.5, 1)
            b.fallbackEdge[i] = line
        end
        local e = b.fallbackEdge
        e[1]:SetPoint("TOPLEFT"); e[1]:SetPoint("TOPRIGHT"); e[1]:SetHeight(1)
        e[2]:SetPoint("BOTTOMLEFT"); e[2]:SetPoint("BOTTOMRIGHT"); e[2]:SetHeight(1)
        e[3]:SetPoint("TOPLEFT"); e[3]:SetPoint("BOTTOMLEFT"); e[3]:SetWidth(1)
        e[4]:SetPoint("TOPRIGHT"); e[4]:SetPoint("BOTTOMRIGHT"); e[4]:SetWidth(1)
    end
    -- As FlareUI draws its own buttons by the sort button: the picture fills the broom's area (17 x 16) inside the
    -- frame, rounded by Blizzard's action-bar icon mask, so the frame's dark rim shows all round.
    b.icon = b:CreateTexture(nil, "OVERLAY")
    b.icon:SetSize(ICON_W, ICON_H)
    b.icon:SetPoint("CENTER", 0, 0)
    b.icon:SetTexture(ICON)
    b.icon:SetTexCoord(0.1, 0.9, 0.1, 0.9)
    local mask = b.CreateMaskTexture and b:CreateMaskTexture()
    if type(mask) == "table" then
        mask:SetAtlas("UI-HUD-ActionBar-IconFrame-Mask", TextureKitConstants and TextureKitConstants.IgnoreAtlasSize)
        mask:SetAllPoints(b.icon)
        b.icon:AddMaskTexture(mask)
    end
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b.edge = b:CreateTexture(nil, "OVERLAY", nil, 2)
    b.edge:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    b.edge:SetBlendMode("ADD")
    b.edge:SetPoint("CENTER")
    b.edge:SetSize((w or 28) * 1.75, (h or 26) * 1.75)
    b.edge:SetVertexColor(1, 0.82, 0.3)
    b.edge:SetAlpha(0.75)
    b.edge:Hide()
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", onClick)
    b:SetScript("OnReceiveDrag", function() if cursorItem() then Inc.Prompt() end end)
    b:SetScript("OnEnter", tooltip)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnMouseDown", function(self) self.icon:SetPoint("CENTER", 1, -1) end)
    b:SetScript("OnMouseUp", function(self) self.icon:SetPoint("CENTER", 0, 0) end)
    return b
end

-- Takes the frame art from the real sort button, whatever the game calls it, so the border always matches.
function Inc.StyleFrom(b, sort)
    if b.styled or not (b and sort and sort.GetNormalTexture) then return end
    local normal = sort:GetNormalTexture()
    if not normal then return end
    local atlas = normal.GetAtlas and normal:GetAtlas()
    local file = normal.GetTexture and normal:GetTexture()
    if atlas then b:SetNormalAtlas(atlas)
    elseif file then
        b:SetNormalTexture(file)
        local nt = b:GetNormalTexture()
        if nt and normal.GetTexCoord then nt:SetTexCoord(normal:GetTexCoord()) end
    else return end
    local pushed = sort.GetPushedTexture and sort:GetPushedTexture()
    local pAtlas = pushed and pushed.GetAtlas and pushed:GetAtlas()
    if pAtlas then b:SetPushedAtlas(pAtlas) end
    for _, line in ipairs(b.fallbackEdge or {}) do line:Hide() end
    b.styled = true
end

function Inc.Get() return button end

-- (re)places the sort-side button, or hides it
local adjusting = false
function Inc.Place()
    local sort = _G.BagItemAutoSortButton
    local wanted = Inc.Enabled() and Inc.Placement() == "sort" and sort and sort:IsShown()
    if not wanted then
        if button then button:Hide() end
        return
    end
    local frame = sort:GetParent()
    local w, h = sort:GetSize()
    w, h = tonumber(w) or 0, tonumber(h) or 0
    if not button then button = Inc.CreateButton(frame, w, h, "Organon_IncineratorButton") end
    if button:GetParent() ~= frame then button:SetParent(frame) end
    Inc.StyleFrom(button, sort)
    button:SetSize(w > 0 and w or 28, h > 0 and h or 26)
    -- FlareUI (or any bag addon) may scale the sort button: take the same on-screen size
    local want, have = sort.GetEffectiveScale and sort:GetEffectiveScale(), frame and frame.GetEffectiveScale and frame:GetEffectiveScale()
    if type(want) == "number" and type(have) == "number" and have > 0 and want > 0 then button:SetScale(want / have) end
    -- to the left of the sort button, or of FlareUI's category filter button or row when it has one showing
    local anchor = sort
    local fui = _G.FlareUI
    local filter = type(fui) == "table" and fui.Bags and fui.Bags.Filter
    if filter then
        if filter.row and filter.row:IsShown() then anchor = filter.row
        elseif filter.main and filter.main:IsShown() then anchor = filter.main end
    end
    button:ClearAllPoints()
    button:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -2, 0)
    button:SetFrameLevel(sort:GetFrameLevel())
    button:Show()
    paintArmed()
    -- the search box ends before the button
    local search = _G.BagItemSearchBox
    if search and search:GetParent() == frame and search:IsShown() and not adjusting then
        local right, left = search:GetRight(), button:GetLeft()
        if right and left and right > left - 6 then
            adjusting = true
            search:SetWidth(math.max(40, search:GetWidth() - (right - left + 6)))
            adjusting = false
        end
    end
end

-- The portrait button ----------------------------------------------------------------------------
-- The round bag button is the drop target: dragging an item over it lights it up, letting go asks to incinerate
-- the item. Its menu only carries the auto-incinerate list.
local function portraitMode() return Inc.Enabled() and Inc.Placement() == "menu" end

-- A gold ring for a round button, in the rim art of FlareUI's orbs (the same atlas Skin/Orb.lua uses), tinted gold.
-- Returns the texture, hidden. Used by the settings preview and where a button has no highlight of its own.
local GOLD = { 1, 0.82, 0.3 }

function Inc.CreateRing(frame, w, h)
    w, h = tonumber(w) or 40, tonumber(h) or 40
    local style = ns.Orb and ns.Orb.Style()
    local ring
    if style then
        ring = frame:CreateTexture(nil, "OVERLAY", nil, 6)
        ring:SetAtlas(style.rim)
        ring:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
        ring:SetBlendMode("ADD")
        ring:SetSize(w, h)
    else
        ring = frame:CreateTexture(nil, "BACKGROUND", nil, -2)
        ring:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.9)
        ring:SetSize(w * 1.12, h * 1.12)
        local mask = frame.CreateMaskTexture and frame:CreateMaskTexture()
        if type(mask) == "table" then
            mask:SetAtlas("CircleMaskScalable")
            mask:SetAllPoints(ring)
            ring:AddMaskTexture(mask)
        end
    end
    ring:SetPoint("CENTER")
    ring:Hide()
    return ring
end

-- Lit while an item is carried over the bag button: a soft gold glow on the bag picture inside the ring, over the
-- picture and under the ring's own rim, round like the button.
local function innerGlow(portrait)
    if portrait.organonGlow then return portrait.organonGlow end
    -- on a frame of its own, above the button's picture whatever layer that is on
    local holder = CreateFrame("Frame", nil, portrait)
    holder:SetAllPoints(portrait)
    holder:SetFrameLevel((portrait:GetFrameLevel() or 1) + 10)
    holder:EnableMouse(false)
    local glow = holder:CreateTexture(nil, "OVERLAY", nil, 7)
    glow:SetPoint("CENTER")
    glow:SetBlendMode("ADD")
    -- the glow FlareUI gives its own bag orbs (SetHighlightAtlas "bag-border-highlight", Blizzard's art), drawn
    -- round and inside the ring: the circle mask keeps its square corners off the bag picture's edge
    if ns.Atlas.Exists("bag-border-highlight") then
        glow:SetAtlas("bag-border-highlight")
    else
        glow:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.5)
    end
    local mask = holder.CreateMaskTexture and holder:CreateMaskTexture()
    if type(mask) == "table" then
        mask:SetAtlas("CircleMaskScalable")
        mask:SetAllPoints(glow)
        glow:AddMaskTexture(mask)
    end
    glow:Hide()
    portrait.organonGlow = glow
    return glow
end

local function lightPortrait(portrait, on)
    local glow = innerGlow(portrait)
    if on then
        -- sized when it lights, the button's size is only known once it is laid out
        local w, h = tonumber(portrait:GetWidth()) or 0, tonumber(portrait:GetHeight()) or 0
        if w < 8 then w = 76 end
        if h < 8 then h = w end
        local k = 0.8
        glow:SetSize(w * k, h * k)
    end
    glow:SetShown(on and true or false)
end

local function closeMenus()
    if Menu and Menu.GetManager then
        local manager = Menu.GetManager()
        if manager and manager.CloseMenus then pcall(manager.CloseMenus, manager) end
    end
end

local function dropOn(portrait)
    if not (portraitMode() and cursorItem()) then return end
    lightPortrait(portrait, false)
    closeMenus()
    Inc.Prompt()
end

-- Entries for the menu: one link to the lists on the settings page.
function Inc.Extend(root)
    root:CreateDivider()
    root:CreateTitle(L["Junk Incinerator"])
    local waiting = Inc.Pending()
    if waiting > 0 then
        root:CreateButton(string.format(L["Incinerate listed items (%d)"], waiting), function() Inc.Sweep() end)
    end
    root:CreateButton(string.format(L["Manage list (%d)..."], Inc.Count()), function() Inc.OpenSettings() end)
end

-- opens Organon's settings on the page that holds the lists
function Inc.OpenSettings()
    if ns.SettingsWindow and ns.SettingsWindow.Show then ns.SettingsWindow.Show(L["Bags & Looting"]) end
end

local registered = {}
local function register(tag)
    if type(tag) ~= "string" or registered[tag] or not (Menu and Menu.ModifyMenu) then return end
    registered[tag] = true
    Menu.ModifyMenu(tag, function(_, root)
        if not (Inc.Enabled() and Inc.Placement() == "menu") then return end
        local ok, err = pcall(Inc.Extend, root)
        if not ok then geterrorhandler()(err) end
    end)
end
Inc.Register = register

local function readTag(portrait)
    if type(portrait.GetMenuDescription) ~= "function" then return nil end
    local ok, description = pcall(portrait.GetMenuDescription, portrait)
    if ok and type(description) == "table" then return description.tag end
end

-- Blizzard's menu has no documented tag: it is read from the menu the first time it opens, and kept.
function Inc.HookPortrait(portrait)
    if not portrait or portrait.organonIncinerator then return end
    portrait.organonIncinerator = true
    portrait:HookScript("OnReceiveDrag", dropOn)
    portrait:HookScript("OnClick", dropOn)
    portrait:HookScript("OnEnter", function(self) if portraitMode() and cursorItem() then lightPortrait(self, true) end end)
    portrait:HookScript("OnLeave", function(self) lightPortrait(self, false) end)
    local c = cfg()
    if c and c.menuTag then register(c.menuTag) end
    for _, name in ipairs({ "OpenMenu", "GenerateMenu", "ToggleMenu" }) do
        if type(portrait[name]) == "function" then
            hooksecurefunc(portrait, name, function(self)
                local tag = readTag(self)
                local cc = cfg()
                if tag and cc and cc.menuTag ~= tag then cc.menuTag = tag; register(tag) end
            end)
        end
    end
end

local function bagFrames()
    local out = {}
    if _G.ContainerFrameCombinedBags then out[#out + 1] = _G.ContainerFrameCombinedBags end
    for i = 1, 13 do
        local f = _G["ContainerFrame" .. i]
        if f then out[#out + 1] = f end
    end
    return out
end

function Inc.Update()
    for _, frame in ipairs(bagFrames()) do
        Inc.HookPortrait(frame.PortraitButton)
        if frame.HookScript and not frame.organonIncinerator then
            frame.organonIncinerator = true
            frame:HookScript("OnShow", Inc.Place)
        end
    end
    Inc.Place()
    if not Inc.Enabled() then Inc.Arm(false) end
end

function Inc.Start()
    Inc.RegisterPopups()
    ns:RegisterEvent("CURSOR_CHANGED", function()
        if armed and cursorItem() then Inc.Prompt() end
        -- the bag button stays lit only while an item is carried over it
        if not cursorItem() then
            for _, frame in ipairs(bagFrames and bagFrames() or {}) do
                if frame.PortraitButton and frame.PortraitButton.organonGlow then frame.PortraitButton.organonGlow:Hide() end
            end
        end
    end)
    -- the game only lets a click destroy an item, so listed items are never deleted from an event: the player is
    -- told they are waiting, and the incinerator button (or the bag menu entry) destroys one stack per click
    ns:RegisterEvent("BAG_UPDATE_DELAYED", function() Inc.Notify() end)
    ns:RegisterEvent("PLAYER_REGEN_ENABLED", function() Inc.Notify() end)
    local fui = _G.FlareUI
    local filter = type(fui) == "table" and fui.Bags and fui.Bags.Filter
    if filter and filter.Place and hooksecurefunc then hooksecurefunc(filter, "Place", function() Inc.Place() end) end
    local bags = type(fui) == "table" and fui.Bags
    if bags and bags.PlaceBagButtons and hooksecurefunc then hooksecurefunc(bags, "PlaceBagButtons", function() Inc.Place() end) end
    local search = _G.BagItemSearchBox
    if search and hooksecurefunc then
        hooksecurefunc(search, "SetWidth", function()
            if not adjusting and button and button:IsShown() then
                if C_Timer and C_Timer.After then C_Timer.After(0, Inc.Place) else Inc.Place() end
            end
        end)
    end
    Inc.Update()
end
