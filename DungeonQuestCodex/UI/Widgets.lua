local _, ns = ...

local UI = ns.UI
local L = ns.L

local function playClick()
    if PlaySound and SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON then
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    end
end
UI.PlayClick = playClick

local ownTooltip

local function pickTooltip()
    if not UI.UsesOwnFont() then
        return GameTooltip
    end
    if not ownTooltip then
        ownTooltip = CreateFrame("GameTooltip", "DungeonQuestCodexTooltip", UIParent, "GameTooltipTemplate")
    end
    return ownTooltip
end

local function applyTooltipFonts()
    for i = 1, ownTooltip:NumLines() do
        local line = _G["DungeonQuestCodexTooltipTextLeft" .. i]
        if line then
            line:SetFontObject(UI.FontObject(i == 1 and "GameTooltipHeaderText" or "GameTooltipText"))
        end
    end
end

function UI.ShowTooltip(owner, title, ...)
    local tooltip = pickTooltip()
    if not tooltip then
        return
    end
    tooltip:SetOwner(owner, "ANCHOR_RIGHT")
    tooltip:SetText(title or "", 1, 0.82, 0)
    for i = 1, select("#", ...) do
        local line = select(i, ...)
        if line and line ~= "" then
            tooltip:AddLine(line, 0.93, 0.89, 0.82, true)
        end
    end
    if tooltip == ownTooltip then
        applyTooltipFonts()
    end
    tooltip:Show()
end

function UI.HideTooltip()
    if GameTooltip then
        GameTooltip:Hide()
    end
    if ownTooltip then
        ownTooltip:Hide()
    end
end

function UI.CreateScrollBar(parent, scrollBox)
    local scrollBar = CreateFrame("EventFrame", nil, parent, "MinimalScrollBar")
    scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 6, -2)
    scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 6, 2)
    if scrollBar.SetHideIfUnscrollable then
        scrollBar:SetHideIfUnscrollable(true)
    end
    return scrollBar
end

function UI.FadeScrollEdges(scrollBox, length)
    if scrollBox.SetEdgeFadeLength then
        scrollBox:SetEdgeFadeLength(length)
    end
end

function UI.CreateList(parent, extent, initializer, spacing)
    local scrollBox = CreateFrame("Frame", nil, parent, "WowScrollBoxList")
    local scrollBar = UI.CreateScrollBar(parent, scrollBox)
    local view = CreateScrollBoxListLinearView(0, 0, 0, 0, spacing or 0)
    if type(extent) == "function" then
        view:SetElementExtentCalculator(extent)
    else
        view:SetElementExtent(extent)
    end
    view:SetElementInitializer("Button", initializer)
    ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, view)
    UI.FadeScrollEdges(scrollBox, 8)
    return scrollBox, scrollBar, view
end

function UI.SetListData(scrollBox, items, retain)
    local provider = CreateDataProvider(items)
    scrollBox:SetDataProvider(provider, retain and ScrollBoxConstants.RetainScrollPosition or ScrollBoxConstants.DiscardScrollPosition)
end

function UI.CreateScrollArea(parent)
    local scrollBox = CreateFrame("Frame", nil, parent, "WowScrollBox")
    local scrollBar = UI.CreateScrollBar(parent, scrollBox)
    local content = CreateFrame("Frame", nil, scrollBox)
    content.scrollable = true
    content:SetSize(10, 10)
    local view = CreateScrollBoxLinearView(0, 0, 0, 0, 0)
    if view.SetPanExtent then
        view:SetPanExtent(36)
    end
    ScrollUtil.InitScrollBoxWithScrollBar(scrollBox, scrollBar, view)
    UI.FadeScrollEdges(scrollBox, 10)
    return scrollBox, scrollBar, content
end

function UI.RefreshScrollArea(scrollBox, toTop)
    scrollBox:FullUpdate(ScrollBoxConstants.UpdateImmediately)
    if toTop then
        scrollBox:ScrollToBegin(ScrollBoxConstants.NoScrollInterpolation)
    end
end

