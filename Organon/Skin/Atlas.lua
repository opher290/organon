-- Organon: maps our own names to Blizzard atlases. Each name lists candidates tried in order; one the
-- client lacks falls back to a tinted plain texture, so a wrong name never errors.
local _, ns = ...

local Atlas = {}
ns.Atlas = Atlas

local MAP = {
    ["nav-active"]       = { "Options_List_Active" },        -- unverified on 16001
    ["nav-hover"]        = { "Options_List_Hover" },         -- unverified on 16001
    ["nav-header"]       = { "Options_CategoryHeader_1" },   -- the brown category header
    ["settings-inner"]   = { "Options_InnerFrame" },
    ["settings-divider"] = { "Options_HorizontalDivider" },
    ["icon-ring"]        = { "Legacy-Tree-Frame-Card-Ring" },        -- round ring over a page icon
    ["frame-bronze"]     = { "heavybronze-frame-basic" },            -- the FlareUI look's frame
    ["bracket-TL"]       = { "heavybronze-horz-cornerbracket-TL" },
    ["bracket-BR"]       = { "heavybronze-horz-cornerbracket-BR" },
}

local PLACEHOLDER_TEXTURE = "Interface\\Buttons\\WHITE8X8"

local function atlasExists(name)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil
end

-- a Blizzard atlas by its own name
function Atlas.Exists(name)
    return atlasExists(name)
end

function Atlas.Resolve(ourName)
    for _, name in ipairs(MAP[ourName] or {}) do
        if atlasExists(name) then return name end
    end
    return nil
end

-- Applies the atlas, or a tinted placeholder. Returns true when the real atlas was used.
function Atlas.Apply(texture, ourName, r, g, b, a)
    local atlas = Atlas.Resolve(ourName)
    if atlas then
        texture:SetAtlas(atlas, true)
        texture:SetVertexColor(1, 1, 1, 1)
        return true
    end
    texture:SetTexture(PLACEHOLDER_TEXTURE)
    texture:SetVertexColor(r or 0.2, g or 0.5, b or 1, a or 0.35)
    return false
end
