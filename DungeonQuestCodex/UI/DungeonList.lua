local _, ns = ...

local UI = ns.UI
local L = ns.L
local D = ns.Data

local List = {}
ns.DungeonList = List

local ROW_HEIGHT = 46
local HEADER_HEIGHT = 24
local ROW_SPACING = 2
local LIST_END_PADDING = 22
local TEXT_LEFT = 51
local TEXT_RIGHT = 9
local TEXT_GAP = 7
local NAME_TOP = -7
local SUB_TOP = -23
local TIP_FOUND_LIMIT = 6

local function fitBeside(row, text, top, partner)
    local taken = 0
    local partnerText = partner:GetText()
    if partnerText and partnerText ~= "" then
        taken = math.ceil(partner:GetStringWidth() or 0) + TEXT_GAP
    end
    text:SetPoint("TOPRIGHT", row, "TOPRIGHT", -(TEXT_RIGHT + taken), top)
end

local function openResult(d, found)
    local target = found and found[1]
    if target and ns.selectedDungeon == d.key then
        for i = 1, #found do
            if found[i] == ns.selectedQuest then
                target = found[i % #found + 1]
                break
            end
        end
    end
    ns:SelectDungeon(d.key, target)
end

local function addFoundLines(lines, found)
    if not found then
        return
    end
    lines[#lines + 1] = " "
    lines[#lines + 1] = UI.Colorize(L.TIP_FOUND:format(#found), UI.color.title)
    for i = 1, math.min(#found, TIP_FOUND_LIMIT) do
        lines[#lines + 1] = ns:QuestLabel(found[i])
    end
    if #found > TIP_FOUND_LIMIT then
        lines[#lines + 1] = UI.Colorize(L.AND_MORE:format(#found - TIP_FOUND_LIMIT), UI.color.dim)
    end
    if #found > 1 then
        lines[#lines + 1] = UI.Colorize(L.TIP_FOUND_NEXT, UI.color.dim)
    end
end

local function buildRow(row)
    row.built = true
    UI.CreateRowBackground(row, "common-button-list-large")

    local thumb = row:CreateTexture(nil, "ARTWORK")
    thumb:SetSize(34, 34)
    thumb:SetPoint("LEFT", 8, 0)
    row.thumb = thumb
    if row.CreateMaskTexture then
        local mask = row:CreateMaskTexture()
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(thumb)
        thumb:AddMaskTexture(mask)
    end
    local ring = row:CreateTexture(nil, "OVERLAY")
    ring:SetPoint("CENTER", thumb, "CENTER", 0, 0)
    ring:SetSize(42, 42)
    if not UI.SetAtlas(ring, "Legacy-Tree-Frame-Card-Ring") then
        ring:Hide()
    end
    row.ring = ring

    local count = UI.CreateText(row, "ARTWORK", "GameFontHighlightSmall")
    count:SetPoint("TOPRIGHT", row, "TOPRIGHT", -TEXT_RIGHT, NAME_TOP - 2)
    count:SetJustifyH("RIGHT")
    row.count = count

    local name = UI.CreateText(row, "ARTWORK", "GameFontNormal")
    name:SetPoint("TOPLEFT", row, "TOPLEFT", TEXT_LEFT, NAME_TOP)
    name:SetPoint("TOPRIGHT", row, "TOPRIGHT", -TEXT_RIGHT, NAME_TOP)
    name:SetJustifyH("LEFT")
    name:SetWordWrap(false)
    row.name = name

    local badges = UI.CreateText(row, "ARTWORK", "GameFontHighlightSmall")
    badges:SetPoint("TOPRIGHT", row, "TOPRIGHT", -TEXT_RIGHT, SUB_TOP)
    badges:SetJustifyH("RIGHT")
    row.badges = badges

    local sub = UI.CreateText(row, "ARTWORK", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", row, "TOPLEFT", TEXT_LEFT, SUB_TOP)
    sub:SetPoint("TOPRIGHT", row, "TOPRIGHT", -TEXT_RIGHT, SUB_TOP)
    sub:SetJustifyH("LEFT")
    sub:SetWordWrap(false)
    row.sub = sub

    local bar = UI.CreateMiniBar(row, 2)
    bar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", TEXT_LEFT, 6)
    bar:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -TEXT_RIGHT, 6)
    row.bar = bar

    row:SetScript("OnClick", function(self)
        UI.PlayClick()
        if self.dungeon then
            openResult(self.dungeon, self.found)
        end
    end)
    row:SetScript("OnEnter", function(self)
        local d = self.dungeon
        if not d then
            return
        end
        local s = ns:GetSummary(d)
        local lines = {}
        lines[#lines + 1] = d.min == d.max and L.TIP_LEVEL:format(d.min) or L.TIP_LEVELS:format(d.min, d.max)
        if s.total > 0 then
            lines[#lines + 1] = L.TIP_PROGRESS:format(s.done, s.total)
            if s.turnin > 0 then
                lines[#lines + 1] = UI.Colorize(L.TIP_TURNIN:format(s.turnin), UI.color.gold)
            end
            if s.active > 0 then
                lines[#lines + 1] = L.TIP_ACTIVE:format(s.active)
            end
            if s.available > 0 then
                lines[#lines + 1] = UI.Colorize(L.TIP_AVAILABLE:format(s.available), UI.color.gold)
            end
            if s.locked > 0 then
                lines[#lines + 1] = UI.Colorize(L.TIP_LOCKED:format(s.locked), UI.color.dim)
            end
        else
            lines[#lines + 1] = UI.Colorize(L.TIP_NOTHING, UI.color.dim)
        end
        addFoundLines(lines, self.found)
        UI.ShowTooltip(self, ns:DungeonName(d), unpack(lines))
    end)
    row:SetScript("OnLeave", UI.HideTooltip)
end

local function placeText(d, withNew, found)
    local parts = { UI.Colorize(d.min == d.max and tostring(d.min) or (d.min .. "-" .. d.max), UI.DungeonLevelColor(d)) }
    if found then
        parts[#parts + 1] = UI.Colorize(ns:QuestLabel(found[1]), UI.color.text)
    elseif ns.currentDungeon and ns.currentDungeon.map == d.map then
        parts[#parts + 1] = UI.Colorize(L.YOU_ARE_HERE, UI.color.green)
    else
        if d.new and withNew then
            parts[#parts + 1] = UI.Colorize(L.TAG_NEW, UI.color.blue)
        end
        local zone = d.ent and d.ent[1] and ns:MapName(d.ent[1][1]) or ""
        if zone ~= "" then
            parts[#parts + 1] = UI.Colorize(zone, UI.color.dim)
        end
    end
    return table.concat(parts, UI.Colorize("  ·  ", UI.color.faint))
end

local function initRow(row, data)
    if not row.built then
        buildRow(row)
    end
    local d = data.dungeon
    local found = data.found
    row.dungeon = d
    row.found = found
    if d.art then
        row.thumb:SetTexture(d.art)
        row.thumb:SetTexCoord(UI.ArtThumbCoords(d))
    else
        UI.SetFirstAtlas(row.thumb, false, d.raid and "Raid" or "Dungeon", "Dungeon")
        row.thumb:SetTexCoord(0, 1, 0, 1)
    end
    row.name:SetText(d.short or ns:DungeonName(d))

    local s = ns:GetSummary(d)
    row.sub:SetText(placeText(d, true, found))

    if s.total > 0 then
        local badges = {}
        if s.turnin > 0 and CreateAtlasMarkup and UI.HasAtlas("QuestTurnin") then
            badges[#badges + 1] = CreateAtlasMarkup("QuestTurnin", 12, 12) .. UI.Colorize(tostring(s.turnin), UI.color.gold)
        end
        if s.available > 0 and CreateAtlasMarkup and UI.HasAtlas("QuestNormal") then
            badges[#badges + 1] = CreateAtlasMarkup("QuestNormal", 12, 12) .. UI.Colorize(tostring(s.available), UI.color.text)
        end
        row.badges:SetText(table.concat(badges, "  "))
        local color = s.done >= s.total and UI.color.gold or UI.color.text
        row.count:SetText(UI.Colorize(s.done .. "/" .. s.total, color))
        row.bar:Show()
        row.bar:SetProgress(s.done, s.total)
        row:SetAlpha(1)
    else
        row.badges:SetText("")
        row.count:SetText("")
        row.bar:Hide()
        row:SetAlpha(0.55)
    end
    if found then
        row.badges:SetText(#found > 1 and UI.Colorize("+" .. (#found - 1), UI.color.dim) or "")
    end
    fitBeside(row, row.name, NAME_TOP, row.count)
    fitBeside(row, row.sub, SUB_TOP, row.badges)
    if d.new and not found and row.sub.IsTruncated and row.sub:IsTruncated() then
        row.sub:SetText(placeText(d, false))
    end
    row.selected:SetShown(ns.selectedDungeon == d.key)
end

local function initHeader(frame, data)
    if not frame.built then
        frame.built = true
        local text = UI.CreateText(frame, "ARTWORK", "GameFontNormalSmall")
        text:SetPoint("BOTTOMLEFT", 6, 5)
        text:SetTextColor(unpack(UI.color.title))
        frame.text = text
        local line = UI.CreateLine(frame)
        line:SetHeight(1)
        line:SetPoint("BOTTOMLEFT", 4, 2)
        line:SetPoint("BOTTOMRIGHT", -4, 2)
    end
    frame.text:SetText(data.header)
end

function List:Create(parent)
    local holder = CreateFrame("Frame", nil, parent)
    self.holder = holder

    local search = CreateFrame("EditBox", nil, holder, "SearchBoxTemplate")
    search:SetHeight(20)
    search:SetPoint("TOPLEFT", holder, "TOPLEFT", 8, 0)
    search:SetPoint("TOPRIGHT", holder, "TOPRIGHT", -4, 0)
    search:SetAutoFocus(false)
    search:HookScript("OnTextChanged", function(box)
        local text = box:GetText() or ""
        text = text:lower():gsub("^%s+", ""):gsub("%s+$", "")
        if text ~= (List.filterText or "") then
            List.filterText = text
            List:Refresh()
            if text == "" and ns.selectedDungeon then
                List:ScrollTo(ns.selectedDungeon)
            end
        end
    end)
    search:HookScript("OnEnterPressed", function()
        if (List.filterText or "") == "" then
            return
        end
        for _, item in ipairs(List.items or {}) do
            if item.dungeon then
                openResult(item.dungeon, item.found)
                return
            end
        end
    end)
    self.search = search

    local scrollBox = CreateFrame("Frame", nil, holder, "WowScrollBoxList")
    scrollBox:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -26)
    scrollBox:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -14, 0)
    local scrollBar = UI.CreateScrollBar(holder, scrollBox)
    local view = CreateScrollBoxListLinearView(0, LIST_END_PADDING, 0, 0, ROW_SPACING)
    view:SetElementExtentCalculator(function(_, data)
        return data.header and HEADER_HEIGHT or ROW_HEIGHT
    end)
    view:SetElementFactory(function(factory, data)
        if data.header then
            factory("Frame", initHeader)
        else
            factory("Button", initRow)
        end
    end)
    if view.SetPanExtent then
        view:SetPanExtent(ROW_HEIGHT)
    end
    ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, view)
    UI.FadeScrollEdges(scrollBox, 6)
    self.scrollBox = scrollBox
    self.scrollBar = scrollBar

    local empty = UI.CreateText(holder, "ARTWORK", "GameFontDisable")
    empty:SetPoint("TOP", scrollBox, "TOP", 0, -30)
    empty:Hide()
    self.empty = empty
    return holder
end

local PLAIN_LETTERS = {}
for plain, letters in pairs({ a = "áÁäÄ", c = "čČ", d = "ďĎ", e = "éÉěĚ", i = "íÍ", l = "ľĽĺĹ", n = "ňŇ", o = "óÓôÔöÖ", r = "řŘŕŔ", s = "šŠ", t = "ťŤ", u = "úÚůŮüÜ", y = "ýÝ", z = "žŽ" }) do
    for letter in letters:gmatch("[\194-\244][\128-\191]*") do
        PLAIN_LETTERS[letter] = plain
    end
end

local function fold(text)
    return (text:lower():gsub("[\194-\244][\128-\191]*", PLAIN_LETTERS))
end

local function matches(d, text)
    if text == "" or fold(ns:DungeonName(d)):find(text, 1, true) then
        return true
    end
    local found, filtered = {}, {}
    for i = 1, #d.quests do
        local id = d.quests[i]
        if fold(ns:QuestName(id)):find(text, 1, true) or fold(ns:OriginalName(id)):find(text, 1, true) then
            local list = ns:IsFilteredOut(ns:GetStatus(id)) and filtered or found
            list[#list + 1] = id
        end
    end
    for i = 1, #filtered do
        found[#found + 1] = filtered[i]
    end
    return #found > 0, #found > 0 and found or nil
end

function List:BuildItems()
    local text = fold(self.filterText or "")
    local dungeons, raids = {}, {}
    for _, d in ipairs(D.Dungeons) do
        local matched, found = matches(d, text)
        if matched then
            local list = d.raid and raids or dungeons
            list[#list + 1] = { dungeon = d, found = found }
        end
    end
    local items = {}
    for i = 1, #dungeons do
        items[#items + 1] = dungeons[i]
    end
    if #raids > 0 then
        items[#items + 1] = { header = L.HEADER_RAIDS }
        for i = 1, #raids do
            items[#items + 1] = raids[i]
        end
    end
    return items
end

function List:Refresh(keepScroll)
    if not self.scrollBox then
        return
    end
    local items = self:BuildItems()
    self.items = items
    UI.SetListData(self.scrollBox, items, keepScroll)
    self.empty:SetText(L.NO_MATCH)
    if self.search.Instructions then
        self.search.Instructions:SetText(L.SEARCH)
    end
    self.empty:SetShown(#items == 0)
end

function List:UpdateRows()
    if not self.scrollBox then
        return
    end
    self.scrollBox:ForEachFrame(function(frame)
        if frame.dungeon then
            initRow(frame, { dungeon = frame.dungeon, found = frame.found })
        end
    end)
end

function List:ScrollTo(key)
    if not self.scrollBox or not self.items then
        return
    end
    for index, item in ipairs(self.items) do
        if item.dungeon and item.dungeon.key == key then
            local lead = self.items[math.max(1, index - 4)]
            self.scrollBox:ScrollToElementData(lead, ScrollBoxConstants.AlignBegin or 0, 0, ScrollBoxConstants.NoScrollInterpolation)
            return
        end
    end
end
