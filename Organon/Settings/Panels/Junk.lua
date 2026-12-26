-- Organon: the Junk page. Off until the player turns it on.
-- Each option's Info Panel shows a live preview (Settings/Preview.lua) of what it changes, drawn from Blizzard
-- icons and plain colour, and follows the option's current value.
local _, ns = ...
local L = ns.L
local P = ns.Preview

local ICON = "Interface\\Icons\\"
local GOLD = { 1, 0.82, 0 }
local RED = { 1, 0.3, 0.3 }
local GREY = { 0.62, 0.62, 0.62 }
local CELL, GAP = 36, 6

local THREE = {
    { icon = "INV_Misc_Bone_HumanSkull_01", price = "12c" },
    { icon = "INV_Misc_Bone_ElfSkull_01", price = "45c" },
    { icon = "INV_Misc_Rune_01", price = "1s 20c" },
}
local SIX = {
    THREE[1], THREE[2], THREE[3],
    { icon = "INV_Misc_Bone_Skull_02", price = "2s" },
    { icon = "INV_Misc_Gear_01", price = "3s 5c" },
    { icon = "INV_Misc_Rune_02", price = "5s" },
}

local function atlasExists(name)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name)
end

-- one stack of the window, drawn once on its frame: an orb in the FlareUI look, an action-bar slot otherwise
local function buildSlot(slot)
    slot.built = true
    slot.icon = slot:CreateTexture(nil, "ARTWORK")
    slot.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    slot.red = slot:CreateTexture(nil, "OVERLAY")
    slot.red:SetColorTexture(1, 0.1, 0.1, 0.45)
    if ns.Appearance and ns.Appearance.UsesFlareUILook() then
        ns.Orb.Dress(slot, CELL, { slot.icon, slot.red })
        return
    end
    local back = slot:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    if atlasExists("UI-HUD-ActionBar-IconFrame-Background") then back:SetAtlas("UI-HUD-ActionBar-IconFrame-Background")
    else back:SetColorTexture(0, 0, 0, 0.5) end
    slot.icon:SetPoint("TOPLEFT", 2, -2)
    slot.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    slot.red:SetPoint("TOPLEFT", 2, -2)
    slot.red:SetPoint("BOTTOMRIGHT", -2, 2)
    local art = slot:CreateTexture(nil, "OVERLAY", nil, 1)
    art:SetAllPoints()
    if atlasExists("UI-HUD-ActionBar-IconFrame") then art:SetAtlas("UI-HUD-ActionBar-IconFrame")
    else art:SetColorTexture(0.65, 0.49, 0.27, 0.5) end
end

-- the Junk window in miniature: a bare row of slots with their prices under them. stacks = { { icon, price,
-- armed }, ... }. Draws centred at y and returns the y under it.
local function slots(canvas, id, y, stacks)
    local total = #stacks * CELL + (#stacks - 1) * GAP
    local x0 = math.floor((canvas.width - total) / 2)
    for i, stack in ipairs(stacks) do
        local x = x0 + (i - 1) * (CELL + GAP)
        local slot = canvas:Object(id .. i, "Frame")
        slot:SetSize(CELL, CELL)
        slot:SetPoint("TOPLEFT", canvas.frame, "TOPLEFT", x, -y)
        if not slot.built then buildSlot(slot) end
        slot.icon:SetTexture(ICON .. stack.icon)
        slot.red:SetShown(stack.armed == true)
        canvas:Text(id .. i .. ".price", stack.price, x + CELL / 2, y + CELL + 3, "small", GOLD, "CENTER")
    end
    return y + CELL + 20
end

local function armed(stack) return { icon = stack.icon, price = stack.price, armed = true } end

