local ADDON_NAME, ns = ...
local L = ns.L

--------------------------------------------------
-- CORE
-- Organon's namespace, saved settings and module start-up. Organon loads beside FlareUI and never
-- writes to FlareUI's files or saved variables: deleting it leaves FlareUI exactly as it was.
-- Settings live in Organon_DB.profile, keyed the way FlareUI's ns.db.profile is, so a feature's
-- settings can move upstream unchanged.
--------------------------------------------------
ns.modules = {}
ns.moduleOrder = {}

-- Every option starts off: nothing changes for a player who doesn't opt in
ns.DEFAULTS = {
    profile = {
        cooldownmanager = {
            hideMounted = false,
            hideOutOfCombat = false,
        },
    },
}

-- A module: ns.RegisterModule("CooldownManagerHide", M). It may have ShouldLoad() and Init(),
-- called once at login, and Refresh(), called when one of its settings changes.
function ns.RegisterModule(name, module)
    if not ns.modules[name] then ns.moduleOrder[#ns.moduleOrder + 1] = name end
    ns.modules[name] = module
    module.name = name
    return module
end

-- Fill in missing keys from the defaults; keep every saved value, even ones we no longer know
local function Merge(saved, defaults)
    for k, v in pairs(defaults) do
        if type(v) == "table" then
            if type(saved[k]) ~= "table" then saved[k] = {} end
            Merge(saved[k], v)
        elseif saved[k] == nil then
            saved[k] = v
        end
    end
    return saved
end
ns.MergeDefaults = Merge

function ns.InitDB()
    if type(_G.Organon_DB) ~= "table" then _G.Organon_DB = {} end
    ns.db = Merge(_G.Organon_DB, ns.DEFAULTS)
    return ns.db
end

function ns.Print(text)
    DEFAULT_CHAT_FRAME:AddMessage("|cffcc9957Organon:|r " .. tostring(text))
end

-- FlareUI's version, for bug reports and for features that need a newer FlareUI
function ns.FlareUIVersion()
    local get = C_AddOns and C_AddOns.GetAddOnMetadata
    return get and get("FlareUI", "Version") or "?"
end

local function StartModules()
    for _, name in ipairs(ns.moduleOrder) do
        local module = ns.modules[name]
        if not module.ShouldLoad or module:ShouldLoad() then
            local ok, err = pcall(module.Init, module)
            if not ok then ns.Print(L["A part of Organon failed to start: "] .. name .. " (" .. tostring(err) .. ")") end
        end
    end
end
ns.StartModules = StartModules

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        if ... ~= ADDON_NAME then return end
        self:UnregisterEvent("ADDON_LOADED")
        ns.InitDB()
    elseif event == "PLAYER_LOGIN" then
        self:UnregisterEvent("PLAYER_LOGIN")
        StartModules()
    end
end)
