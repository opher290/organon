-- Junk: FlareUI's bag window only. A round button under the column of bag-slot orbs, the same size, rim and
-- spacing as they have: a greyed item with a big gold coin on it. Pick an item up and click the button to mark
-- it as junk (again to clear). It is the same mark as the modifier click makes.
local _, ns = ...
local L = ns.L

local MarkButton = {}
ns.JunkMarkButton = MarkButton

local ICON = "Interface\\Icons\\INV_Misc_Monsterclaw_04"
local COIN_ATLAS = "bags-junkcoin"
local DEFAULT_SIZE = 26

local button

local function settings() return ns.db and ns.db.junk end

local function flareBags()
    local fui = _G.FlareUI
    return type(fui) == "table" and fui.Bags or nil
end

-- the last of FlareUI's bag-slot orbs, the one this button hangs under
local function lastBagButton()
    local bags = flareBags()
    if not (bags and bags.BagButtonIDs) then return nil end
    return _G["FlareUI_BagButton" .. #bags.BagButtonIDs()]
end

function MarkButton.Wanted()
    local s = settings()
    return s and s.enabled and s.markButton and flareBags() and true or false
end

local function markCursorItem()
    local kind, id = GetCursorInfo()
    if kind ~= "item" or type(id) ~= "number" then return end
    local mark = "junk"
    if ns.JunkRules.GetMark(id) == "junk" then mark = nil end
    ns.JunkRules.SetMark(id, mark)
    ClearCursor()
    local name = select(2, C_Item.GetItemInfo(id)) or ("item:" .. id)
    ns:Print(string.format(mark and L["%s marked as junk."] or L["%s mark cleared."], name))
    ns.JunkWindow.Refresh()
end

local function tooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L["Mark as junk"], 1, 1, 1)
    GameTooltip:AddLine(L["Pick up an item and click here to mark it as junk, again to clear the mark."], nil, nil, nil, true)
    GameTooltip:AddLine(string.format(L["Or %s an item."], ns.JunkWindow.MarkKey().label), 0.5, 0.5, 0.5, true)
    GameTooltip:Show()
end

function MarkButton.Create(parent, size, name)
    local b = CreateFrame("Button", name, parent)
    b:SetSize(size, size)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetTexture(ICON)
    if b.icon.SetDesaturated then b.icon:SetDesaturated(true) end
    b.icon:SetVertexColor(0.7, 0.7, 0.7)
    b.rim = ns.Orb.Dress(b, size, { b.icon })
    -- the big coin, the way the cleanup button's broom fills its frame: it covers most of the orb
    b.coin = b:CreateTexture(nil, "OVERLAY", nil, 4)
    if ns.Atlas.Exists(COIN_ATLAS) then b.coin:SetAtlas(COIN_ATLAS) else b.coin:SetTexture("Interface\\MoneyFrame\\UI-GoldIcon") end
    b.coin:SetSize(size * 0.8, size * 0.8)
    b.coin:SetPoint("CENTER", b, "CENTER", size * 0.06, -size * 0.04)
    b:SetHighlightAtlas("bag-border-highlight")
    b:RegisterForClicks("LeftButtonUp")
    b:SetScript("OnClick", markCursorItem)
    b:SetScript("OnReceiveDrag", markCursorItem)
    b:SetScript("OnEnter", tooltip)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnMouseDown", function(self) self.icon:SetPoint("CENTER", 1, -1) end)
    b:SetScript("OnMouseUp", function(self) self.icon:SetPoint("CENTER", 0, 0) end)
    return b
end

-- (re)places the button under the last bag orb, or hides it when there is none to follow
function MarkButton.Place()
    local anchor = MarkButton.Wanted() and lastBagButton()
    if not anchor or not anchor:IsShown() then
        if button then button:Hide() end
        return
    end
    if not button then button = MarkButton.Create(anchor:GetParent(), anchor:GetWidth() > 0 and anchor:GetWidth() or DEFAULT_SIZE, "Organon_JunkMarkButton") end
    button:SetParent(anchor:GetParent())
    button:SetFrameLevel(anchor:GetFrameLevel())
    button:ClearAllPoints()
    button:SetPoint("TOP", anchor, "BOTTOM", 0, 0)
    button:Show()
end

function MarkButton.Get() return button end

function MarkButton.Start()
    local bags = flareBags()
    if not bags then return end
    if hooksecurefunc and bags.PlaceBagButtons then hooksecurefunc(bags, "PlaceBagButtons", MarkButton.Place) end
    MarkButton.Place()
end
