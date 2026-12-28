local _, ns = ...

local UI = ns.UI
local L = ns.L
local D = ns.Data
local STATUS = ns.STATUS

local List = {}
ns.QuestList = List

local ROW_HEIGHT = 40

local CLASS_BITS = {
    { 1, "WARRIOR" }, { 2, "PALADIN" }, { 4, "HUNTER" }, { 8, "ROGUE" }, { 16, "PRIEST" },
    { 64, "SHAMAN" }, { 128, "MAGE" }, { 256, "WARLOCK" }, { 1024, "DRUID" },
}

function ns:ClassNames(mask)
    if not mask or mask == 0 then
        return nil
    end
    local names = {}
    for i = 1, #CLASS_BITS do
        local bit, token = CLASS_BITS[i][1], CLASS_BITS[i][2]
        if math.floor(mask / bit) % 2 == 1 then
            local name = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[token]
            if not name then
                name = token:sub(1, 1) .. token:sub(2):lower()
            end
            local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
            if color and color.r then
                name = UI.Colorize(name, { color.r, color.g, color.b })
            end
            names[#names + 1] = name
        end
    end
    if #names == 0 then
        return nil
    end
    return table.concat(names, ", ")
end

function ns:SourceShortText(source)
    if not source then
        return nil
    end
    local kind, id = source[1], source[2]
    if kind == 3 then
        local name = ns:Item(id)
        return L.ROW_ITEM_START:format(name or L.UNKNOWN)
    end
    local name, loc = ns:Entity(kind, id)
    if not name then
        return nil
    end
    if loc then
        if loc.inside then
            return name .. ", " .. L.LOC_INSIDE:format(ns:InsideName(loc.inside))
        end
        return name .. ", " .. ns:MapName(loc.m)
    end
    return name
end

function ns:RowStatusText(id, status, info, extra)
    local q = D.Quests[id]
    local color = UI.StatusColor(status)
    local text
    if status == STATUS.DONE then
        text = L.STATUS_DONE
    elseif status == STATUS.TURNIN then
        local target = q.en and ns:SourceShortText(q.en[1])
        text = target and L.ROW_TURNIN:format(target) or L.STATUS_TURNIN
    elseif status == STATUS.ACTIVE then
        local progress = ns:GetProgressText(id)
        text = progress and (L.STATUS_ACTIVE .. "  ·  " .. progress) or L.STATUS_ACTIVE
    elseif status == STATUS.FAILED then
        text = L.STATUS_FAILED
    elseif status == STATUS.AVAILABLE then
        local source = q.st and ns:SourceShortText(q.st[1])
        text = source and L.ROW_AVAILABLE:format(source) or L.STATUS_AVAILABLE
    elseif status == STATUS.LEVEL then
        text = L.STATUS_LEVEL:format(info or q.r or 0)
    elseif status == STATUS.LOCKED and info == "item" then
        text = L.STATUS_NEEDS_ITEM:format(ns:Item(extra) or L.UNKNOWN)
    elseif status == STATUS.LOCKED and info == "reputation" then
        text = L.STATUS_NEEDS_REPUTATION:format(ns:Reputation(extra))
    elseif status == STATUS.LOCKED then
        text = L.STATUS_LOCKED:format(ns:QuestLabel(info))
    else
        if info == "faction" then
            text = q.s == 1 and L.ONLY_ALLIANCE or L.ONLY_HORDE
        elseif info == "class" then
            text = L.ONLY_CLASS:format(ns:ClassNames(q.c) or "?")
        elseif info == "race" then
            text = L.ONLY_RACE
        elseif info == "skill" then
            text = L.ONLY_SKILL:format(L["SKILL_" .. q.sk[1]], q.sk[2])
        elseif info == "exclusive" then
            text = L.UNAVAILABLE_EXCLUSIVE:format(ns:QuestLabel(extra))
        elseif info == "skipped" then
            text = L.UNAVAILABLE_SKIPPED
        else
            text = L.STATUS_UNAVAILABLE
        end
    end
    return UI.Colorize(text, color)
end

function ns:QuestTags(q, includeEligibility)
    local tags = {}
    if q.f then
        if math.floor(q.f / 2) % 2 == 1 then
            tags[#tags + 1] = UI.Colorize(L.TAG_WEEKLY, UI.color.blue)
        elseif q.f % 2 == 1 then
            tags[#tags + 1] = UI.Colorize(L.TAG_REPEATABLE, UI.color.blue)
        end
        if math.floor(q.f / 128) % 2 == 1 then
            tags[#tags + 1] = UI.Colorize(L.TAG_LEADIN, UI.color.dim)
        end
        if math.floor(q.f / 8) % 2 == 1 then
            tags[#tags + 1] = UI.Colorize(L.TAG_NEW, UI.color.blue)
        end
    end
    if includeEligibility then
        if q.c then
            tags[#tags + 1] = ns:ClassNames(q.c)
        end
    end
    return tags
end

local function buildRow(row)
    row.built = true
    UI.CreateRowBackground(row, "common-button-list-mid2")

    local icon = row:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("CENTER", row, "LEFT", 19, 0)
    row.icon = icon

    local title = UI.CreateText(row, "ARTWORK", "GameFontHighlight")
    title:SetPoint("TOPLEFT", row, "TOPLEFT", 36, -6)
    title:SetPoint("RIGHT", row, "RIGHT", -8, 0)
    title:SetJustifyH("LEFT")
    title:SetWordWrap(false)
    row.title = title

    local sub = UI.CreateText(row, "ARTWORK", "GameFontHighlightSmall")
    sub:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 36, 7)
    sub:SetPoint("RIGHT", row, "RIGHT", -8, 0)
    sub:SetJustifyH("LEFT")
    sub:SetWordWrap(false)
    row.sub = sub

    row:RegisterForClicks("LeftButtonUp")
    row:SetScript("OnClick", function(self)
        UI.PlayClick()
        if not self.questID then
            return
        end
        if IsModifiedClick and IsModifiedClick("CHATLINK") then
            ns:LinkQuest(self.questID)
            return
        end
        ns:SelectQuest(self.questID)
    end)
end

local function initRow(row, data)
    if not row.built then
        buildRow(row)
    end
    local id = data.id
    local q = D.Quests[id]
    row.questID = id
    local status, info, extra = ns:GetStatus(id)
    UI.ApplyStatusIcon(row.icon, status, q, 20)

    local levelText = ""
    if q.l then
        levelText = UI.Colorize("[" .. q.l .. "] ", UI.QuestLevelColor(q.l))
    end
    local nameColor = UI.color.text
    if status == STATUS.DONE then
        nameColor = UI.color.dim
    elseif status == STATUS.UNAVAILABLE then
        nameColor = UI.color.faint
    end
    row.title:SetText(levelText .. UI.Colorize(ns:QuestLabel(id), nameColor))

    local line = ns:RowStatusText(id, status, info, extra)
    local tags = ns:QuestTags(q, status ~= STATUS.UNAVAILABLE)
    if #tags > 0 then
        line = line .. UI.Colorize("  ·  ", UI.color.faint) .. table.concat(tags, UI.Colorize("  ·  ", UI.color.faint))
    end
    row.sub:SetText(line)
    row.selected:SetShown(ns.selectedQuest == id)
end

function List:Create(parent)
    local holder = CreateFrame("Frame", nil, parent)
    self.holder = holder
    local scrollBox = UI.CreateList(holder, ROW_HEIGHT, initRow, 2)
    scrollBox:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
    scrollBox:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -14, 0)
    self.scrollBox = scrollBox

    local empty = UI.CreateText(holder, "ARTWORK", "GameFontDisable")
    empty:SetPoint("TOP", holder, "TOP", -7, -40)
    empty:SetWidth(240)
    empty:SetJustifyH("CENTER")
    empty:Hide()
    self.empty = empty
    return holder
end

function List:SetDungeon(d, keepScroll)
    if not self.scrollBox then
        return
    end
    self.dungeon = d
    local items = {}
    if d then
        local visible = ns:GetVisibleQuests(d)
        for i = 1, #visible do
            items[#items + 1] = { id = visible[i] }
        end
    end
    self.items = items
    UI.SetListData(self.scrollBox, items, keepScroll)
    if d and #items == 0 then
        self.empty:SetText(#d.quests == 0 and L.EMPTY_DUNGEON or L.EMPTY_FILTERED)
        self.empty:Show()
    else
        self.empty:Hide()
    end
end

function List:Contains(id)
    if not self.items then
        return false
    end
    for i = 1, #self.items do
        if self.items[i].id == id then
            return true
        end
    end
    return false
end

function List:First()
    return self.items and self.items[1] and self.items[1].id
end

function List:UpdateRows()
    if not self.scrollBox then
        return
    end
    self.scrollBox:ForEachFrame(function(frame)
        if frame.questID then
            initRow(frame, { id = frame.questID })
        end
    end)
end

function List:ScrollTo(id)
    if not self.scrollBox or not self.items then
        return
    end
    for _, item in ipairs(self.items) do
        if item.id == id then
            self.scrollBox:ScrollToElementData(item, ScrollBoxConstants.AlignNearest or ScrollBoxConstants.AlignCenter, 0, ScrollBoxConstants.NoScrollInterpolation)
            return
        end
    end
end

function ns:LinkQuest(id)
    local link
    if GetQuestLink then
        local ok, value = pcall(GetQuestLink, id)
        if ok then
            link = value
        end
    end
    local text = link or ("[" .. ns:OriginalName(id) .. "]")
    if ChatFrameUtil and ChatFrameUtil.InsertLink then
        if ChatFrameUtil.InsertLink(text) then
            return
        end
    elseif ChatEdit_InsertLink then
        if ChatEdit_InsertLink(text) then
            return
        end
    end
    if ChatFrameUtil and ChatFrameUtil.OpenChat then
        ChatFrameUtil.OpenChat(text)
    elseif ChatFrame_OpenChat then
        ChatFrame_OpenChat(text)
    end
end
