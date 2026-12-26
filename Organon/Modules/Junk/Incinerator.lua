-- Organon: the Junk Incinerator. A way to destroy an item on purpose, always after a confirmation, and an
-- Marked for Destroy list of items destroyed the moment they reach the bags.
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

-- The incinerator is only the Incinerate button on the Make Room Overlay: on when the overlay is. The portrait-menu
-- and sort-button placements are retired (Placement is always "none"), and nothing is destroyed except by that
-- button's click (or, with bags full, the loot click of Make Room).
function Inc.Enabled()
    return ns.db ~= nil and ns.db.junk ~= nil and ns.db.junk.enabled == true
end

function Inc.Placement() return "none" end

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
        text = L["Add %s to the Marked for Destroy list?\nWhenever it is in your bags it is destroyed with the Incinerate button on the Make Room Overlay, one stack per click (the game allows one delete per click). Take it off the list in the bag menu or the Junk Incinerator settings."],
        button1 = L["Add to list"],
        button2 = L["Just this once"],
        OnAccept = function(_, data) Inc.Add(data.id) end,
        timeout = 0, whileDead = 1, hideOnEscape = 1,
    }
end

-- Marked for Destroy ---------------------------------------------------------------------------------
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
                ns:Print(string.format(L["Incinerated %s (Marked for Destroy list)."], info.hyperlink or itemName(info.itemID)))
                local left = Inc.Pending()
                if left > 0 then ns:Print(string.format(L["%d more listed stacks: click again."], left)) end
                return
            end
        end
    end
end

-- Make room when full -------------------------------------------------------------------------------
-- With the bags full, clicking an item in the loot window first destroys one listed stack (the Marked for Destroy list
-- cheapest marked or grey junk worth less than the loot), so the click loots into the freed slot.
-- The game takes a delete from an addon only inside a click, so this runs in the loot button's PreClick, as
-- FlareUI's "Delete junk when full" does. It stands down while that FlareUI option is on, so two stacks never go.
function Inc.MakeRoomOn()
    local c = cfg()
    return c ~= nil and c.makeRoom == true
end


