-- Modules/CooldownManagerHide.lua: the Cooldown Manager hides while mounted or out of combat.
local W = dofile("tools/tests/fixtures/wow.lua")

local NAMES = { "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer", "BuffBarCooldownViewer" }

local function case(name, fn)
    W.Reset()
    local viewers = {}
    for i, n in ipairs(NAMES) do viewers[i] = W.NewFrame(n) end
    W.NewFrame("EditModeManagerFrame", false)
    local ok, err = pcall(fn, viewers)
    for _, n in ipairs(NAMES) do _G[n] = nil end
    if not ok then error("FAIL: " .. name .. "\n" .. tostring(err), 0) end
    print("PASS: " .. name)
end

local function options(mounted, outOfCombat)
    return { profile = { cooldownmanager = { hideMounted = mounted, hideOutOfCombat = outOfCombat } } }
end

local function allAlpha(viewers, alpha)
    for _, v in ipairs(viewers) do
        if v.alpha ~= alpha then return false end
    end
    return true
end

local function mount(on)
    W.player.mounted = on
    W.Fire("PLAYER_MOUNT_DISPLAY_CHANGED")
end

case("with both options off nothing is touched", function(viewers)
    local original = viewers[1].SetAlpha
    W.Load(options(false, false))
    mount(true)
    assert(allAlpha(viewers, 1))
    assert(viewers[1].SetAlpha == original, "SetAlpha was hooked")
end)

case("Hide While Mounted hides every viewer while mounted", function(viewers)
    W.Load(options(true, false))
    assert(allAlpha(viewers, 1))
    mount(true)
    assert(allAlpha(viewers, 0))
end)

case("dismounting puts the viewers' own alpha back", function(viewers)
    viewers[2].alpha = 0.7
    W.Load(options(true, false))
    mount(true)
    mount(false)
    assert(viewers[1].alpha == 1 and viewers[2].alpha == 0.7)
end)

case("a fade asked for while hidden waits until the viewers show again", function(viewers)
    W.Load(options(true, false))
    mount(true)
    viewers[1]:SetAlpha(0.4)   -- FlareUI's Visibility fading it
    assert(viewers[1].alpha == 0)
    mount(false)
    assert(viewers[1].alpha == 0.4)
end)

case("a flight path counts as riding", function(viewers)
    W.Load(options(true, false))
    W.player.taxi = true
    W.Fire("PLAYER_CONTROL_LOST")
    assert(allAlpha(viewers, 0))
end)

case("a druid's travel form counts as riding", function(viewers)
    W.Load(options(true, false))
    W.player.form = 3
    W.Fire("UPDATE_SHAPESHIFT_FORM")
    assert(allAlpha(viewers, 0))
end)

case("a cat form doesn't count as riding", function(viewers)
    W.Load(options(true, false))
    W.player.form = 1
    W.Fire("UPDATE_SHAPESHIFT_FORM")
    assert(allAlpha(viewers, 1))
end)

case("Hide Out of Combat hides at login and shows as a fight starts", function(viewers)
    W.Load(options(false, true))
    W.Fire("PLAYER_ENTERING_WORLD")
    assert(allAlpha(viewers, 0))
    W.Fire("PLAYER_REGEN_DISABLED")   -- before InCombatLockdown() is true
    assert(allAlpha(viewers, 1))
    W.Fire("PLAYER_REGEN_ENABLED")
    assert(allAlpha(viewers, 0))
end)

case("with both options on a mounted fight keeps them hidden", function(viewers)
    W.Load(options(true, true))
    mount(true)
    W.Fire("PLAYER_REGEN_DISABLED")
    assert(allAlpha(viewers, 0))
    mount(false)
    assert(allAlpha(viewers, 1))
end)

case("Edit Mode shows them so they can be moved", function(viewers)
    W.Load(options(false, true))
    assert(allAlpha(viewers, 0))
    _G.EditModeManagerFrame:Show()
    assert(allAlpha(viewers, 1))
    _G.EditModeManagerFrame:Hide()
    assert(allAlpha(viewers, 0))
end)

case("viewers that load after login are hidden too", function(viewers)
    _G.BuffBarCooldownViewer = nil
    W.Load(options(false, true))
    local late = W.NewFrame("BuffBarCooldownViewer")
    W.Fire("ADDON_LOADED", "Blizzard_CooldownViewer")
    assert(late.alpha == 0 and viewers[1].alpha == 0)
end)

case("switching the option off shows them at once", function(viewers)
    local ns = W.Load(options(true, false))
    mount(true)
    SlashCmdList.ORGANON("mounted")
    assert(ns.db.profile.cooldownmanager.hideMounted == false)
    assert(allAlpha(viewers, 1))
end)

case("switching an option on mid-session starts the module", function(viewers)
    W.Load(options(false, false))
    W.player.mounted = true
    SlashCmdList.ORGANON("mounted")
    assert(allAlpha(viewers, 0))
end)
