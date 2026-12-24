-- Organon: an item list for a settings page, placed in a Stack like any other row: rows of icon, name and a red
-- remove button, a drop zone to add the item on the cursor, and a clear button. It scrolls with the mouse wheel.
--
--   ns.ItemList.Add(stack, {
--       rows = 8,
--       ids = function() return { itemID, ... } end,
--       info = function(id) return name, icon, quality end,
--       remove = function(id) end, add = function(id, link) end, clear = function() end,
--       dropText = "...", emptyText = "...", clearText = "...",
--   })
--
-- The returned frame has Refresh() (the stack calls it) and the config it was made from (config.ids can change).
local _, ns = ...
local L = ns.L

local ItemList = {}
ns.ItemList = ItemList

local ROW_H = 24
local REMOVE_ATLAS = "common-icon-redx"

local function atlasExists(name)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name)
end

local function qualityColor(quality)
    local colors = _G.ITEM_QUALITY_COLORS
    local c = colors and colors[quality]
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end

local function newRow(list)
    local row = CreateFrame("Button", nil, list)
    row:SetHeight(ROW_H)
    local light = row:CreateTexture(nil, "BACKGROUND")
    light:SetAllPoints()
    light:SetColorTexture(1, 1, 1, 0.07)
    light:Hide()
    row.light = light
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ROW_H - 4, ROW_H - 4)
    row.icon:SetPoint("LEFT", row, "LEFT", 8, 0)
    row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    row.name = ns.Skin.CreateLabel(row, "body", "")
    row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
    row.name:SetPoint("RIGHT", row, "RIGHT", -34, 0)
    row.name:SetJustifyH("LEFT")
    row.remove = CreateFrame("Button", nil, row)
    row.remove:SetSize(16, 16)
    row.remove:SetPoint("RIGHT", row, "RIGHT", -10, 0)
    local x = row.remove:CreateTexture(nil, "ARTWORK")
    x:SetAllPoints()
    if atlasExists(REMOVE_ATLAS) then x:SetAtlas(REMOVE_ATLAS) else x:SetColorTexture(0.8, 0.2, 0.2, 1) end
    row.remove.art = x
    row.remove:SetScript("OnEnter", function(self)
        self.art:SetVertexColor(1, 0.6, 0.6)
        if GameTooltip then GameTooltip:SetOwner(self, "ANCHOR_RIGHT") GameTooltip:SetText(L["Remove from the list"]) GameTooltip:Show() end
    end)
    row.remove:SetScript("OnLeave", function(self) self.art:SetVertexColor(1, 1, 1) if GameTooltip then GameTooltip:Hide() end end)
    row:SetScript("OnEnter", function(self)
        self.light:Show()
        if self.itemID and GameTooltip and GameTooltip.SetItemByID then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetItemByID(self.itemID)
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", function(self) self.light:Hide() if GameTooltip then GameTooltip:Hide() end end)
    return row
end

function ItemList.Add(stack, config)
    stack:Flush()
    local rows = config.rows or 8
    local parent = stack.parent
    local list = CreateFrame("Frame", nil, parent)
    local height = rows * ROW_H + 8 + 30 + 8
    list:SetPoint("TOPLEFT", parent, "TOPLEFT", stack.x, stack.y)
    list:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -stack.right, stack.y)
    list:SetHeight(height)
    list.config = config
    list.offset = 0
    list.rowFrames = {}

    local body = CreateFrame("Frame", nil, list)
    body:SetPoint("TOPLEFT", list, "TOPLEFT", 0, 0)
    body:SetPoint("TOPRIGHT", list, "TOPRIGHT", 0, 0)
    body:SetHeight(rows * ROW_H + 8)
    local back = body:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(0.02, 0.02, 0.02, 0.5)
    list.empty = ns.Skin.CreateLabel(body, "body", config.emptyText or "")
    list.empty:SetPoint("CENTER", body, "CENTER", 0, 0)
    list.empty:SetTextColor(0.55, 0.55, 0.55)

    for i = 1, rows do
        local row = newRow(body)
        row:SetPoint("TOPLEFT", body, "TOPLEFT", 4, -4 - (i - 1) * ROW_H)
        row:SetPoint("TOPRIGHT", body, "TOPRIGHT", -4, -4 - (i - 1) * ROW_H)
        row.remove:SetScript("OnClick", function()
            if row.itemID and config.remove then config.remove(row.itemID) end
            list:Refresh()
        end)
        list.rowFrames[i] = row
    end

    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(self, delta)
        local count = #config.ids()
        local maxOffset = math.max(0, count - rows)
        self.offset = math.max(0, math.min(maxOffset, self.offset - delta))
        self:Refresh()
    end)

    -- the drop zone: carry an item onto it and let go (or click it with the item on the cursor)
    local zone = CreateFrame("Button", nil, list)
    zone:SetHeight(30)
    zone:SetPoint("TOPLEFT", body, "BOTTOMLEFT", 0, -8)
    zone:SetPoint("RIGHT", list, "RIGHT", -128, 0)
    local zback = zone:CreateTexture(nil, "BACKGROUND")
    zback:SetAllPoints()
    zback:SetColorTexture(0.05, 0.04, 0.03, 0.8)
    local zlight = zone:CreateTexture(nil, "ARTWORK")
    zlight:SetAllPoints()
    zlight:SetColorTexture(1, 0.82, 0.3, 0.12)
    zlight:Hide()
    local ztext = ns.Skin.CreateLabel(zone, "small", config.dropText or L["Drop an item here to add it"])
    ztext:SetPoint("CENTER")
    ztext:SetTextColor(0.7, 0.62, 0.45)
    local function drop()
        local kind, id, link = GetCursorInfo()
        if kind ~= "item" or type(id) ~= "number" then return end
        ClearCursor()
        if config.add then config.add(id, link) end
        list:Refresh()
    end
    zone:SetScript("OnReceiveDrag", drop)
    zone:SetScript("OnClick", drop)
    zone:SetScript("OnEnter", function() local kind = GetCursorInfo() if kind == "item" then zlight:Show() end end)
    zone:SetScript("OnLeave", function() zlight:Hide() end)

    local clear = ns.Widgets.Button(list, config.clearText or L["Clear list"], 120, 26)
    clear:SetPoint("LEFT", zone, "RIGHT", 8, 0)
    clear:SetScript("OnClick", function()
        ns.Sounds.Play("click")
        if config.clear then config.clear() end
        list:Refresh()
    end)

    function list:Refresh()
        local ids = config.ids()
        local maxOffset = math.max(0, #ids - rows)
        if self.offset > maxOffset then self.offset = maxOffset end
        for i, row in ipairs(self.rowFrames) do
            local id = ids[i + self.offset]
            if id then
                local name, icon, quality = config.info(id)
                row.itemID = id
                row.icon:SetTexture(icon)
                row.name:SetText(name)
                row.name:SetTextColor(qualityColor(quality))
                row:Show()
            else
                row.itemID = nil
                row:Hide()
            end
        end
        self.empty:SetShown(#ids == 0)
        if clear.SetEnabled then clear:SetEnabled(#ids > 0) end
    end

    stack.y = stack.y - height - stack.spacing
    stack.empty = false
    table.insert(stack.controls, list)
    list:Refresh()
    return list
end
