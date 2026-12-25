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

local ROW_H = 30
local ICON = 24
local REMOVE_ATLAS = "common-icon-redx"
local PLUS_ATLAS = "common-icon-plus"
-- the action-bar slot art the Junk window draws its icons with
local SLOT_BACK, SLOT_FRAME, SLOT_HOVER = "UI-HUD-ActionBar-IconFrame-Background", "UI-HUD-ActionBar-IconFrame", "UI-HUD-ActionBar-IconFrame-Mouseover"
-- FlareUI's bronze, as plain colours: resting edge, edge under the pointer, muted rule
local BRONZE, BRONZE_HOVER, RULE = { 0.65, 0.49, 0.27 }, { 0.98, 0.74, 0.36 }, { 0.45, 0.33, 0.19 }

local function atlasExists(name)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name)
end

local function qualityColor(quality)
    local colors = _G.ITEM_QUALITY_COLORS
    local c = colors and colors[quality]
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end

-- a one-pixel edge round a frame, drawn from plain colour; returns the four lines so the colour can change
local function edge(frame, color, alpha, layer)
    local lines = {}
    for i = 1, 4 do
        local t = frame:CreateTexture(nil, layer or "BORDER")
        t:SetColorTexture(color[1], color[2], color[3], alpha or 1)
        lines[i] = t
    end
    lines[1]:SetPoint("TOPLEFT"); lines[1]:SetPoint("TOPRIGHT"); lines[1]:SetHeight(1)
    lines[2]:SetPoint("BOTTOMLEFT"); lines[2]:SetPoint("BOTTOMRIGHT"); lines[2]:SetHeight(1)
    lines[3]:SetPoint("TOPLEFT"); lines[3]:SetPoint("BOTTOMLEFT"); lines[3]:SetWidth(1)
    lines[4]:SetPoint("TOPRIGHT"); lines[4]:SetPoint("BOTTOMRIGHT"); lines[4]:SetWidth(1)
    function lines.Color(r, g, b, a) for i = 1, 4 do lines[i]:SetColorTexture(r, g, b, a or 1) end end
    return lines
end

