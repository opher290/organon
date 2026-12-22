-- Organon: namespace, public global and the game event bus.
local ADDON_NAME, ns = ...

-- The private namespace passed to each file (`...`) is not shared between addons, so other addons
-- reach Organon through this global.
_G.Organon = ns
ns.API_VERSION = 1
ns.name = ADDON_NAME
ns.version = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version")) or "dev"
ns.author = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON_NAME, "Author")) or ""

function ns:Print(...)
    print("|cff4fb3ffOrganon|r:", ...)
end

-- Game events ----------------------------------------------------------------
-- A handler that errors is reported to the game's error handler and the others still run.
local frame = CreateFrame("Frame")
local handlers = {}

function ns:RegisterEvent(event, handler)
    handlers[event] = handlers[event] or {}
    table.insert(handlers[event], handler)
    frame:RegisterEvent(event)
end

frame:SetScript("OnEvent", function(_, event, ...)
    local list = handlers[event]
    if not list then return end
    for i = 1, #list do
        local ok, err = pcall(list[i], event, ...)
        if not ok then geterrorhandler()(err) end
    end
end)
