-- Organon: the round "orb" look of FlareUI's bag slots and radial menu: the picture cropped to a circle inside
-- a bronze rim. The atlases are the same ones FlareUI's radial menu tries first (checked in the client; the
-- first style the client has is used), with a drawn bronze ring when it has none of them.
local _, ns = ...

local Orb = {}
ns.Orb = Orb

local STYLES = {
    { mask = "talents-node-circle-mask", rim = "talents-node-circle-gray", tint = { 0.92, 0.76, 0.52 }, iconFactor = 1.00 },
    { mask = "CircleMaskScalable", rim = "Azerite-Trait-Ring", iconFactor = 0.74 },
}
local FALLBACK_COLOR = { 0.50, 0.38, 0.21 }
local FALLBACK_BORDER = 3

local style
local function atlasExists(name)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil
end

-- the rim style this client has, or nil for the drawn ring
function Orb.Style()
    if style == nil then
        style = false
        for _, candidate in ipairs(STYLES) do
            if atlasExists(candidate.mask) and atlasExists(candidate.rim) then style = candidate break end
        end
    end
    return style or nil
end

-- Dresses `parent` (a frame `size` across) as an orb: every texture in `arts` is cropped to the circle and
-- centred at the icon size; the rim goes over them. Returns the rim texture.
function Orb.Dress(parent, size, arts)
    local look = Orb.Style()
    local iconSize = look and size * look.iconFactor or size - FALLBACK_BORDER * 2
    local mask = parent.CreateMaskTexture and parent:CreateMaskTexture()
    if type(mask) == "table" then mask:SetAtlas(look and look.mask or "CircleMaskScalable") end
    for _, art in ipairs(arts) do
        art:ClearAllPoints()
        art:SetPoint("CENTER", parent, "CENTER")
        art:SetSize(iconSize, iconSize)
        if type(mask) == "table" then
            mask:SetAllPoints(art)
            art:AddMaskTexture(mask)
        end
    end
    local rim
    if look then
        rim = parent:CreateTexture(nil, "OVERLAY", nil, 3)
        rim:SetAtlas(look.rim)
        if look.tint then rim:SetVertexColor(look.tint[1], look.tint[2], look.tint[3]) end
    else
        rim = parent:CreateTexture(nil, "BACKGROUND")
        rim:SetColorTexture(1, 1, 1)
        rim:SetVertexColor(FALLBACK_COLOR[1], FALLBACK_COLOR[2], FALLBACK_COLOR[3])
        local rimMask = parent.CreateMaskTexture and parent:CreateMaskTexture()
        if type(rimMask) == "table" then
            rimMask:SetAtlas("CircleMaskScalable")
            rimMask:SetAllPoints(rim)
            rim:AddMaskTexture(rimMask)
        end
    end
    rim:SetSize(size, size)
    rim:SetPoint("CENTER", parent, "CENTER")
    return rim
end