local function newRow(list)
    local row = CreateFrame("Button", nil, list)
    row:SetHeight(ROW_H)
    -- a dark plate and a muted rule under each row; the pointer warms the plate towards bronze
    row.plate = row:CreateTexture(nil, "BACKGROUND")
    row.plate:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
    row.plate:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 1)
    row.plate:SetColorTexture(0.05, 0.04, 0.03, 0.55)
    row.rule = row:CreateTexture(nil, "BORDER")
    row.rule:SetPoint("BOTTOMLEFT"); row.rule:SetPoint("BOTTOMRIGHT"); row.rule:SetHeight(1)
    row.rule:SetColorTexture(RULE[1], RULE[2], RULE[3], 0.35)
    local light = row:CreateTexture(nil, "ARTWORK", nil, -1)
    light:SetAllPoints(row.plate)
    light:SetColorTexture(BRONZE_HOVER[1], BRONZE_HOVER[2], BRONZE_HOVER[3], 0.10)
    light:Hide()
    row.light = light
    -- the item in the Junk window's own slot: black backing, the picture, the bronze frame on top
    local slot = CreateFrame("Frame", nil, row)
    slot:SetSize(ICON + 2, ICON + 2)
    slot:SetPoint("LEFT", row, "LEFT", 10, 0)
    row.slot = slot
    local sback = slot:CreateTexture(nil, "BACKGROUND")
    sback:SetAllPoints()
    if atlasExists(SLOT_BACK) then sback:SetAtlas(SLOT_BACK) else sback:SetColorTexture(0, 0, 0, 0.9) end
    row.icon = slot:CreateTexture(nil, "ARTWORK")
    row.icon:SetPoint("CENTER")
    row.icon:SetSize(ICON - 4, ICON - 4)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local frame = slot:CreateTexture(nil, "OVERLAY")
    frame:SetAllPoints()
    if atlasExists(SLOT_FRAME) then frame:SetAtlas(SLOT_FRAME) else frame:SetColorTexture(0, 0, 0, 0) end
    row.slotHover = slot:CreateTexture(nil, "OVERLAY", nil, 2)
    row.slotHover:SetAllPoints()
    if atlasExists(SLOT_HOVER) then row.slotHover:SetAtlas(SLOT_HOVER) end
    row.slotHover:Hide()
    row.name = ns.Skin.CreateLabel(row, "body", "")
    row.name:SetPoint("LEFT", slot, "RIGHT", 10, 0)
    row.name:SetPoint("RIGHT", row, "RIGHT", -38, 0)
    row.name:SetJustifyH("LEFT")
    -- the remove cross: quiet until the pointer is on the row, then red
    row.remove = CreateFrame("Button", nil, row)
    row.remove:SetSize(16, 16)
    row.remove:SetPoint("RIGHT", row, "RIGHT", -12, 0)
    local x = row.remove:CreateTexture(nil, "ARTWORK")
    x:SetAllPoints()
    if atlasExists(REMOVE_ATLAS) then x:SetAtlas(REMOVE_ATLAS) else x:SetColorTexture(0.8, 0.2, 0.2, 1) end
    x:SetAlpha(0.35)
    row.remove.art = x
    row.remove:SetScript("OnEnter", function(self)
        self.art:SetAlpha(1)
        if GameTooltip then GameTooltip:SetOwner(self, "ANCHOR_RIGHT") GameTooltip:SetText(L["Remove from the list"]) GameTooltip:Show() end
    end)
    row.remove:SetScript("OnLeave", function(self) self.art:SetAlpha(row:IsMouseOver() and 0.8 or 0.35) if GameTooltip then GameTooltip:Hide() end end)
    row:SetScript("OnEnter", function(self)
        self.light:Show()
        self.slotHover:Show()
        self.remove.art:SetAlpha(0.8)
        if self.itemID and GameTooltip and GameTooltip.SetItemByID then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetItemByID(self.itemID)
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", function(self)
        if self:IsMouseOver() then return end   -- onto the cross: still this row
        self.light:Hide()
        self.slotHover:Hide()
        self.remove.art:SetAlpha(0.35)
        if GameTooltip then GameTooltip:Hide() end
    end)
    return row
end

