local _, ns = ...

local UI = ns.UI
local L = ns.L
local D = ns.Data
local STATUS = ns.STATUS

local FRAME_WIDTH = 960
local FRAME_HEIGHT = 604
local LEFT_WIDTH = 268
local BANNER_HEIGHT = 108
local QUEST_WIDTH = 318

local frame

local function savePosition()
    if not frame or not ns.db then
        return
    end
    local point, _, relativePoint, x, y = frame:GetPoint(1)
    if point then
        ns.db.window.point = point
        ns.db.window.relativePoint = relativePoint
        ns.db.window.x = x
        ns.db.window.y = y
    end
end

local function restorePosition()
    frame:ClearAllPoints()
    local w = ns.db and ns.db.window
    if w and w.point then
        frame:SetPoint(w.point, UIParent, w.relativePoint or w.point, w.x or 0, w.y or 0)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    end
    frame:SetScale((w and w.scale) or 1)
end

local function overallProgress()
    local seen = {}
    local done, total = 0, 0
    for _, d in ipairs(D.Dungeons) do
        for _, id in ipairs(d.quests) do
            if not seen[id] then
                seen[id] = true
                local q = D.Quests[id]
                local status = ns:GetStatus(id)
                local repeatable = UI.IsRepeatable(q)
                if status ~= STATUS.UNAVAILABLE and not repeatable then
                    total = total + 1
                    if status == STATUS.DONE then
                        done = done + 1
                    end
                end
            end
        end
    end
    return done, total
end

local function createBanner(parent)
    local banner = CreateFrame("Frame", nil, parent)
    banner:SetHeight(BANNER_HEIGHT)

    local art = banner:CreateTexture(nil, "BACKGROUND")
    art:SetAllPoints()
    banner.art = art

    local shade = banner:CreateTexture(nil, "BORDER")
    shade:SetAllPoints()
    shade:SetColorTexture(1, 1, 1, 1)
    if shade.SetGradient and CreateColor then
        shade:SetGradient("HORIZONTAL", CreateColor(0, 0, 0, 0.88), CreateColor(0, 0, 0, 0.12))
    else
        shade:SetColorTexture(0, 0, 0, 0.5)
    end
    local floor = banner:CreateTexture(nil, "BORDER", nil, 1)
    floor:SetPoint("BOTTOMLEFT")
    floor:SetPoint("BOTTOMRIGHT")
    floor:SetHeight(40)
    floor:SetColorTexture(1, 1, 1, 1)
    if floor.SetGradient and CreateColor then
        floor:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0.7), CreateColor(0, 0, 0, 0))
    else
        floor:SetColorTexture(0, 0, 0, 0.3)
    end

    for _, side in ipairs({ "TOP", "BOTTOM" }) do
        local edge = UI.CreateLine(banner, 0.62, 0.44, 0.22, 0.9)
        edge:SetDrawLayer("OVERLAY")
        edge:SetHeight(1)
        edge:SetPoint(side .. "LEFT")
        edge:SetPoint(side .. "RIGHT")
    end
    for _, side in ipairs({ "LEFT", "RIGHT" }) do
        local edge = UI.CreateLine(banner, 0.62, 0.44, 0.22, 0.9)
        edge:SetDrawLayer("OVERLAY")
        edge:SetWidth(1)
        edge:SetPoint("TOP" .. side)
        edge:SetPoint("BOTTOM" .. side)
    end

    local title = UI.CreateText(banner, "ARTWORK", "GameFontNormalHuge")
    title:SetPoint("TOPLEFT", 16, -14)
    title:SetJustifyH("LEFT")
    title:SetWordWrap(false)
    UI.Font(title, 1, 0.86, 0.45, true)
    banner.title = title

    local meta = UI.CreateText(banner, "ARTWORK", "GameFontHighlight")
    meta:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 1, -6)
    meta:SetJustifyH("LEFT")
    UI.Font(meta, nil, nil, nil, true)
    banner.meta = meta

    local pin = UI.CreatePinButton(banner, 22)
    pin:SetPoint("BOTTOMLEFT", banner, "BOTTOMLEFT", 14, 10)
    banner.pin = pin

    local where = UI.CreateText(banner, "ARTWORK", "GameFontHighlightSmall")
    where:SetPoint("LEFT", pin, "RIGHT", 4, 0)
    where:SetJustifyH("LEFT")
    UI.Font(where, nil, nil, nil, true)
    banner.where = where

    local bar = UI.CreateProgressBar(banner, 13)
    bar:SetWidth(180)
    bar:SetPoint("BOTTOMRIGHT", banner, "BOTTOMRIGHT", -20, 14)
    banner.bar = bar

    local barLabel = UI.CreateText(banner, "ARTWORK", "GameFontHighlightSmall")
    barLabel:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", 0, 8)
    barLabel:SetJustifyH("RIGHT")
    UI.Font(barLabel, nil, nil, nil, true)
    banner.barLabel = barLabel

    title:SetPoint("RIGHT", banner, "RIGHT", -16, 0)
    return banner