local function firstOf(list, count)
    local out = {}
    for i = 1, math.min(count, #list) do out[i] = list[i] end
    return out
end

-- a plate like the game's tooltip, for the marking preview
local function plate(canvas, id, y, h)
    canvas:Fill(id .. ".bg", 0, y, canvas.width, h, 0.02, 0.02, 0.02, 0.94)
    canvas:Outline(id .. ".edge", 0, y, canvas.width, h, 0.30, 0.27, 0.22, 1)
end

local previews = {}

previews.window = P.New(function(canvas) return slots(canvas, "s", 4, THREE) + 4 end)

previews.white = P.New(function(canvas)
    return slots(canvas, "s", 4, { THREE[1], { icon = "INV_Misc_Rune_01", price = "3s" }, armed({ icon = "INV_Misc_Rune_02", price = "5s" }) }) + 4
end)

previews.confirm = P.New(function(canvas)
    return slots(canvas, "s", 4, { THREE[1], THREE[2], armed(THREE[3]) }) + 4
end)

previews.oneClick = P.New(function(canvas)
    local white = (ns.db.junk.oneClickQuality or 0) >= 1
    local last = { icon = "INV_Misc_Rune_01", price = "1s 20c", armed = not white }
    return slots(canvas, "s", 4, { THREE[1], last }) + 4
end)

previews.auction = P.New(function(canvas)
    canvas:Text("note", L["Auctionator"], canvas.width / 2, 4, "heading", GOLD, "CENTER")
    return slots(canvas, "s", 24, { { icon = "INV_Misc_Bone_HumanSkull_01", price = "12c" },
        { icon = "INV_Misc_Bone_ElfSkull_01", price = "45c" }, { icon = "INV_Misc_Rune_01", price = "2g 5s" } }) + 4
end)

previews.makeRoom = P.New(function(canvas)
    plate(canvas, "tip", 4, 48)
    canvas:Text("loot", L["Looting: Linen Cloth"], 8, 11, "heading", { 1, 1, 1 })
    canvas:Text("state", L["Bags full"], 8, 30, "small", RED)
    canvas:Text("chat", "|cff4fb3ffOrganon|r: " .. string.format(L["Incinerated %s to make room."], L["Frayed Cloak"]), 0, 62, "small", { 1, 1, 1 })
    return 80
end)

previews.mark = P.New(function(canvas)
    plate(canvas, "tip", 4, 48)
    canvas:Text("name", L["Frayed Cloak"], 8, 11, "heading", { 1, 1, 1 })
    canvas:Text("state", L["Marked as junk"], 8, 30, "small", RED)
    canvas:Text("chat", "|cff4fb3ffOrganon|r: " .. string.format(L["%s marked as junk."], L["Frayed Cloak"]), 0, 62, "small", { 1, 1, 1 })
    return 80
end)

previews.markKey = P.New(function(canvas)
    canvas:Text("key", ns.JunkWindow.MarkKey().label, canvas.width / 2, 8, "title", GOLD, "CENTER")
    return 36
end)

-- FlareUI's bag-slot orbs down the left edge with the coin button under the last one
previews.markButton = P.New(function(canvas)
    local size = 34
    local column = canvas:Object("column", "Frame")
    column:SetSize(size, size * 4)
    column:SetPoint("TOP", canvas.frame, "TOP", 0, -4)
    if not column.built then
        column.built = true
        for i = 1, 3 do
            local orb = CreateFrame("Frame", nil, column)
            orb:SetSize(size, size)
            orb:SetPoint("TOP", column, "TOP", 0, -(i - 1) * size)
            local icon = orb:CreateTexture(nil, "ARTWORK")
            icon:SetTexture(ICON .. "INV_Misc_Bag_08")
            ns.Orb.Dress(orb, size, { icon })
        end
        local mark = ns.JunkMarkButton.Create(column, size)
        mark:SetPoint("TOP", column, "TOP", 0, -3 * size)
        mark:EnableMouse(false)
    end
    return size * 4 + 8
end)

-- the round bag button lit as an item is dragged over it, and the menu under it that holds the list
previews.incMenu = P.New(function(canvas)
    local size = 40
    local portrait = canvas:Object("portrait", "Frame")
    portrait:SetSize(size, size)
    portrait:SetPoint("TOP", canvas.frame, "TOP", 0, -4)
    if not portrait.built then
        portrait.built = true
        local icon = portrait:CreateTexture(nil, "ARTWORK")
        icon:SetTexture(ICON .. "INV_Misc_Bag_08")
        ns.Orb.Dress(portrait, size, { icon })
        portrait.glow = ns.Incinerator.CreateRing(portrait, size, size)
    end
    portrait.glow:Show()
    canvas:Text("hint", L["Drop an item here"], canvas.width / 2, 50, "small", GOLD, "CENTER")
    local rows = {
        { text = L["Backpack"], kind = "submenu" }, { text = L["Bag 1"], kind = "submenu" },
        { kind = "divider" }, { text = L["Convert to separate bags"], kind = "button" },
    }
    rows[#rows + 1] = { kind = "divider" }
    rows[#rows + 1] = { text = string.format(L["Manage list (%d)..."], ns.Incinerator.Count()), kind = "button", hot = true }
    return P.Menu(canvas, "inc", 68, { title = L["Junk Incinerator"], width = 230, rows = rows }) + 4
end)

-- the search box with the incinerator and the sort button to its right
previews.incSort = P.New(function(canvas)
    local y = 8
    canvas:Fill("search", 0, y, canvas.width - 70, 20, 0.05, 0.05, 0.05, 1)
    canvas:Outline("search.edge", 0, y, canvas.width - 70, 20, 0.35, 0.3, 0.25, 1)
    canvas:Text("search.text", L["Search"], 24, y + 4, "small", { 0.5, 0.5, 0.5 })
    local holder = canvas:Object("btns", "Frame")
    holder:SetSize(66, 26)
    holder:SetPoint("TOPRIGHT", canvas.frame, "TOPRIGHT", 0, -(y - 3))
    if not holder.built then
        holder.built = true
        local inc = ns.Incinerator.CreateButton(holder, 28, 26)
        inc:SetPoint("LEFT", holder, "LEFT", 0, 0)
        inc:EnableMouse(false)
        local sort = CreateFrame("Frame", nil, holder)
        sort:SetSize(28, 26)
        sort:SetPoint("RIGHT", holder, "RIGHT", 0, 0)
        local art = sort:CreateTexture(nil, "ARTWORK")
        art:SetAllPoints()
        if atlasExists("bags-button-autosort-up") then art:SetAtlas("bags-button-autosort-up") end
        local broom = sort:CreateTexture(nil, "OVERLAY")
        broom:SetSize(17, 16)
        broom:SetPoint("CENTER")
        broom:SetTexture("Interface\\Icons\\INV_Misc_Broom_01")
    end
    return y + 36
end)

-- follows the chosen placement
previews.incPlace = P.New(function(canvas)
    if ns.Incinerator.Placement() == "sort" then return previews.incSort.draw(canvas) end
    return previews.incMenu.draw(canvas)
end)

-- the lists in miniature: the first rows of the chosen list, else a sample
previews.lists = P.New(function(canvas)
    local sample = { { "INV_Misc_Cape_01", "Frayed Cloak" }, { "INV_Misc_Pelt_Wolf_01", "Torn Rat Tail" }, { "INV_Spear_01", "Crude Spear" } }
    local y, rowH = 4, 30
    local bodyH = 3 * rowH + 4
    canvas:Fill("back", 0, y, canvas.width, bodyH, 0.03, 0.025, 0.02, 0.75)
    canvas:Outline("back.edge", 0, y, canvas.width, bodyH, 0.65, 0.49, 0.27, 0.8)
    for i, row in ipairs(sample) do
        local ry = y + 2 + (i - 1) * rowH
        canvas:Fill("plate" .. i, 2, ry, canvas.width - 12, rowH - 1, 0.05, 0.04, 0.03, 0.55)
        canvas:Fill("rule" .. i, 2, ry + rowH - 1, canvas.width - 12, 1, 0.45, 0.33, 0.19, 0.35)
        local holder = canvas:Object("icon" .. i, "Frame")
        holder:SetSize(22, 22)
        holder:SetPoint("TOPLEFT", canvas.frame, "TOPLEFT", 12, -(ry + 4))
        if not holder.built then
            holder.built = true
            holder.tex = holder:CreateTexture(nil, "ARTWORK")
            holder.tex:SetAllPoints()
            holder.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        end
        holder.tex:SetTexture(ICON .. row[1])
        canvas:Outline("icon" .. i .. ".edge", 11, ry + 3, 24, 24, 0.65, 0.49, 0.27, 0.9)
        canvas:Text("name" .. i, row[2], 44, ry + 9, "small", { 1, 1, 1 })
        canvas:Text("x" .. i, "x", canvas.width - 22, ry + 8, "heading", { 0.85, 0.25, 0.25, 0.6 }, "RIGHT")
    end
    local zy = y + bodyH + 8
    canvas:Fill("zone", 0, zy, canvas.width - 100, 28, 0.05, 0.04, 0.03, 0.8)
    canvas:Outline("zone.edge", 0, zy, canvas.width - 100, 28, 0.45, 0.33, 0.19, 0.9)
    canvas:Text("zone.text", "+  " .. L["Drop an item here to add it"], (canvas.width - 100) / 2, zy + 8, "small", { 0.7, 0.62, 0.45 }, "CENTER")
    return zy + 36
end)

local function on() return ns.db.junk.enabled == true end
local function off() return not on() end

ns.SettingsUI.AddPage(L["Bags & Looting"], function(content)
    local stack = ns.Widgets.Stack(content, { x = 8, y = -8 })
    local needsWindow = L["Make Room Overlay"]

    stack:Section(L["Make Room"])
    stack:Checkbox(L["Make Room Overlay"],
        function() return on() end,
        function(value)
            ns.db.junk.enabled = value; ns.JunkWindow.Refresh(); ns.JunkMarkButton.Place()
            ns.Incinerator.SetMakeRoom(value)
        end, true, {
            desc = L["Helps you clear space fast. An overlay lists your cheapest junk (grey items, and anything on the Marked as junk list):\n* Ctrl + Left Click: delete a stack\n* Ctrl + Left Click twice: delete a white item or one on the Marked as junk list\n* Middle Click: add it to Marked to keep\nWith your bags full, a click in the loot window first destroys the cheapest of that junk, only if it is worth less than the loot. This is separate from the incinerator and works without it. Turning it on switches off the other addons' junk deleting that you have, and turning it off switches them back on:\n* FlareUI: Delete Junk When Full\n* Polestar: Bag space\n* EllesmereUI: Junk Items window\nMove and shape the overlay in `Edit Mode`: scale, icon size, spacing, growth, visibility and fading."],
            tip = L["Use this instead of FlareUI's Delete Junk When Full: it knows your Marked as junk and Marked to keep lists."],
            default = L["Off"], preview = previews.window,
        })
    stack:Paragraph(L["Scale, icon size, spacing, growth, visibility and fading are in Edit Mode, in the window's own settings."])

    stack:Checkbox(L["Include white items"],
        function() return ns.db.junk.includeWhite == true end,
        function(value) ns.db.junk.includeWhite = value; ns.JunkWindow.Refresh() end, on, {
            desc = L["List every white item, not only the ones on the Marked as junk list. It still takes two Ctrl + Left Clicks to delete one. Green and better are never listed."],
            default = L["Off"], needs = needsWindow, isDisabled = off, preview = previews.white, child = true, half = true,
        })
    stack:Checkbox(L["Use Auctionator prices"],
        function() return ns.db.junk.useAuctionPrice == true end,
        function(value) ns.db.junk.useAuctionPrice = value; ns.JunkWindow.Refresh() end,
        function() return on() and ns.JunkRules.HasAuctionator() end, {
            desc = L["Values each stack at Auctionator's last scanned auction price, even when it is below the vendor's, so the least valuable junk comes first. Auctionator's vendor prices are used too. Soulbound items and items never scanned keep their vendor price."],
            default = L["Off"], needs = "Auctionator", child = true, half = true,
            isDisabled = function() return not (on() and ns.JunkRules.HasAuctionator()) end, preview = previews.auction,
        })
    stack:Dropdown(L["Delete on one click"],
        { { id = 0, label = L["Grey items"] }, { id = 1, label = L["Grey and white items"] } },
        function() return ns.db.junk.oneClickQuality or 0 end,
        function(value) ns.db.junk.oneClickQuality = value; ns.JunkWindow.Refresh() end, on, {
            desc = L["Items up to this quality go on one Ctrl + Left Click. Anything above it turns red on the first click and goes on the second."],
            default = L["Grey items"], needs = needsWindow, isDisabled = off, preview = previews.oneClick, child = true,
        })
    if not ns.JunkRules.HasAuctionator() then stack:Paragraph(L["Auctionator is not loaded, so prices come from the vendor."]) end
    stack:Row(L["Confirming a white item"], L["Ctrl + Click twice"], {
        child = true,
        desc = L["Grey items go on one Ctrl + Left Click. A white item, or one on the Marked as junk list, turns red on the first click and goes on the second."],
        preview = previews.confirm,
    })
    stack:Paragraph(L["Quest items, equipment-set items and anything above white quality are never listed."])

    stack:Section(L["Incinerator"])
    stack:Checkbox(L["Show incinerator"],
        function() return ns.Incinerator.Enabled() end,
        function(value) ns.db.junk.incinerator.enabled = value; ns.Incinerator.Update() end, true, {
            desc = L["For items you never want to carry, not even to vendor. Destroy an item on purpose, always after a confirmation, whatever its quality:\n* Drop an item on the incinerator, or click it then click an item\n* After confirming, it offers to add the item to the `auto-incinerate list`, destroyed on your next click"],
            tip = L["Right-click the button or press Escape to cancel a pick."],
            default = L["Off"], preview = previews.incPlace,
        })
    stack:Dropdown(L["Incinerator placement"], ns.Incinerator.PLACEMENTS,
        function() return ns.Incinerator.Placement() end,
        function(value) ns.db.junk.incinerator.placement = value; ns.Incinerator.Update() end,
        function() return ns.Incinerator.Enabled() end, {
            desc = L["Where you reach it. Only one shows at a time:\n* Bag portrait menu: drag an item onto the round bag button, or pick it up with a left click and click the bag button, it lights up either way and you are asked; its menu links to the auto-incinerate list on this page\n* Beside the sort button: a button in the sort button's style, click it then click an item, or drop one on it"],
            default = L["Bag portrait menu"], needs = L["Show incinerator"], child = true,
            isDisabled = function() return not ns.Incinerator.Enabled() end,
            preview = previews.incPlace,
        })

    stack:Section(L["Lists"])
    stack:Checkbox(L["Add to lists with a key click"],
        function() return ns.db.junk.markClick == true end,
        function(value) ns.db.junk.markClick = value end, on, {
            desc = L["Hold the keys and click an item in your bags, loot or a chat link to put it on the list chosen below. Clicking it again takes it off. Lists are shared by all your characters."],
            default = L["Off"], needs = needsWindow, isDisabled = off, preview = previews.mark, child = true,
        })
    local clickLists = {}
    for _, view in ipairs(ns.JunkLists.VIEWS) do clickLists[#clickLists + 1] = { id = view.id, label = view.label } end
    stack:Dropdown(L["List the click adds to"], clickLists,
        function() return ns.JunkLists.ClickList() end,
        function(value) ns.db.junk.markList = value end,
        function() return on() and ns.db.junk.markClick == true end, {
            desc = L["Which list the key click, and the coin button on FlareUI's bags, put an item on. Clicking an item that is already on it takes it off again:\n* Marked as junk: for auto-vendoring\n* Marked to keep: never offered by Make Room Overlay, never destroyed\n* Auto-incinerate: destroyed on your next click, you are asked first"],
            default = L["Marked as junk"], needs = L["Add to lists with a key click"],
            isDisabled = function() return not (on() and ns.db.junk.markClick == true) end, preview = previews.mark, child = 2,
        })
    local keys = {}
    for _, key in ipairs(ns.JunkWindow.MARK_KEYS) do keys[#keys + 1] = { id = key.id, label = key.label } end
    stack:Dropdown(L["Keys for the list click"], keys,
        function() return ns.JunkWindow.MarkKey().id end,
        function(value) ns.db.junk.markKey = value end,
        function() return on() and ns.db.junk.markClick == true end, {
            desc = L["The keys you hold for the list click above. Pick another set when the default clashes with another addon."],
            default = L["Ctrl + Alt + Click"], needs = L["Add to lists with a key click"],
            isDisabled = function() return not (on() and ns.db.junk.markClick == true) end, preview = previews.markKey, child = 2,
        })
    stack:Checkbox(L["List button on FlareUI's bags"],
        function() return ns.db.junk.markButton == true end,
        function(value) ns.db.junk.markButton = value; ns.JunkMarkButton.Place() end,
        function() return on() and _G.FlareUI ~= nil end, {
            desc = L["A round coin button under FlareUI's bag-slot orbs. Pick an item up and click it to put it on the same list as the key click, or take it off if it is already there."],
            default = L["Off"], needs = "FlareUI",
            isDisabled = function() return not (on() and _G.FlareUI ~= nil) end, preview = previews.markButton, child = true,
        })

    local listView = ns.JunkLists.VIEWS[1].id
    local viewItems = {}
    for _, view in ipairs(ns.JunkLists.VIEWS) do viewItems[#viewItems + 1] = { id = view.id, label = view.label } end
    stack:Tabs(viewItems,
        function() return listView end,
        function(value) listView = value end, {
            title = L["Lists"],
            desc = L["Your item lists, in one place:\n* Auto-incinerate: destroyed on your next click\n* Marked as junk: always listed, for auto-vendoring\n* Marked to keep: never listed, never destroyed (a middle click in the overlay adds one too)"],
            tip = L["Drop an item on the box under the list to add it. Take one off with its red cross."],
            default = L["Auto-incinerate"], preview = previews.lists,
        })
    ns.ItemList.Add(stack, {
        rows = 8,
        ids = function() return ns.JunkLists.Ids(listView) end,
        info = ns.JunkLists.Info,
        remove = function(id) ns.JunkLists.Remove(listView, id) end,
        add = function(id, link) ns.JunkLists.Add(listView, id, link) end,
        clear = function() ns.JunkLists.Clear(listView) end,
        emptyText = L["Nothing in this list yet."],
    })
    stack:EndSection()
end, L["Interface"], "Interface\\Icons\\INV_Misc_Bag_10", L["Junk detection and the incinerator for your bags."])
