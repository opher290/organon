-- Organon: the Junk Incinerator's item lists, one place to read and change them (the Lists block on the Bags &
-- Looting page uses this; the bag menu only links there).
--   auto    destroyed the moment they reach the bags (Incinerator)
--   junk    marked as junk: always listed in the Junk window
--   keep    marked to keep: never listed, never destroyed (a middle click in the window adds to it too)
local _, ns = ...
local L = ns.L

local Lists = {}
ns.JunkLists = Lists

Lists.VIEWS = {
    { id = "auto", label = L["Marked for Destroy"] },
    { id = "junk", label = L["Marked for Vendor"] },
    { id = "keep", label = L["Marked for Keepsake"] },
}

local function settings() return ns.db and ns.db.junk end

function Lists.Name(id)
    local name = C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(id)
    return name or ("item:" .. id)
end

-- name, icon, quality of an item (the name is "item:123" until the game has it)
function Lists.Info(id)
    local name, _, quality = nil, nil, nil
    if C_Item and C_Item.GetItemInfo then name, _, quality = C_Item.GetItemInfo(id) end
    local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)
    if not name and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
    return name or ("item:" .. id), icon or "Interface\\Icons\\INV_Misc_QuestionMark", quality or 1
end

-- item ids in the list, by name
function Lists.Ids(view)
    local s = settings()
    local ids = {}
    if not s then return ids end
    if view == "auto" then
        for id in pairs(s.incinerator.list) do ids[#ids + 1] = id end
    elseif view == "junk" or view == "keep" then
        ns.JunkRules.Migrate()
        for id, mark in pairs(s.marks) do if mark == view then ids[#ids + 1] = id end end
    end
    table.sort(ids, function(a, b)
        local x, y = Lists.Name(a), Lists.Name(b)
        if x ~= y then return x < y end
        return a < b
    end)
    return ids
end

function Lists.Count(view) return #Lists.Ids(view) end

function Lists.Remove(view, id)
    local s = settings()
    if not s then return end
    if view == "auto" then ns.Incinerator.Remove(id)
    elseif view == "junk" or view == "keep" then
        if s.marks[id] == view then ns.JunkRules.SetMark(id, nil) end
    end
    if ns.JunkWindow then ns.JunkWindow.Refresh() end
end

-- Adding to the auto list asks first (it destroys items); the others just add.
function Lists.Add(view, id, link)
    if type(id) ~= "number" then return false end
    if view == "auto" then
        if ns.Incinerator.Has(id) or not StaticPopup_Show then return false end
        StaticPopup_Show("ORGANON_INCINERATE_AUTO", link or Lists.Name(id), nil, { id = id, link = link })
        return true
    elseif view == "junk" or view == "keep" then
        ns.JunkRules.SetMark(id, view)
    end
    if ns.JunkWindow then ns.JunkWindow.Refresh() end
    return true
end

function Lists.Label(view)
    for _, v in ipairs(Lists.VIEWS) do if v.id == view then return v.label end end
    return tostring(view)
end

-- Is the item on this list?
function Lists.Has(view, id)
    local s = settings()
    if not s then return false end
    if view == "auto" then return s.incinerator.list[id] ~= nil end
    return s.marks[id] == view
end

-- The key click and the coin button: put the item on the list, or take it off if it is already there.
-- Returns "added", "removed", or "asked" (the Marked for Destroy list asks before it takes an item).
function Lists.Toggle(view, id, link)
    if type(id) ~= "number" then return nil end
    if Lists.Has(view, id) then
        Lists.Remove(view, id)
        return "removed"
    end
    local ok = Lists.Add(view, id, link)
    if not ok then return nil end
    return view == "auto" and "asked" or "added"
end

-- Which list the key click and the coin button work on (Lists section of the settings page).
function Lists.ClickList()
    local s = settings()
    local view = s and s.markList
    for _, v in ipairs(Lists.VIEWS) do if v.id == view then return view end end
    return "junk"
end

function Lists.Click(id, link)
    local view = Lists.ClickList()
    local name = link or Lists.Name(id)
    local result = Lists.Toggle(view, id, link)
    if result == "added" then ns:Print(string.format(L["Added %s to %s."], name, Lists.Label(view)))
    elseif result == "removed" then ns:Print(string.format(L["Removed %s from %s."], name, Lists.Label(view))) end
    return result
end

function Lists.Clear(view)
    for _, id in ipairs(Lists.Ids(view)) do Lists.Remove(view, id) end
end
