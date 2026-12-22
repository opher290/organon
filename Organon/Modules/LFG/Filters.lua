-- Organon: Looking for Group filter state (what the player picked). It only stores and counts the choices;
-- the places that show them (gear menu, later the inline bars) and the code that applies them live elsewhere.
local _, ns = ...

local Filters = {}
ns.LFGFilters = Filters

local function store()
    ns.db.lfg = ns.db.lfg or {}
    return ns.db.lfg
end

-- nil means "All". (No language filter: Forever's search sends none and results carry no language.)
function Filters.GetPlaystyle() return store().playstyle end

function Filters.SetPlaystyle(value)
    store().playstyle = value
    Filters.Changed()
end

-- Group filters: which of these are ticked. Each one narrows the list further.
Filters.GROUP_KEYS = { "tankAvailable", "healerAvailable", "damageAvailable", "hasTank", "hasHealer", "noBosses" }

function Filters.GetGroup(key)
    local group = store().group
    return group ~= nil and group[key] == true
end

function Filters.SetGroup(key, value)
    store().group = store().group or {}
    store().group[key] = value and true or nil
    Filters.Changed()
end

function Filters.GroupCount()
    local count = 0
    for _, key in ipairs(Filters.GROUP_KEYS) do
        if Filters.GetGroup(key) then count = count + 1 end
    end
    return count
end

-- Player filters: roles ticked (a player must offer at least one) and classes switched off (all on by default).
Filters.PLAYER_ROLES = { "tank", "healer", "damage" }
Filters.CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

function Filters.GetPlayerRole(key)
    local roles = store().playerRoles
    return roles ~= nil and roles[key] == true
end

function Filters.SetPlayerRole(key, value)
    store().playerRoles = store().playerRoles or {}
    store().playerRoles[key] = value and true or nil
    Filters.Changed()
end

function Filters.ClassEnabled(class)
    local off = store().classesOff
    return not (off and off[class])
end

function Filters.SetClass(class, enabled)
    store().classesOff = store().classesOff or {}
    store().classesOff[class] = (not enabled) and true or nil
    Filters.Changed()
end

function Filters.SetAllClasses(enabled)
    store().classesOff = {}
    if not enabled then
        for _, class in ipairs(Filters.CLASSES) do store().classesOff[class] = true end
    end
    Filters.Changed()
end

function Filters.ClassesRestricted()
    for _, class in ipairs(Filters.CLASSES) do
        if not Filters.ClassEnabled(class) then return true end
    end
    return false
end

function Filters.PlayerCount()
    local count = 0
    for _, key in ipairs(Filters.PLAYER_ROLES) do
        if Filters.GetPlayerRole(key) then count = count + 1 end
    end
    if Filters.ClassesRestricted() then count = count + 1 end
    return count
end

function Filters.Count()
    local count = Filters.GroupCount() + Filters.PlayerCount()
    if store().playstyle ~= nil then count = count + 1 end
    return count
end

function Filters.Reset()
    local db = store()
    db.playstyle = nil
    db.group = nil
    db.playerRoles = nil
    db.classesOff = nil
    Filters.Changed()
end

-- Things that show or apply the filters ask to hear about changes.
local listeners = {}
function Filters.OnChanged(fn) table.insert(listeners, fn) end
function Filters.Changed()
    for i = 1, #listeners do
        local ok, err = pcall(listeners[i])
        if not ok then geterrorhandler()(err) end
    end
end