end

local function updateBanner()
    local banner = frame.banner
    local d = ns.selectedDungeon and ns.dungeonByKey[ns.selectedDungeon]
    if not d then
        banner.title:SetText(L.TITLE)
        banner.meta:SetText("")
        banner.where:SetText("")
        banner.pin:Hide()
        banner.bar:Hide()
        banner.barLabel:SetText("")
        banner.art:SetColorTexture(0.05, 0.04, 0.03, 1)
        return
    end
    if d.art then
        banner.art:SetTexture(d.art)
        local width = banner:GetWidth()
        if not width or width < 50 then
            width = FRAME_WIDTH - LEFT_WIDTH - 40
        end
        banner.art:SetTexCoord(UI.ArtBannerCoords(d, width, BANNER_HEIGHT))
    else
        banner.art:SetColorTexture(0.05, 0.04, 0.03, 1)
    end
    banner.title:SetText(ns:DungeonName(d))

    local parts = { ns:LevelRange(d), L.META_PLAYERS:format(d.players or 5) }
    if d.raid then
        parts[#parts + 1] = L.TAG_RAID
    end
    if d.new then
        parts[#parts + 1] = UI.Colorize(L.TAG_NEW_LONG, UI.color.blue)
    end
    banner.meta:SetText(table.concat(parts, UI.Colorize("  ·  ", UI.color.dim)))

    local entrance = d.ent and d.ent[1]
    if entrance then
        local loc = { m = entrance[1], x = entrance[2], y = entrance[3] }
        banner.pin:SetLocation(loc, L.ENTRANCE_PIN:format(ns:DungeonName(d)))
        banner.where:SetText(L.ENTRANCE_AT:format(ns:LocationText(loc)))
    else
        banner.pin:Hide()
        banner.where:SetText("")
    end

    local s = ns:GetSummary(d)
    if s.total > 0 then
        banner.bar:Show()
        banner.bar:SetProgress(s.done, s.total)
        local bits = {}
        if s.turnin > 0 then
            bits[#bits + 1] = UI.Colorize(L.SUM_TURNIN:format(s.turnin), UI.color.gold)
        end
        if s.active > 0 then
            bits[#bits + 1] = L.SUM_ACTIVE:format(s.active)
        end
        if s.available > 0 then
            bits[#bits + 1] = UI.Colorize(L.SUM_AVAILABLE:format(s.available), UI.color.gold)
        end
        if #bits == 0 then
            bits[1] = s.done >= s.total and UI.Colorize(L.SUM_COMPLETE, UI.color.green) or L.SUM_COMPLETED
        end
        banner.barLabel:SetText(table.concat(bits, UI.Colorize("  ·  ", UI.color.dim)))
    else
        banner.bar:Hide()
        banner.barLabel:SetText(UI.Colorize(L.SUM_NONE, UI.color.dim))
    end
end

local function updateHeader()
    local done, total = overallProgress()
    frame.overall:SetProgress(done, total)
    frame.overallLabel:SetText(L.OVERALL)
    frame.overview:SetText(L.BTN_OVERVIEW)
    if frame.filter and frame.filter.SetText then
        frame.filter:SetText(L.BTN_FILTER)
    end
end

local function setupFilter(dropdown)
    local function refresh()
        ns:RefreshUI(true)
    end
    local entries = {
        { "completed", "FILTER_COMPLETED" },
        { "unavailable", "FILTER_UNAVAILABLE" },
        { "otherClass", "FILTER_OTHER_CLASS" },
        { "otherFaction", "FILTER_OTHER_FACTION" },
    }
    dropdown:SetupMenu(function(_, root)
        root:CreateTitle(L.FILTER_TITLE)
        for _, entry in ipairs(entries) do
            local key, label = entry[1], entry[2]
            root:CreateCheckbox(L[label], function()
                return ns.db.filters[key]
            end, function()
                ns.db.filters[key] = not ns.db.filters[key]
                refresh()
            end)
        end
    end)
end

local function createFrame()
    frame = CreateFrame("Frame", "DungeonQuestCodexFrame", UIParent, "PortraitFrameTemplate")
    frame:SetSize(FRAME_WIDTH, FRAME_HEIGHT)
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:Hide()
    if frame.SetTitle then
        frame:SetTitle(L.TITLE)
    end
    if frame.SetPortraitTextureRaw and UI.HasFile(UI.ICON_LARGE) then
        frame:SetPortraitTextureRaw(UI.ICON_LARGE)
    elseif frame.SetPortraitAtlasRaw and UI.HasAtlas("Dungeon") then
        frame:SetPortraitAtlasRaw("Dungeon")
    elseif frame.SetPortraitToAsset then
        frame:SetPortraitToAsset("Interface\\Icons\\INV_Misc_Book_09")
    end

    local back = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
    back:SetPoint("TOPLEFT", 2, -21)
    back:SetPoint("BOTTOMRIGHT", -2, 2)
    if not UI.SetAtlas(back, "Legacy-Challenge-BG") then
        back:SetColorTexture(0.045, 0.035, 0.028, 0.96)
    end

    local drag = CreateFrame("Frame", nil, frame)
    drag:SetPoint("TOPLEFT", 60, 0)
    drag:SetPoint("TOPRIGHT", -28, 0)
    drag:SetHeight(22)
    drag:EnableMouse(true)
    drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart", function()
        frame:StartMoving()
    end)
    drag:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        savePosition()
    end)

    local overallLabel = UI.CreateText(frame, "ARTWORK", "GameFontNormalSmall")
    overallLabel:SetPoint("TOPLEFT", frame, "TOPLEFT", 68, -31)
    overallLabel:SetTextColor(unpack(UI.color.title))
    frame.overallLabel = overallLabel
    local overall = UI.CreateProgressBar(frame, 13)
    overall:SetPoint("TOPLEFT", frame, "TOPLEFT", 70, -48)
    overall:SetWidth(LEFT_WIDTH - 76)
    frame.overall = overall

    local list = ns.DungeonList:Create(frame)
    list:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -92)
    list:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 8, 8)
    list:SetWidth(LEFT_WIDTH)

    local divider = frame:CreateTexture(nil, "ARTWORK")
    divider:SetPoint("TOPLEFT", frame, "TOPLEFT", LEFT_WIDTH + 12, -24)
    divider:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", LEFT_WIDTH + 12, 6)
    divider:SetWidth(12)
    if not UI.SetAtlas(divider, "Legacy-Tree-Frame-divider-Vertical") then
        divider:SetWidth(1)
        divider:SetColorTexture(0.62, 0.44, 0.22, 0.5)
    end

    local rightX = LEFT_WIDTH + 28
    local banner = createBanner(frame)
    banner:SetPoint("TOPLEFT", frame, "TOPLEFT", rightX, -30)
    banner:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -12, -30)
    frame.banner = banner

    local toolbarY = -(30 + BANNER_HEIGHT + 8)
    local overview = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    overview:SetSize(110, 22)
    overview:SetPoint("TOPLEFT", frame, "TOPLEFT", rightX, toolbarY)
    overview:SetNormalFontObject(UI.FontObject("GameFontNormal"))
    overview:SetHighlightFontObject(UI.FontObject("GameFontHighlight"))
    overview:SetScript("OnClick", function()
        UI.PlayClick()
        ns:SelectQuest(nil)
    end)
    overview:SetScript("OnEnter", function(self)
        UI.ShowTooltip(self, L.BTN_OVERVIEW, L.BTN_OVERVIEW_TIP)
    end)
    overview:SetScript("OnLeave", UI.HideTooltip)
    frame.overview = overview

    local settings = UI.CreateIconButton(frame, 20, { "QuestLog-icon-setting", "common-icon-rotateright" }, "BTN_SETTINGS", "BTN_SETTINGS_TIP", function()
        ns:OpenOptions()
    end)
    settings:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -16, toolbarY - 1)
    frame.settings = settings

    local ok, dropdown = pcall(CreateFrame, "DropdownButton", nil, frame, "WowStyle1FilterDropdownTemplate")
    if ok and dropdown and dropdown.SetupMenu then
        dropdown:SetPoint("RIGHT", settings, "LEFT", -12, 0)
        local good = pcall(setupFilter, dropdown)
        if not good then
            dropdown:Hide()
        end
        frame.filter = dropdown
    end

    local contentY = toolbarY - 30
    local quests = ns.QuestList:Create(frame)
    quests:SetPoint("TOPLEFT", frame, "TOPLEFT", rightX, contentY)
    quests:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", rightX, 8)
    quests:SetWidth(QUEST_WIDTH)

    local split = UI.CreateLine(frame, 0.62, 0.44, 0.22, 0.35)
    split:SetWidth(1)
    split:SetPoint("TOPLEFT", frame, "TOPLEFT", rightX + QUEST_WIDTH + 6, contentY)
    split:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", rightX + QUEST_WIDTH + 6, 8)

    local detail = ns.Detail:Create(frame)
    detail:SetPoint("TOPLEFT", frame, "TOPLEFT", rightX + QUEST_WIDTH + 12, contentY)
    detail:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 8)

    frame:SetScript("OnShow", function()
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_OPEN then
            PlaySound(SOUNDKIT.IG_QUEST_LIST_OPEN)
        end
        ns:InvalidateStatus()
        ns:RefreshUI(false)
    end)
    frame:SetScript("OnHide", function()
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_CLOSE then
            PlaySound(SOUNDKIT.IG_QUEST_LIST_CLOSE)
        end
    end)

    if UISpecialFrames then
        table.insert(UISpecialFrames, "DungeonQuestCodexFrame")
    end
    restorePosition()
    return frame
