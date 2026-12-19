local _, ns = ...

--------------------------------------------------
-- HIDE THE COOLDOWN MANAGER WHILE MOUNTED OR OUT OF COMBAT
-- (Cooldown Manager; cooldownmanager.hideMounted and cooldownmanager.hideOutOfCombat, both off)
-- Blizzard's four Cooldown Manager viewers (Essential, Utility, Tracked Buffs, Tracked Bars) go fully
-- transparent while you ride, or while you're out of a fight. Only their alpha changes: they keep their
-- place, size and contents, and Blizzard keeps driving them. FlareUI's Visibility fades them too (its
-- cdm_ keys): whatever alpha it asks for while they're hidden is kept and put back when they show again,
-- so the two never fight. Edit Mode always shows them, so you can still move them.
-- Upstream, this would become two Show conditions in Visibility.lua that hide (rather than show) a
-- viewer, since its conditions today only ever show one ("In Combat" or "Not Mounted").
--------------------------------------------------
local CMH = ns.RegisterModule("CooldownManagerHide", {})

local _G = _G
local hooksecurefunc = hooksecurefunc
local InCombatLockdown = InCombatLockdown

CMH.VIEWERS = { "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer", "BuffBarCooldownViewer" }

-- per viewer: hooked (its SetAlpha is watched), hidden (made transparent by us), wanted (the alpha
-- anyone else last asked for, to put back)
local state = setmetatable({}, { __mode = "k" })
local setting = false       -- true while this file itself calls SetAlpha
CMH.inFight = false         -- PLAYER_REGEN_DISABLED comes before InCombatLockdown() turns true
CMH.editing = false         -- Edit Mode is open

local function GetDb()
    local profile = ns.db and ns.db.profile
    return profile and profile.cooldownmanager
end

-- Riding: a mount, a flight path, or a druid's travel and aquatic forms (as FlareUI's Visibility.lua
-- reads Not Mounted, MIT licence: LICENSES/FlareUI-MIT.txt)
local TRAVEL_FORMS = { [3] = true, [4] = true, [27] = true, [29] = true }
function CMH.Riding()
    if IsMounted() or UnitOnTaxi("player") then return true end
    local form = GetShapeshiftFormID and GetShapeshiftFormID()
    return form ~= nil and TRAVEL_FORMS[form] == true
end

function CMH.Fighting()
    return CMH.inFight or InCombatLockdown() or UnitAffectingCombat("player") or false
end

function CMH.ShouldHide()
    local db = GetDb()
    if not db or CMH.editing then return false end
    if db.hideMounted and CMH.Riding() then return true end
    if db.hideOutOfCombat and not CMH.Fighting() then return true end
    return false
end

local function SetAlpha(viewer, alpha)
    setting = true
    viewer:SetAlpha(alpha)
    setting = false
end

-- Watch a viewer's SetAlpha once it is first hidden: an alpha asked for by FlareUI or Blizzard
-- while it is hidden is kept for later, and the viewer stays transparent
local function Watch(viewer, s)
    if s.hooked then return end
    s.hooked = true
    hooksecurefunc(viewer, "SetAlpha", function(self, alpha)
        if setting then return end
        local own = state[self]
        if own and own.hidden then
            own.wanted = alpha
            SetAlpha(self, 0)
        end
    end)
end

function CMH.Apply()
    local hide = CMH.ShouldHide()
    for _, name in ipairs(CMH.VIEWERS) do
        local viewer = _G[name]
        if viewer then
            local s = state[viewer]
            if hide and not (s and s.hidden) then
                if not s then s = {}; state[viewer] = s end
                Watch(viewer, s)
                s.wanted = viewer:GetAlpha()
                s.hidden = true
                SetAlpha(viewer, 0)
            elseif not hide and s and s.hidden then
                s.hidden = false
                SetAlpha(viewer, s.wanted or 1)
                s.wanted = nil
            end
        end
    end
end

-- (for tests and /organon)
function CMH.IsHidden(viewer)
    local s = state[viewer]
    return s and s.hidden or false
end

function CMH:Refresh() CMH.Apply() end

local EVENTS = {
    "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    -- Riding: mounts, flight paths (control lost and gained) and travel forms
    "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "UPDATE_SHAPESHIFT_FORM",
    -- the viewers come with Blizzard's Cooldown Manager, which can load later
    "ADDON_LOADED",
}

function CMH.OnEvent(_, event)
    if event == "PLAYER_REGEN_DISABLED" then CMH.inFight = true
    elseif event == "PLAYER_REGEN_ENABLED" then CMH.inFight = false end
    CMH.Apply()
end

local function WatchEditMode()
    local manager = _G.EditModeManagerFrame
    if not manager or CMH.editModeWatched then return end
    CMH.editModeWatched = true
    manager:HookScript("OnShow", function() CMH.editing = true; CMH.Apply() end)
    manager:HookScript("OnHide", function() CMH.editing = false; CMH.Apply() end)
    CMH.editing = manager:IsShown() and true or false
end

function CMH:Init()
    if self.frame then return end
    self.frame = CreateFrame("Frame")
    for _, event in ipairs(EVENTS) do self.frame:RegisterEvent(event) end
    self.frame:SetScript("OnEvent", CMH.OnEvent)
    WatchEditMode()
    CMH.Apply()
end
