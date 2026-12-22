-- Organon: Blizzard SOUNDKIT constants only.
local _, ns = ...

local Sounds = {}
ns.Sounds = Sounds

local KEYS = {
    open  = "IG_MAINMENU_OPEN",
    close = "IG_MAINMENU_CLOSE",
    click = "IG_MAINMENU_OPTION",
}

function Sounds.Play(name)
    local kit = SOUNDKIT and SOUNDKIT[KEYS[name]]
    if kit then PlaySound(kit) end
end
