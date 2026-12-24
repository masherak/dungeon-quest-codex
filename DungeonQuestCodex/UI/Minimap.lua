local _, ns = ...

local UI = ns.UI
local L = ns.L

local button

local function tooltipLines()
    local lines = { L.MINIMAP_LEFT, L.MINIMAP_RIGHT }
    local list = ns.dataReady and ns:CurrentDungeons()
    if list then
        local name = list[1].group and L["GROUP_" .. list[1].group] or ns:DungeonName(list[1])
        lines[#lines + 1] = " "
        lines[#lines + 1] = UI.Colorize(name, UI.color.title)
        lines[#lines + 1] = ns:SummaryText(ns:CountQuests(list))
    end
    return lines
end

local function showTooltip(owner)
    UI.ShowTooltip(owner, ns.TITLE, unpack(tooltipLines()))
end

local function updatePosition()
    if not button or not Minimap then
        return
    end
    local angle = math.rad(ns.db.minimap.angle or 208)
    local radius = (Minimap:GetWidth() / 2) + 6
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function onDragUpdate()
    local mx, my = Minimap:GetCenter()
    local px, py = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    if not mx or not px or not scale or scale == 0 then
        return
    end
    px, py = px / scale, py / scale
    local angle = math.deg(math.atan2(py - my, px - mx)) % 360
    ns.db.minimap.angle = angle
    updatePosition()
end

local function createButton()
    if button or not Minimap then
        return
    end
    button = CreateFrame("Button", "DungeonQuestCodexMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetSize(24, 24)
    background:SetPoint("CENTER", 0, 1)
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER", 0, 1)
    if UI.HasFile(UI.ICON_SMALL) then
        icon:SetTexture(UI.ICON_SMALL)
    elseif not UI.SetAtlas(icon, "Dungeon") then
        icon:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    button.icon = icon

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetSize(50, 50)
    border:SetPoint("TOPLEFT", 0, 0)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    button:SetScript("OnClick", function(_, mouseButton)
        if mouseButton == "RightButton" then
            ns:OpenOptions()
        else
            ns:Toggle()
        end
    end)
    button:SetScript("OnEnter", function(self)
        showTooltip(self)
    end)
    button:SetScript("OnLeave", UI.HideTooltip)
    button:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", onDragUpdate)
    end)
    button:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)
    updatePosition()
end

function ns:UpdateMinimapButton()
    if not ns.db then
        return
    end
    if ns.db.minimap.hide then
        if button then
            button:Hide()
        end
        return
    end
    if not button then
        local ok = pcall(createButton)
        if not ok then
            button = nil
            return
        end
    end
    if button then
        button:Show()
        updatePosition()
    end
end

ns:Listen("LOGIN", function()
    ns:UpdateMinimapButton()
end)

function DungeonQuestCodex_OnAddonCompartmentClick(_, mouseButton)
    if mouseButton == "RightButton" then
        ns:OpenOptions()
    else
        ns:Toggle()
    end
end

function DungeonQuestCodex_OnAddonCompartmentEnter(_, menuButton)
    if menuButton then
        showTooltip(menuButton)
    end
end

function DungeonQuestCodex_OnAddonCompartmentLeave()
    UI.HideTooltip()
end