end

local function defaultDungeon()
    if ns.db.autoSelect then
        local list = ns:CurrentDungeons()
        if list and list[1] then
            if ns.selectedDungeon then
                local current = ns.dungeonByKey[ns.selectedDungeon]
                if current and current.map == list[1].map then
                    return current.key
                end
            end
            if ns.db.lastDungeon then
                local last = ns.dungeonByKey[ns.db.lastDungeon]
                if last and last.map == list[1].map then
                    return last.key
                end
            end
            return list[1].key
        end
    end
    if ns.selectedDungeon and ns.dungeonByKey[ns.selectedDungeon] then
        return ns.selectedDungeon
    end
    if ns.db.lastDungeon and ns.dungeonByKey[ns.db.lastDungeon] then
        return ns.db.lastDungeon
    end
    local level = ns.player.level or 1
    for _, d in ipairs(D.Dungeons) do
        if level <= d.max and ns:GetSummary(d).total > 0 then
            return d.key
        end
    end
    return D.Dungeons[1] and D.Dungeons[1].key
end

function ns:RefreshUI(keepScroll)
    if not frame or not frame:IsShown() then
        return
    end
    updateHeader()
    ns.DungeonList:Refresh(keepScroll)
    local d = ns.selectedDungeon and ns.dungeonByKey[ns.selectedDungeon]
    updateBanner()
    ns.QuestList:SetDungeon(d, keepScroll)
    if not d then
        ns.Detail:RenderEmpty()
        return
    end
    if ns.selectedQuest and D.Quests[ns.selectedQuest] then
        ns.Detail:RenderQuest(ns.selectedQuest, d, not keepScroll)
    else
        ns.Detail:RenderDungeon(d, not keepScroll)
    end
