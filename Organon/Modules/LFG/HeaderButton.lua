-- Organon: a filter button that lives inside one of Blizzard's category header rows of the Group Browser
-- ("Groups", "Players"). It scrolls with the list, shows an "n active" count and opens a menu in the gear menu's
-- look. Nothing of Blizzard's layout or functions is changed: the button is parented to the header row and
-- re-attached as rows are recycled. When the filters hide a whole category Blizzard removes its header, so the
-- button then waits at the top right of the list until the filters are cleared.
local _, ns = ...
local L = ns.L

local HeaderButton = {}
ns.LFGHeaderButton = HeaderButton

local FALLBACK_NORMAL, FALLBACK_OVER = "minimal-scrollbar-arrow-bottom", "minimal-scrollbar-arrow-bottom-over"

local function atlasExists(name)
    if not name then return false end
    if C_Texture and C_Texture.GetAtlasInfo then return C_Texture.GetAtlasInfo(name) ~= nil end
    return true
end

-- The scroll bar's own down arrow art, read from the game: bronze normally, grey under the mouse.
local function arrowAtlases()
    local normal, over
    local bar = _G.LFGBrowseFrame and _G.LFGBrowseFrame.ScrollBar
    local forward = bar and (bar.Forward or bar.ScrollDownButton)
    if forward then
        local t = forward.Texture or (forward.GetNormalTexture and forward:GetNormalTexture())
        if t and t.GetAtlas then normal = t:GetAtlas() end
        local o = forward.Overlay or (forward.GetHighlightTexture and forward:GetHighlightTexture())
        if o and o.GetAtlas then over = o:GetAtlas() end
    end
    if not atlasExists(normal) then normal = FALLBACK_NORMAL end
    if not atlasExists(over) or over == normal then over = FALLBACK_OVER end
    if not atlasExists(over) then over = normal end
    return normal, over
end

-- cfg: name, headerText (localized header label), isOn() -> bool, count() -> number, title, buildMenu(root),
--      onFallbackX (offset from the list's right edge), onChanged(register fn)
function HeaderButton.Create(cfg)
    local Bar = {}
    local button, driver

    local function findHeader()
        local scroll = _G.LFGBrowseFrame and _G.LFGBrowseFrame.ScrollBox
        if not (scroll and scroll.ForEachFrame) then return nil end
        local found
        scroll:ForEachFrame(function(frame)
            local label = frame.CategoryLabel
            if not found and label and label.IsShown and label:IsShown() and label.GetText and label:GetText() == cfg.headerText then
                found = frame
            end
        end)
        return found
    end

    local function openMenu(owner)
        if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
        MenuUtil.CreateContextMenu(owner, function(_, root)
            root:CreateTitle(cfg.title)
            cfg.buildMenu(root)
        end)
    end

    function Bar.Refresh()
        if not button then return end
        local count = cfg.count()
        button.count:SetText(count > 0 and string.format(L["%d active"], count) or "")
        if not button:IsShown() then Bar.Attach() end
    end

    function Bar.Attach()
        if not button then return end
        local header = findHeader()
        if not header then
            local browse = _G.LFGBrowseFrame
            local scroll = browse and browse.ScrollBox
            local spinner = browse and browse.SearchingSpinner
            local searching = browse and (browse.searching == true or (spinner and spinner.IsShown and spinner:IsShown()))
            if scroll and cfg.count() > 0 and browse:IsShown() and not searching then
                if button:GetParent() ~= browse or button.anchoredTo ~= scroll then
                    button:SetParent(browse)
                    button:ClearAllPoints()
                    button:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", cfg.fallbackX or -34, -10)
                    button.anchoredTo = scroll
                end
                button:SetFrameLevel(browse:GetFrameLevel() + 20)
                button:Show()
            else
                button:Hide()
            end
            return
        end
        local icon = header.CollapseIcon
        if header.ExpandIcon and header.ExpandIcon.IsShown and header.ExpandIcon:IsShown() then icon = header.ExpandIcon end
        local target = icon or header
        if button:GetParent() ~= header or button.anchoredTo ~= target then
            button:SetParent(header)
            button:ClearAllPoints()
            -- vertically centered on the +/- icon, just to its left
            button:SetPoint("RIGHT", target, "LEFT", -10, 0)
            button.anchoredTo = target
        end
        button:SetFrameLevel(header:GetFrameLevel() + 5)
        button:Show()
    end

    local function build()
        local browse = _G.LFGBrowseFrame
        if not (browse and browse.ScrollBox) then return false end
        button = CreateFrame("Button", cfg.name, browse)
        button:SetSize(16, 16)
        local normal = arrowAtlases()
        button.icon = button:CreateTexture(nil, "ARTWORK")
        button.icon:SetPoint("CENTER")
        button.icon:SetAtlas(normal, true)
        button:SetSize(button.icon:GetWidth(), button.icon:GetHeight())
        button.count = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        button.count:SetPoint("RIGHT", button, "LEFT", -4, 0)
        button.count:SetTextColor(1, 0.82, 0)
        button:SetScript("OnClick", function(self)
            ns.Sounds.Play("click")
            openMenu(self)
        end)
        button:SetScript("OnEnter", function(self)
            self.icon:SetDesaturated(true)   -- grey under the mouse
            if GameTooltip then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(cfg.title)
                GameTooltip:Show()
            end
        end)
        button:SetScript("OnLeave", function(self)
            self.icon:SetDesaturated(false)
            if GameTooltip then GameTooltip:Hide() end
        end)
        button:Hide()

        -- rows are recycled while scrolling and on every list update, so look again every frame while the
        -- browser is open (a few frames' lag would show as the button jumping from its fallback spot)
        driver = CreateFrame("Frame", nil, browse)
        driver:SetScript("OnUpdate", function()
            if cfg.isOn() then Bar.Attach() end
        end)
        ns.LFGFilters.OnChanged(Bar.Refresh)
        Bar.Refresh()
        return true
    end

    -- Shows or hides the button to match the setting; builds it the first time it is wanted.
    function Bar.Update()
        local wanted = cfg.isOn()
        if wanted and not button then build() end
        if button then
            if wanted then Bar.Attach() else button:Hide() end
        end
    end

    function Bar.Start(attempt)
        attempt = attempt or 1
        if not cfg.isOn() then return end
        Bar.Update()
        if not button and attempt < 10 then C_Timer.After(2, function() Bar.Start(attempt + 1) end) end
    end

    return Bar
end
