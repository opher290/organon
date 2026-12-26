-- Organon: startup order. Loaded last so every file has registered itself.
local ADDON_NAME, ns = ...

ns:RegisterEvent("ADDON_LOADED", function(_, name)
    if name == ADDON_NAME then ns.Database:Initialize() end
end)

ns:RegisterEvent("PLAYER_LOGIN", function()
    ns.SettingsUI.RegisterLauncher()
    ns.LFGGearMenu.Start()
    ns.LFGInlineFilter.Start()
    ns.LFGPlaystyleMemory.Start()
    ns.JunkWindow.Start()
    ns.JunkMarkButton.Start()
    ns.Incinerator.Start()
    ns.Positioning.Start()
    ns.WaylaidCrates.Start()
end)