end

function ns:SelectDungeon(key, questID)
    local d = ns.dungeonByKey[key]
    if not d then
        return
    end
    ns.selectedDungeon = key
    ns.selectedQuest = questID
    if ns.db then
        ns.db.lastDungeon = key
    end
    if not frame or not frame:IsShown() then
        return
    end
    updateBanner()
    ns.DungeonList:UpdateRows()
    ns.QuestList:SetDungeon(d, false)
    if questID and D.Quests[questID] then
        ns.Detail:RenderQuest(questID, d, true)
        ns.QuestList:ScrollTo(questID)
    else
        ns.Detail:RenderDungeon(d, true)
    end
end

function ns:SelectQuest(id)
    ns.selectedQuest = id
    if not frame or not frame:IsShown() then
        return
    end
    local d = ns.selectedDungeon and ns.dungeonByKey[ns.selectedDungeon]
    ns.QuestList:UpdateRows()
    if id and D.Quests[id] then
        ns.Detail:RenderQuest(id, d, true)
    elseif d then
        ns.Detail:RenderDungeon(d, true)
    end
end

function ns:ShowQuest(id)
    if not D.Quests[id] then
        return
    end
    if ns.QuestList:Contains(id) then
        ns:SelectQuest(id)
        ns.QuestList:ScrollTo(id)
        return
    end
    ns:SelectQuest(id)
