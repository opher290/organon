-- Organon: the appearance choice. The window has two looks (Skin/Themes.lua): Blizzard's own Settings and
-- FlareUI's. The FlareUI look needs FlareUI loaded and is on by default; the player can turn it off.
local _, ns = ...

local Appearance = {}
ns.Appearance = Appearance

-- FlareUI is loaded, so its look can be drawn
function Appearance.FlareUIAvailable()
    return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("FlareUI") and true or false
end

-- the saved choice (true until the player turns it off)
function Appearance.GetFlareUILook()
    local saved = ns.db and ns.db.appearance
    return not (saved and saved.flareUILook == false)
end

function Appearance.SetFlareUILook(value)
    ns.db.appearance = ns.db.appearance or {}
    ns.db.appearance.flareUILook = value and true or false
end

-- the FlareUI look is in use: FlareUI is loaded and the player wants it
function Appearance.UsesFlareUILook()
    return Appearance.FlareUIAvailable() and Appearance.GetFlareUILook()
end
