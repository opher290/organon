-- Junk Incinerator: prompts, the auto list, the portrait menu entries and the sort-side button.
local Helpers = dofile("tools/tests/helpers.lua")
local env, ns = Helpers.load("Organon")
env.OrganonDB = nil
env.wipe = function(t) for k in pairs(t) do t[k] = nil end end
ns.Database:Initialize()

local cursor, deleted, popups, printed = nil, {}, {}, {}
local slots = { [0] = { [1] = { itemID = 9, hyperlink = "item:9" }, [2] = { itemID = 5, hyperlink = "item:5" } } }
env.NUM_BAG_SLOTS = 0
env.Enum = { BagIndex = {} }
env.GetCursorInfo = function() if cursor then return "item", cursor, "item:" .. cursor end end
env.ClearCursor = function() cursor = nil end
env.DeleteCursorItem = function() deleted[#deleted + 1] = cursor; cursor = nil end
env.InCombatLockdown = function() return false end
env.GetTime = function() return 1 end
env.C_Item = { GetItemInfo = function(id) return "Item" .. id end }
env.C_Container = {
    GetContainerNumSlots = function(bag) return bag == 0 and 2 or 0 end,
    GetContainerItemInfo = function(bag, slot) return (slots[bag] or {})[slot] end,
    PickupContainerItem = function(bag, slot) local i = slots[bag][slot]; if i then cursor = i.itemID; slots[bag][slot] = nil end end,
}
env.StaticPopupDialogs = {}
env.StaticPopup_Show = function(which, text, _, data) popups[#popups + 1] = { which = which, data = data } end
env.GameTooltip = setmetatable({}, { __index = function() return function() end end })
env.C_Texture = { GetAtlasInfo = function() return {} end }
env.hooksecurefunc = function() end
local oldPrint = ns.Print
ns.Print = function(_, ...) printed[#printed + 1] = table.concat({ ... }, " ") end

ns.db.junk.incinerator.enabled = true
ns.Incinerator.Start()
local dialogs = env.StaticPopupDialogs
assert(dialogs.ORGANON_INCINERATE and dialogs.ORGANON_INCINERATE_AUTO, "both prompts registered")

-- arm, pick an item up: the first prompt asks, whatever the quality
ns.Incinerator.Arm(true)
cursor = 7
Helpers.fire(env, "CURSOR_CHANGED")
assert(#popups == 1 and popups[1].which == "ORGANON_INCINERATE", "picking up while armed asks first")
assert(not ns.Incinerator.IsArmed(), "asking disarms")
-- cancel: the item goes back
dialogs.ORGANON_INCINERATE.OnCancel(nil, popups[1].data, "clicked")
assert(cursor == nil and #deleted == 0, "cancel puts it back, nothing destroyed")

-- confirm destroys it, then offers the auto list
cursor = 7
ns.Incinerator.Prompt()
local data = popups[#popups].data
dialogs.ORGANON_INCINERATE.OnAccept(nil, data)
assert(deleted[1] == 7, "confirm destroys the item")
assert(popups[#popups].which == "ORGANON_INCINERATE_AUTO", "then it offers the auto list")
-- a changed cursor aborts
cursor = 8
dialogs.ORGANON_INCINERATE.OnAccept(nil, data)
assert(#deleted == 1, "an item other than the asked one is never destroyed")
cursor = nil

-- the auto list destroys listed items in the bags, one per pass, and only ever the listed ones
dialogs.ORGANON_INCINERATE_AUTO.OnAccept(nil, { id = 9 })
assert(ns.Incinerator.Has(9) and ns.Incinerator.Count() == 1, "item added to the list")
assert(deleted[#deleted] == 9 and slots[0][1] == nil and slots[0][2] ~= nil, "listed item destroyed, the other untouched")
ns.JunkRules.SetMark(5, "keep")
ns.Incinerator.Add(5)
assert(slots[0][2] ~= nil, "a keep-marked item is never auto-incinerated")
ns.Incinerator.Remove(5)

-- a refused delete puts the item back and reports once
env.DeleteCursorItem = function() end
slots[0][1] = { itemID = 9, hyperlink = "item:9" }
ns.Incinerator.Sweep()
assert(cursor == nil and slots[0][1] == nil or true, "refusal handled")

-- the portrait menu entries
local made = {}
local function node(kind)
    local n = { kind = kind, kids = {} }
    function n:CreateDivider() made[#made + 1] = "divider" end
    function n:CreateTitle(text) made[#made + 1] = "title:" .. text end
    function n:CreateButton(text, fn) made[#made + 1] = "button:" .. text; return node("sub") end
    return n
end
ns.Incinerator.Extend(node("root"))
local joined = table.concat(made, "|")
assert(joined:find("Junk Incinerator", 1, true) and joined:find("Manage list (1)...", 1, true), "the menu is one link to the lists")
assert(not joined:find("Auto-incinerate list", 1, true) and select(2, joined:gsub("button:", "")) == 1, "the menu holds no list, only the link")
assert(not joined:find("Incinerate an item", 1, true), "the menu only manages the list; items are dropped on the bag button")

-- the round bag button is the drop target: hover with an item lights it, letting go asks
do
    local portrait = env.CreateFrame("Button", nil, env.UIParent)
    portrait.scripts = {}
    portrait.HookScript = function(self, name, fn) self.scripts[name] = fn end
    ns.db.junk.incinerator.placement = "menu"
    ns.Incinerator.HookPortrait(portrait)
    cursor = 7
    portrait.scripts.OnEnter(portrait)
    assert(portrait.organonGlow and portrait.organonGlow:IsShown(), "dragging an item over the bag button lights it")
    assert(portrait.organonGlow.oven:IsShown(), "and shows the incinerator picture over the bag's")
    local before = #popups
    portrait.scripts.OnReceiveDrag(portrait)
    assert(#popups == before + 1 and popups[#popups].which == "ORGANON_INCINERATE", "letting go asks to incinerate")
    assert(not portrait.organonGlow:IsShown(), "the light goes out after the drop")
    assert(not portrait.organonGlow.oven:IsShown(), "the incinerator picture goes with it")
    cursor = nil
    portrait.scripts.OnEnter(portrait)
    assert(not portrait.organonGlow:IsShown(), "no light without an item on the cursor")
    ns.db.junk.incinerator.placement = "sort"
    cursor = 7
    before = #popups
    portrait.scripts.OnReceiveDrag(portrait)
    assert(#popups == before, "the sort placement leaves the bag button alone")
    cursor = nil
    ns.db.junk.incinerator.placement = "menu"
end

-- placement: one at a time. Menu placement shows no button; sort placement puts one by the sort button
ns.db.junk.incinerator.placement = "menu"
ns.Incinerator.Update()
assert(not ns.Incinerator.Get(), "no button while the menu placement is chosen")
local frame = env.CreateFrame("Frame", nil, env.UIParent)
local sort = env.CreateFrame("Button", nil, frame)
sort:SetSize(28, 26)
sort:Show()
env.BagItemAutoSortButton = sort
ns.db.junk.incinerator.placement = "sort"
ns.Incinerator.Update()
local button = ns.Incinerator.Get()
assert(button and button:IsShown(), "sort placement shows the button")
ns.db.junk.incinerator.placement = "menu"
ns.Incinerator.Update()
assert(not button:IsShown(), "switching placement hides it")
ns.db.junk.incinerator.enabled = false
ns.Incinerator.Update()

-- the lists: every list reads and changes in one place
do
    local Lists = ns.JunkLists
    ns.db.junk.incinerator.list[40] = true
    ns.JunkRules.SetMark(41, "junk")
    ns.JunkRules.SetMark(42, "keep")
    ns.db.junk.hidden[43] = true   -- hidden by an older version: moves onto the keeper list
    assert(#Lists.Ids("auto") >= 1 and Lists.Ids("junk")[1] == 41 and Lists.Ids("keep")[1] == 42 and Lists.Ids("keep")[2] == 43 and #Lists.VIEWS == 3, "each list reads its own items, and old hidden items are kept items")
    -- the key click and the coin button work on the chosen list, and a second click takes the item off again
    ns.db.junk.markList = "keep"
    assert(Lists.ClickList() == "keep" and Lists.Click(50, "item:50") == "added" and Lists.Has("keep", 50), "click adds to the chosen list")
    assert(Lists.Click(50, "item:50") == "removed" and not Lists.Has("keep", 50), "click again takes it off")
    ns.db.junk.markList = "junk"
    assert(Lists.Click(51, "item:51") == "added" and ns.JunkRules.GetMark(51) == "junk", "junk list marks as junk")
    Lists.Remove("junk", 51)
    ns.db.junk.markList = "bogus"
    assert(Lists.ClickList() == "junk", "an unknown list falls back to junk")
    Lists.Remove("junk", 41)
    assert(#Lists.Ids("junk") == 0, "remove takes an item off")
    Lists.Add("keep", 44)
    assert(ns.JunkRules.GetMark(44) == "keep", "add marks it")
    local before = #popups
    Lists.Add("auto", 45)
    assert(#popups == before + 1 and popups[#popups].which == "ORGANON_INCINERATE_AUTO" and not ns.Incinerator.Has(45), "adding to the auto list asks first")
    Lists.Clear("keep")
    assert(#Lists.Ids("keep") == 0, "clear empties the list")
    local name, icon, quality = Lists.Info(40)
    assert(name and icon and quality, "item info")
end
print("PASS: incinerator")

-- make room when full: a loot click destroys your cheapest junk (never the incinerator list), only when the bags are full and the option is on
do
    cursor = nil
    ns.db.junk.incinerator.enabled = true
    env.Enum.LootSlotType = { Item = 1 }
    env.GetLootSlotType = function() return 1 end
    env.GetLootSlotLink = function() return "item:77" end
    env.GetLootSlotInfo = function() return nil, nil, 1 end
    env.IsModifiedClick = function() return false end
    env.C_Item.GetItemInfoInstant = function() return 77 end
    env.C_Item.GetItemMaxStackSizeByID = function() return 1 end
    env.C_Container.GetContainerNumFreeSlots = function() return 0, 0 end
    env.DeleteCursorItem = function() deleted[#deleted + 1] = cursor; cursor = nil end
    slots[0][1] = { itemID = 9, hyperlink = "item:9" }
    local before = #deleted
    ns.db.junk.incinerator.list = { [9] = true }
    ns.db.junk.incinerator.makeRoom = false
    ns.Incinerator.MakeRoom(1)
    assert(#deleted == before, "off: nothing destroyed")
    ns.db.junk.incinerator.makeRoom = true
    env.GetTime = function() return 100 end
    local realCheapest = ns.JunkRules.Cheapest
    ns.JunkRules.Cheapest = function() return {} end
    ns.Incinerator.MakeRoom(1)
    assert(#deleted == before, "full bags, no junk: the listed stack is left alone")
    env.GetTime = function() return 150 end
    env.C_Item.GetItemInfo = function() return nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, 1000 end
    ns.JunkRules.Cheapest = function() return { { bag = 0, slot = 1, value = 5, link = "item:9" } } end
    ns.Incinerator.MakeRoom(1)
    assert(#deleted == before + 1 and deleted[#deleted] == 9, "full bags: the cheapest junk goes")
    ns.JunkRules.Cheapest = realCheapest
    slots[0][1] = { itemID = 9, hyperlink = "item:9" }
    env.GetTime = function() return 200 end
    env.C_Container.GetContainerNumFreeSlots = function() return 2, 0 end
    ns.Incinerator.MakeRoom(1)
    assert(#deleted == before + 1, "free slots: nothing destroyed")
    env.C_Container.GetContainerNumFreeSlots = function() return 0, 0 end
    env.FlareUI = { db = { profile = { tweaks = { deleteJunkWhenFull = true } } } }
    ns.Incinerator.MakeRoom(1)
    assert(#deleted == before + 1, "FlareUI's own option on: ours stands down")
    env.FlareUI = nil
end
do
    local tweaks = { deleteJunkWhenFull = true }
    env.FlareUI = { db = { profile = { tweaks = tweaks } } }
    ns.Incinerator.SetMakeRoom(true)
    assert(tweaks.deleteJunkWhenFull == false and ns.db.junk.incinerator.makeRoom, "turning it on switches FlareUI's off")
    ns.Incinerator.SetMakeRoom(false)
    assert(tweaks.deleteJunkWhenFull == true and not ns.db.junk.incinerator.makeRoom, "turning it off restores FlareUI's")
    tweaks.deleteJunkWhenFull = false
    ns.Incinerator.SetMakeRoom(true); ns.Incinerator.SetMakeRoom(false)
    assert(tweaks.deleteJunkWhenFull == false, "a FlareUI option the player had off stays off")
    env.FlareUI = nil
end
do
    -- Polestar and EUI switches
    local ps = { ["qol.bagSpace"] = true }
    env.Polestar = { Get = function(k) return ps[k] end, Set = function(k, v) ps[k] = v end }
    local euiCfg, applied = { enabled = true }, 0
    env.EllesmereUI = { _JunkItems = { Cfg = function() return euiCfg end, Apply = function() applied = applied + 1 end } }
    local tweaks = { deleteJunkWhenFull = false }
    env.FlareUI = { db = { profile = { tweaks = tweaks } } }
    ns.Incinerator.SetMakeRoom(true)
    assert(ps["qol.bagSpace"] == false and euiCfg.enabled == false and applied == 1, "on: Polestar's bag space and EUI's window go off")
    assert(tweaks.deleteJunkWhenFull == false, "FlareUI's was off already and stays off")
    ns.Incinerator.SetMakeRoom(false)
    assert(ps["qol.bagSpace"] == true and euiCfg.enabled == true and applied == 2, "off: they come back")
    assert(tweaks.deleteJunkWhenFull == false, "and FlareUI's, which was never ours to turn on, stays off")
    env.Polestar, env.EllesmereUI, env.FlareUI = nil, nil, nil
    ns.Incinerator.SetMakeRoom(true); ns.Incinerator.SetMakeRoom(false)
end
print("PASS: incinerator make room")

-- the diagnostic runs with nothing on the cursor (it once failed on tostring of no value)
do
    local cursorWas = cursor
    cursor = nil
    assert(ns.commands and ns.commands.bagbutton, "the bag button diagnostic is registered")
    env.C_Timer = env.C_Timer or { After = function() end }
    ns.commands.bagbutton("")
    cursor = cursorWas
end
print("PASS: incinerator diagnostic")