end

function ns:Open(key, questID)
    if not ns.dataReady or not ns.db then
        return
    end
    if not frame then
        local ok, err = pcall(createFrame)
        if not ok then
            frame = nil
            ns:Print(L.ERROR_UI:format(tostring(err)))
            return
        end
    end
    ns:UpdatePlayer()
    ns:InvalidateStatus()
    local target = key or defaultDungeon()
    if key or target ~= ns.selectedDungeon then
        ns.selectedQuest = questID
    end
    ns.selectedDungeon = target
    if ns.db then
        ns.db.lastDungeon = target
    end
    if frame:IsShown() then
        ns:RefreshUI(false)
    else
        frame:Show()
    end
    ns.DungeonList:ScrollTo(target)
    if ns.selectedQuest then
        ns.QuestList:ScrollTo(ns.selectedQuest)
    end
end

function ns:Toggle()
    if frame and frame:IsShown() then
        frame:Hide()
    else
        ns:Open()
    end
end

function ns:IsOpen()
    return frame ~= nil and frame:IsShown()
end

function ns:ApplyWindowScale()
    if frame then
        frame:SetScale((ns.db and ns.db.window.scale) or 1)
    end
end

function ns:ResetWindow()
    if ns.db then
        ns.db.window.point = nil
        ns.db.window.scale = 1
    end
    if frame then
        restorePosition()
    end
end

local lastSignature

local function addQuestState(parts, id)
    parts[#parts + 1] = tostring(ns:GetStatus(id))
    local list = ns:GetLiveObjectives(id)
    if list then
        for i = 1, #list do
            local objective = list[i]
            parts[#parts + 1] = (objective.finished and "f" or "u") .. tostring(objective.numFulfilled or 0)
        end
    end
end

local function stateSignature()
    local parts = { tostring(ns.player.level), ns.selectedDungeon or "", tostring(ns.selectedQuest or 0), ns.currentDungeon and ns.currentDungeon.key or "" }
    for _, d in ipairs(D.Dungeons) do
        local s = ns:GetSummary(d)
        parts[#parts + 1] = s.done .. "." .. s.turnin .. "." .. s.active .. "." .. s.available .. "." .. s.locked .. "." .. s.hidden
    end
    local d = ns.selectedDungeon and ns.dungeonByKey[ns.selectedDungeon]
    if d then
        for _, id in ipairs(d.quests) do
            addQuestState(parts, id)
        end
    end
    local selected = ns.selectedQuest
    if selected and D.Quests[selected] then
        local chain = ns:GetChain(selected)
        for i = 1, #chain do
            addQuestState(parts, chain[i])
        end
        local leadIns = ns:GetLeadIns(selected)
        if leadIns then
            for i = 1, #leadIns do
                parts[#parts + 1] = tostring(ns:GetStatus(leadIns[i]))
            end
        end
    end
    return table.concat(parts, "|")
end

ns:Listen("REFRESH", function()
    if not frame or not frame:IsShown() then
        return
    end
    local ok, signature = pcall(stateSignature)
    if ok and signature == lastSignature then
        return
    end
    lastSignature = ok and signature or nil
    ns:RefreshUI(true)
end)