-- Turning "Make room when bags are full" on takes the other addons' junk deleting over: each one that is installed and
-- on is switched off (the incinerator does the same job with the player's marks and lists), and each is switched back
-- on if the player turns this off again. Only what this switched off is ever switched back on.
local function flareTweaks()
    local fui = _G.FlareUI
    return type(fui) == "table" and fui.db and fui.db.profile and fui.db.profile.tweaks or nil
end

local function euiJunk()
    local eui = _G.EllesmereUI
    local api = type(eui) == "table" and eui._JunkItems
    if type(api) == "table" and type(api.Cfg) == "function" and type(api.Apply) == "function" then return api end
end

-- id, label, is it on, switch it (true/false)
Inc.RIVALS = {
    { id = "flareui", label = "FlareUI: Delete Junk When Full",
      on = function() local t = flareTweaks(); return t and t.deleteJunkWhenFull and true or false end,
      available = function() return flareTweaks() ~= nil end,
      set = function(v) local t = flareTweaks(); if t then t.deleteJunkWhenFull = v end end },
    { id = "polestar", label = "Polestar: Bag space",
      on = function() local P = _G.Polestar; return type(P) == "table" and P.Get and P.Get("qol.bagSpace") and true or false end,
      available = function() local P = _G.Polestar; return type(P) == "table" and type(P.Get) == "function" and type(P.Set) == "function" end,
      set = function(v) local P = _G.Polestar; if type(P) == "table" and P.Set then P.Set("qol.bagSpace", v) end end },
    { id = "eui", label = "EllesmereUI: Junk Items window",
      on = function() local api = euiJunk(); return api and api.Cfg().enabled == true or false end,
      available = function() return euiJunk() ~= nil end,
      set = function(v) local api = euiJunk(); if api then api.Cfg().enabled = v; api.Apply() end end },
}

function Inc.FlareUIDeletesJunk() return Inc.RIVALS[1].on() end

-- The labels of the other addons' junk deleting that is installed and on right now.
function Inc.RivalsOn()
    local out = {}
    for _, r in ipairs(Inc.RIVALS) do
        if r.available() and r.on() then out[#out + 1] = r.label end
    end
    return out
end

function Inc.SetMakeRoom(value)
    local c = cfg()
    if not c then return end
    c.makeRoom = value and true or false
    c.took = c.took or {}
    for _, r in ipairs(Inc.RIVALS) do
        if r.available() then
            if value then
                if r.on() then r.set(false); c.took[r.id] = true end
            elseif c.took[r.id] then
                r.set(true); c.took[r.id] = nil
            end
        end
    end
    if not value and not next(c.took) then c.took = nil end
end

local function hasRoomFor(itemID)
    local first, last = bagRange()
    for bag = first, last do
        local free, family = C_Container.GetContainerNumFreeSlots(bag)
        if free and free > 0 and (not family or family == 0) then return true end
    end
    local maxStack = itemID and C_Item.GetItemMaxStackSizeByID and C_Item.GetItemMaxStackSizeByID(itemID) or 1
    if (maxStack or 1) > 1 then
        for bag = first, last do
            for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
                local info = C_Container.GetContainerItemInfo(bag, slot)
                if info and info.itemID == itemID and (info.stackCount or 1) < maxStack then return true end
            end
        end
    end
    return false
end

local lastRoom = { slot = nil, link = nil, time = 0 }

function Inc.MakeRoom(index)
    if not Inc.MakeRoomOn() or Inc.FlareUIDeletesJunk() then return end
    if InCombatLockdown() or GetCursorInfo() or (IsModifiedClick and IsModifiedClick()) then return end
    if not index or not GetLootSlotType or GetLootSlotType(index) ~= Enum.LootSlotType.Item then return end
    local link = GetLootSlotLink(index)
    local now = GetTime and GetTime() or 0
    if lastRoom.slot == index and lastRoom.link == link and now - lastRoom.time < 1.5 then return end
    local itemID = link and C_Item.GetItemInfoInstant(link)
    if not itemID or hasRoomFor(itemID) then return end
    -- one stack: the cheapest of your junk (marked or grey), only if it is worth less than the loot. The
    -- Marked for Destroy list is a different job (items you never want to carry) and is not touched here.
    local cheapest = ns.JunkRules.Cheapest(1)[1]
    if not cheapest then return end
    local _, _, quantity = GetLootSlotInfo(index)
    local sell = select(11, C_Item.GetItemInfo(itemID))
    if type(sell) ~= "number" or cheapest.value >= sell * (tonumber(quantity) or 1) then return end
    local bag, slot, name = cheapest.bag, cheapest.slot, cheapest.link
    C_Container.PickupContainerItem(bag, slot)
    local id = cursorItem()
    if id then DeleteCursorItem() end
    if GetCursorInfo() then ClearCursor() return end
    lastRoom.slot, lastRoom.link, lastRoom.time = index, link, now
    ns:Print(string.format(L["Incinerated %s to make room."], name or ""))
end

local roomHooked = setmetatable({}, { __mode = "k" })
local function roomClick(button)
    local element = button:GetParent()
    Inc.MakeRoom(element and element.GetSlotIndex and element:GetSlotIndex())
end
local function roomAcquired(a, b)
    local frame = (type(b) == "table" and b.Item) and b or a
    local item = type(frame) == "table" and frame.Item
    if not item or roomHooked[item] then return end
    roomHooked[item] = true
    item:HookScript("PreClick", roomClick)
end

-- The game lets an addon destroy an item only inside a real click (an event or a timer is not), one per click. The
-- Incinerate button on the Make Room Overlay is that click; Make Room also hooks the loot click. No world-click or
-- key listening: a key frame could swallow the player's keys.
local function startClickSweep()
    local box = _G.LootFrame and _G.LootFrame.ScrollBox
    if box and ScrollUtil and ScrollUtil.AddAcquiredFrameCallback then
        ScrollUtil.AddAcquiredFrameCallback(box, roomAcquired, Inc, true)
    end
end

-- The button --------------------------------------------------------------------------------------
local function tooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText(L["Junk Incinerator"], 1, 1, 1)
    GameTooltip:AddLine(L["Click it, then click an item, or drop an item on it. You are always asked first."], nil, nil, nil, true)
    local n = Inc.Count()
    if n > 0 then GameTooltip:AddLine(string.format(L["Marked for Destroy (%d)"], n), 0.5, 0.5, 0.5) end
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
-- the item. Its menu only carries the Marked for Destroy list.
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
local NUDGE_UP = 3   -- UI units, about 5 screen pixels
local function innerGlow(portrait)
    if portrait.organonGlow then return portrait.organonGlow end
    -- Blizzard draws the bag picture on the bag frame's PortraitContainer, which sits far above the button itself
    -- (level 401 against 3): the incinerator's frame goes above that, on the bag frame, over the button's place.
    local parent = (portrait.GetParent and portrait:GetParent()) or portrait
    if type(parent) ~= "table" or not parent.CreateTexture then parent = portrait end
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetAllPoints(portrait)
    local level = tonumber(portrait:GetFrameLevel()) or 1
    local container = parent.PortraitContainer
    if type(container) == "table" and container.GetFrameLevel then level = math.max(level, tonumber(container:GetFrameLevel()) or 0) end
    holder:SetFrameLevel(level + 5)
    holder:EnableMouse(false)
    -- the picture's own area is the bag's picture texture, so the oven lands exactly where the bag was drawn
    local pic = type(container) == "table" and (container.portrait or container.Portrait or container.Icon)
    if type(pic) ~= "table" or not pic.GetObjectType or pic:GetObjectType() ~= "Texture" then pic = nil end
    -- the picture is nudged up a little: the bag's own picture sits low in the ring for the oven's shape
    local function fit(texture, inset)
        inset = inset or 0
        if pic then
            texture:SetPoint("TOPLEFT", pic, "TOPLEFT", inset, NUDGE_UP - inset)
            texture:SetPoint("BOTTOMRIGHT", pic, "BOTTOMRIGHT", -inset, NUDGE_UP + inset)
        else texture:SetPoint("CENTER"); texture.fallback = true end
    end
    local function round(texture)
        local mask = holder.CreateMaskTexture and holder:CreateMaskTexture()
        if type(mask) == "table" then
            mask:SetAtlas("CircleMaskScalable")
            mask:SetAllPoints(texture)
            texture:AddMaskTexture(mask)
        end
    end
    -- the incinerator's picture over the bag's, round
    local oven = holder:CreateTexture(nil, "OVERLAY", nil, 5)
    oven:SetTexture(ICON)
    oven:SetTexCoord(0.1, 0.9, 0.1, 0.9)   -- past the icon's own dark border
    fit(oven)
    round(oven)
    oven:Hide()
    -- and the glow: only the picture's dark inner edge turns gold. A ring of small soft gold dots hugs the inside of the
    -- circle (the icon stays uncovered); they are placed once the picture's size is known, and it breathes while lit
    local glow = CreateFrame("Frame", nil, holder)
    glow:SetAllPoints(holder)
    glow:SetFrameLevel(holder:GetFrameLevel() + 1)
    glow:EnableMouse(false)
    glow.dots = {}
    local DOTS = 96   -- two rings of 48: a bright one on the very edge, a softer one just inside
    for i = 1, DOTS do
        local t = glow:CreateTexture(nil, "OVERLAY", nil, 6)
        t:SetBlendMode("ADD")
        if t.SetAtlas then t:SetAtlas("CircleMaskScalable") end
        t:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], i <= DOTS / 2 and 0.9 or 0.5)
        glow.dots[i] = t
    end
    function glow.Layout(width)
        local dot = width * 0.2
        local half = #glow.dots / 2
        for i, t in ipairs(glow.dots) do
            local outer = i <= half
            local n = outer and i - 1 or i - 1 - half
            local angle = n / half * 2 * math.pi
            local radius = width / 2 - dot * (outer and 0.4 or 0.85)
            t:ClearAllPoints()
            t:SetSize(dot, dot)
            t:SetPoint("CENTER", glow.oven, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
        end
    end
    glow:Hide()
    if glow.CreateAnimationGroup then
        local ok, group = pcall(glow.CreateAnimationGroup, glow)
        if ok and type(group) == "table" and group.CreateAnimation then
            local alpha = group:CreateAnimation("Alpha")
            if alpha and alpha.SetFromAlpha then
                alpha:SetFromAlpha(1); alpha:SetToAlpha(0.55); alpha:SetDuration(0.6)
                if group.SetLooping then group:SetLooping("BOUNCE") end
                glow.pulse = group
            end
        end
    end
    glow.oven = oven
    portrait.organonGlow = glow
    return glow
end

local function lightPortrait(portrait, on)
    local glow = innerGlow(portrait)
    if on then
        -- without the bag's picture to follow, sized from the button once it is laid out
        local oven = glow.oven
        if oven.fallback then
            local w = tonumber(portrait:GetWidth()) or 0
            if w < 8 then w = 76 end
            oven:SetSize(w * 0.9, w * 0.9)
        end
        local width = tonumber(oven:GetWidth()) or 0
        if width < 8 then width = (tonumber(portrait:GetWidth()) or 0) * 0.9 end
        if width < 8 then width = 68 end
        glow.Layout(width)
    end
    glow:SetShown(on and true or false)
    if glow.pulse then
        if on then glow.pulse:Play() else glow.pulse:Stop() end
    end
    glow.oven:SetShown(on and true or false)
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
        root:CreateButton(string.format(L["Marked for Destroyed items (%d)"], waiting), function() Inc.Sweep() end)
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

-- Diagnostic: "/organon bagbutton" prints what the bag portrait button reports; hold an item over the button you mean
-- and wait four seconds, and it also names what the mouse is really over. "light" forces the glow on for six seconds.
local function describe(frame)
    if type(frame) ~= "table" then return "nil" end
    local name = frame.GetDebugName and frame:GetDebugName() or (frame.GetName and frame:GetName()) or "?"
    local w = frame.GetWidth and frame:GetWidth()
    local h = frame.GetHeight and frame:GetHeight()
    return string.format("%s [%s] %sx%s shown=%s mouse=%s level=%s", tostring(name),
        frame.GetObjectType and frame:GetObjectType() or "?", tostring(w and math.floor(w) or "?"), tostring(h and math.floor(h) or "?"),
        tostring(frame.IsShown and frame:IsShown()), tostring(frame.IsMouseEnabled and frame:IsMouseEnabled()),
        tostring(frame.GetFrameLevel and frame:GetFrameLevel()))
end

local function diagnose(rest)
    local c = cfg() or {}
    ns:Print("incinerator enabled", tostring(c.enabled), "placement", tostring(Inc.Placement()), "portraitMode", tostring(portraitMode()),
        "carrying", tostring((cursorItem())))
    local shown = {}
    for _, frame in ipairs(bagFrames()) do
        if frame:IsShown() then
            shown[#shown + 1] = frame
            ns:Print("bag frame", describe(frame))
            ns:Print("  PortraitButton", describe(frame.PortraitButton), "hooked", tostring(frame.PortraitButton and frame.PortraitButton.organonIncinerator))
            ns:Print("  PortraitContainer", describe(frame.PortraitContainer))
            local c = frame.PortraitContainer
            local pic = type(c) == "table" and (c.portrait or c.Portrait or c.Icon)
            ns:Print("  bag picture texture", type(pic) == "table" and pic.GetObjectType and (pic:GetObjectType() .. " " .. math.floor(pic:GetWidth() or 0) .. "x" .. math.floor(pic:GetHeight() or 0)) or "not found (the oven is sized from the button)")
            local glow = frame.PortraitButton and frame.PortraitButton.organonGlow
            ns:Print("  glow", glow and ("exists shown=" .. tostring(glow:IsShown())) or "not made yet")
        end
    end
    if string.lower(rest or "") == "light" then
        for _, frame in ipairs(shown) do
            if frame.PortraitButton then lightPortrait(frame.PortraitButton, true) end
        end
        ns:Print("forced on for six seconds")
        C_Timer.After(6, function()
            for _, frame in ipairs(shown) do if frame.PortraitButton then lightPortrait(frame.PortraitButton, false) end end
        end)
        return
    end
    ns:Print("Hold an item over the bag button now; reading in 4 seconds.")
    C_Timer.After(4, function()
        local foci = GetMouseFoci and GetMouseFoci() or { GetMouseFocus and GetMouseFocus() }
        for i, f in ipairs(foci) do
            ns:Print("mouse is over", i, describe(f))
            local parent = f and f.GetParent and f:GetParent()
            if parent then ns:Print("  parent", describe(parent)) end
        end
        for _, frame in ipairs(shown) do
            local p = frame.PortraitButton
            if p then ns:Print("PortraitButton IsMouseOver", tostring(p.IsMouseOver and p:IsMouseOver()), "carrying", tostring((cursorItem()))) end
        end
    end)
end

function Inc.Start()
    if ns.commands then ns.commands.bagbutton = diagnose end
    Inc.RegisterPopups()
    ns:RegisterEvent("CURSOR_CHANGED", function()
        if armed and cursorItem() then Inc.Prompt() end
        -- the bag button stays lit only while an item is carried over it
        if not cursorItem() then
            for _, frame in ipairs(bagFrames and bagFrames() or {}) do
                if frame.PortraitButton and frame.PortraitButton.organonGlow then frame.PortraitButton.organonGlow:Hide(); frame.PortraitButton.organonGlow.oven:Hide(); local g = frame.PortraitButton.organonGlow; if g.pulse then g.pulse:Stop() end end
            end
        end
    end)
    startClickSweep()
    -- While an item is carried the bag button is watched every few frames: its own enter/leave scripts are not
    -- relied on, and the button is found afresh each time (the bag frames may be built after login).
    local watcher = CreateFrame("Frame")
    local lit = {}
    local function watch(elapsed)
        watcher.t = (watcher.t or 0) + (tonumber(elapsed) or 0)
        if watcher.t < 0.05 then return end
        watcher.t = 0
        local carrying = portraitMode() and cursorItem()
        for _, frame in ipairs(bagFrames()) do
            local portrait = frame.PortraitButton
            if portrait then
                Inc.HookPortrait(portrait)
                local over = carrying and frame:IsShown() and portrait.IsMouseOver and portrait:IsMouseOver() or false
                if over ~= (lit[portrait] or false) then
                    lit[portrait] = over
                    lightPortrait(portrait, over)
                end
            end
        end
    end
    ns:RegisterEvent("CURSOR_CHANGED", function()
        if portraitMode() and cursorItem() then watcher:SetScript("OnUpdate", watch)
        else
            watcher:SetScript("OnUpdate", nil)
            for portrait in pairs(lit) do lit[portrait] = nil; lightPortrait(portrait, false) end
        end
    end)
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