function ItemList.Add(stack, config)
    stack:Flush()
    local rows = config.rows or 8
    local parent = stack.parent
    local list = CreateFrame("Frame", nil, parent)
    local height = rows * ROW_H + 4 + 34 + 8
    list:SetPoint("TOPLEFT", parent, "TOPLEFT", stack.x, stack.y)
    list:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -stack.right, stack.y)
    list:SetHeight(height)
    list.config = config
    list.offset = 0
    list.rowFrames = {}

    local body = CreateFrame("Frame", nil, list)
    body:SetPoint("TOPLEFT", list, "TOPLEFT", 0, 0)
    body:SetPoint("TOPRIGHT", list, "TOPRIGHT", 0, 0)
    body:SetHeight(rows * ROW_H + 4)
    local back = body:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(0.03, 0.025, 0.02, 0.75)
    edge(body, BRONZE, 0.8)
    -- a slim scroll bar down the right edge, a thumb that shows where the window sits in a long list
    local track = body:CreateTexture(nil, "BORDER")
    track:SetPoint("TOPRIGHT", body, "TOPRIGHT", -3, -4)
    track:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", -3, 4)
    track:SetWidth(4)
    track:SetColorTexture(RULE[1], RULE[2], RULE[3], 0.3)
    local thumb = body:CreateTexture(nil, "ARTWORK")
    thumb:SetWidth(4)
    thumb:SetColorTexture(BRONZE[1], BRONZE[2], BRONZE[3], 0.9)
    track:Hide(); thumb:Hide()
    list.track, list.thumb = track, thumb
    list.empty = ns.Skin.CreateLabel(body, "body", config.emptyText or "")
    list.empty:SetPoint("CENTER", body, "CENTER", 0, 0)
    list.empty:SetTextColor(0.55, 0.55, 0.55)

    for i = 1, rows do
        local row = newRow(body)
        row:SetPoint("TOPLEFT", body, "TOPLEFT", 2, -2 - (i - 1) * ROW_H)
        row:SetPoint("TOPRIGHT", body, "TOPRIGHT", -10, -2 - (i - 1) * ROW_H)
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
    zone:SetHeight(34)
    zone:SetPoint("TOPLEFT", body, "BOTTOMLEFT", 0, -8)
    zone:SetPoint("RIGHT", list, "RIGHT", -128, 0)
    local zback = zone:CreateTexture(nil, "BACKGROUND")
    zback:SetAllPoints()
    zback:SetColorTexture(0.05, 0.04, 0.03, 0.8)
    local zedge = edge(zone, RULE, 0.9)
    local zlight = zone:CreateTexture(nil, "ARTWORK")
    zlight:SetAllPoints()
    zlight:SetColorTexture(BRONZE_HOVER[1], BRONZE_HOVER[2], BRONZE_HOVER[3], 0.14)
    zlight:Hide()
    local zplus = zone:CreateTexture(nil, "ARTWORK", nil, 1)
    zplus:SetSize(14, 14)
    if atlasExists(PLUS_ATLAS) then zplus:SetAtlas(PLUS_ATLAS) else zplus:SetColorTexture(0.7, 0.62, 0.45, 0) end
    local ztext = ns.Skin.CreateLabel(zone, "small", config.dropText or L["Drop an item here to add it"])
    ztext:SetPoint("CENTER", zone, "CENTER", 10, 0)
    zplus:SetPoint("RIGHT", ztext, "LEFT", -6, 0)
    ztext:SetTextColor(0.7, 0.62, 0.45)
    -- carrying an item lights the box up (the pointer over it, gold): it invites the drop
    local function paintZone()
        local carrying = GetCursorInfo and GetCursorInfo() == "item"
        local over = zone:IsMouseOver()
        if carrying and over then
            zedge.Color(BRONZE_HOVER[1], BRONZE_HOVER[2], BRONZE_HOVER[3], 1); zlight:Show(); ztext:SetTextColor(1, 0.84, 0.5)
        elseif carrying then
            zedge.Color(BRONZE[1], BRONZE[2], BRONZE[3], 1); zlight:Hide(); ztext:SetTextColor(0.9, 0.78, 0.5)
        else
            zedge.Color(RULE[1], RULE[2], RULE[3], 0.9); zlight:Hide(); ztext:SetTextColor(0.7, 0.62, 0.45)
        end
    end
    zone.Paint = paintZone
    local function drop()
        local kind, id, link = GetCursorInfo()
        if kind ~= "item" or type(id) ~= "number" then return end
        ClearCursor()
        if config.add then config.add(id, link) end
        list:Refresh()
    end
    zone:SetScript("OnReceiveDrag", drop)
    zone:SetScript("OnClick", drop)
    zone:SetScript("OnEnter", paintZone)
    zone:SetScript("OnLeave", paintZone)
    zone:RegisterEvent("CURSOR_CHANGED")
    zone:SetScript("OnEvent", paintZone)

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
        local more = #ids > rows
        self.track:SetShown(more); self.thumb:SetShown(more)
        if more then
            local h = body:GetHeight() - 8
            h = (type(h) == "number" and h > 0) and h or rows * ROW_H - 4
            local size = math.max(16, h * rows / #ids)
            self.thumb:SetHeight(size)
            self.thumb:ClearAllPoints()
            local travel = h - size
            local at = maxOffset > 0 and (self.offset / maxOffset) or 0
            self.thumb:SetPoint("TOPRIGHT", body, "TOPRIGHT", -3, -4 - travel * at)
        end
        if clear.SetEnabled then clear:SetEnabled(#ids > 0) end
    end

    stack.y = stack.y - height - stack.spacing
    stack.empty = false
    table.insert(stack.controls, list)
    list:Refresh()
    return list
end