function UI.CreatePinButton(parent, size)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(size or 20, size or 20)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    UI.SetFirstAtlas(icon, false, "Waypoint-MapPin-Untracked", "Waypoint-MapPin-Tracked")
    button.icon = icon
    local glow = button:CreateTexture(nil, "HIGHLIGHT")
    glow:SetAllPoints()
    UI.SetFirstAtlas(glow, false, "Waypoint-MapPin-Tracked", "Waypoint-MapPin-Untracked")
    glow:SetBlendMode("ADD")
    glow:SetAlpha(0.7)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetScript("OnClick", function(self, mouseButton)
        if not self.loc then
            return
        end
        playClick()
        if mouseButton == "RightButton" or (IsShiftKeyDown and IsShiftKeyDown()) then
            ns:ShowOnMap(self.loc)
        else
            ns:SetWaypoint(self.loc, self.title)
        end
    end)
    button:SetScript("OnEnter", function(self)
        UI.ShowTooltip(self, L.PIN_TITLE, self.title, ns:LocationText(self.loc), L.PIN_HINT)
    end)
    button:SetScript("OnLeave", UI.HideTooltip)
    function button:SetLocation(loc, title)
        self.loc = loc
        self.title = title
        self:SetShown(ns:CanWaypoint(loc))
    end
    button:Hide()
    return button
end

function UI.CreateProgressBar(parent, height)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetHeight(height or 13)
    bar:SetMinMaxValues(0, 1)
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetPoint("TOPLEFT", 0, 0)
    bg:SetPoint("BOTTOMRIGHT", 0, -3)
    if not UI.SetAtlas(bg, "Legacy-Progressbar-BG") then
        bg:SetColorTexture(0, 0, 0, 0.6)
    end
    local filled = false
    if UI.HasAtlas("Legacy-Progressbar-Fill") then
        local ok, success = pcall(bar.SetStatusBarTexture, bar, "Legacy-Progressbar-Fill")
        filled = ok and success ~= false
    end
    if not filled then
        bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
        bar:SetStatusBarColor(0.2, 0.68, 0.22, 1)
    end
    local frame = bar:CreateTexture(nil, "OVERLAY")
    if UI.SetAtlas(frame, "Legacy-Progressbar-Frame") then
        frame:SetPoint("TOPLEFT", -8, 7)
        frame:SetPoint("BOTTOMRIGHT", 8, -10)
    end
    local text = bar:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    text:SetPoint("CENTER", 0, 0)
    bar.text = text
    function bar:SetProgress(done, total)
        if total and total > 0 then
            self:SetValue(done / total)
            self.text:SetText(done .. " / " .. total)
        else
            self:SetValue(0)
            self.text:SetText("")
        end
    end
    return bar
end

function UI.CreateMiniBar(parent, height)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetHeight(height or 2)
    bar:SetMinMaxValues(0, 1)
    bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    bar:SetStatusBarColor(0.3, 0.78, 0.3, 1)
    bar:SetValue(0)
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(1, 1, 1, 0.07)
    function bar:SetProgress(done, total)
        local fraction = 0
        if total and total > 0 then
            fraction = math.max(0, math.min(1, done / total))
        end
        self:SetValue(fraction)
        if fraction >= 1 then
            self:SetStatusBarColor(1, 0.82, 0, 1)
        else
            self:SetStatusBarColor(0.3, 0.78, 0.3, 1)
        end
    end
    return bar
end

function UI.CreateRowBackground(row, base)
    local bg = row:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    if not UI.SetAtlas(bg, base) then
        bg:SetColorTexture(0.07, 0.055, 0.04, 0.85)
    end
    local selected = row:CreateTexture(nil, "BORDER")
    selected:SetAllPoints()
    if not UI.SetAtlas(selected, base .. "-selected") then
        selected:SetColorTexture(1, 0.82, 0, 0.18)
    end
    selected:Hide()
    local hover = row:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    if UI.SetAtlas(hover, base .. "-hover") then
        hover:SetBlendMode("ADD")
    else
        hover:SetColorTexture(1, 1, 1, 0.06)
    end
    row.bg = bg
    row.selected = selected
    return bg, selected, hover
end

function UI.CreateLine(parent, r, g, b, a)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(r or 0.62, g or 0.44, b or 0.22, a or 0.55)
    return line
end

function UI.CreateIconButton(parent, size, atlasList, titleKey, textKey, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(size, size)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("CENTER")
    UI.FitAtlas(icon, size, unpack(atlasList))
    button.icon = icon
    local glow = button:CreateTexture(nil, "HIGHLIGHT")
    glow:SetPoint("CENTER")
    UI.FitAtlas(glow, size, unpack(atlasList))
    glow:SetBlendMode("ADD")
    glow:SetAlpha(0.5)
    button:SetScript("OnEnter", function(self)
        UI.ShowTooltip(self, L[titleKey], L[textKey])
    end)
    button:SetScript("OnLeave", UI.HideTooltip)
    button:SetScript("OnClick", function(self, mouseButton)
        playClick()
        if onClick then
            onClick(self, mouseButton)
        end
    end)
    return button
end
