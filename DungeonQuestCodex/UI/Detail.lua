local _, ns = ...

local UI = ns.UI
local L = ns.L
local D = ns.Data
local STATUS = ns.STATUS

local Detail = {}
ns.Detail = Detail

local PAD = 8
local pools = { text = {}, entity = {}, step = {}, section = {}, box = {} }
local used = { text = {}, entity = {}, step = {}, section = {}, box = {} }

local function acquire(kind, create)
    local pool = pools[kind]
    local object = table.remove(pool)
    if not object then
        object = create()
    end
    used[kind][#used[kind] + 1] = object
    object:Show()
    return object
end

local function releaseAll()
    for kind, list in pairs(used) do
        for i = #list, 1, -1 do
            local object = list[i]
            object:Hide()
            object:ClearAllPoints()
            pools[kind][#pools[kind] + 1] = object
            list[i] = nil
        end
    end
end

function Detail:Create(parent)
    local holder = CreateFrame("Frame", nil, parent)
    self.holder = holder
    local scrollBox, scrollBar, content = UI.CreateScrollArea(holder)
    scrollBox:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
    scrollBox:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -14, 0)
    self.scrollBox = scrollBox
    self.scrollBar = scrollBar
    self.content = content
    holder:SetScript("OnSizeChanged", function()
        Detail:Relayout()
    end)
    return holder
end

function Detail:Width()
    local width = self.holder and self.holder:GetWidth() or 0
    if not width or width < 120 then
        width = 330
    end
    return width - 14
end

function Detail:Begin()
    self.rendering = true
    local width = self:Width()
    releaseAll()
    self.y = -PAD
    self.width = width
    self.content:SetWidth(width)
end

function Detail:Finish(toTop)
    self.content:SetHeight(math.max(20, -self.y + PAD))
    UI.RefreshScrollArea(self.scrollBox, toTop)
    self.rendering = false
    if self.relayoutPending then
        self.relayoutPending = false
        if math.abs(self:Width() - self.width) > 0.5 then
            self:Relayout()
        end
    end
end

function Detail:Space(amount)
    self.y = self.y - amount
end

local function createText()
    local holder = CreateFrame("Frame", nil, Detail.content)
    local fs = UI.CreateText(holder, "ARTWORK", "GameFontHighlight")
    fs:SetPoint("TOPLEFT")
    fs:SetJustifyH("LEFT")
    fs:SetJustifyV("TOP")
    fs:SetWordWrap(true)
    fs:SetSpacing(2)
    holder.fs = fs
    return holder
end

function Detail:Text(text, font, color, indent, bottom)
    local holder = acquire("text", createText)
    indent = indent or 0
    local width = self.width - 2 * PAD - indent
    holder.fs:SetFontObject(UI.FontObject(font or "GameFontHighlight"))
    holder.fs:SetWidth(width)
    holder.fs:SetText(text or "")
    if color then
        holder.fs:SetTextColor(color[1], color[2], color[3])
    else
        holder.fs:SetTextColor(unpack(UI.color.text))
    end
    local height = math.max(10, holder.fs:GetStringHeight() or 12)
    holder:SetSize(width, height)
    holder:SetPoint("TOPLEFT", self.content, "TOPLEFT", PAD + indent, self.y)
    self.y = self.y - height - (bottom or 4)
    return holder
end

local function createBullet()
    local holder = CreateFrame("Frame", nil, Detail.content)
    local icon = holder:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 0, -2)
    holder.icon = icon
    local fs = UI.CreateText(holder, "ARTWORK", "GameFontHighlight")
    fs:SetPoint("TOPLEFT", 18, 0)
    fs:SetJustifyH("LEFT")
    fs:SetJustifyV("TOP")
    fs:SetWordWrap(true)
    fs:SetSpacing(2)
    holder.fs = fs
    holder.isBullet = true
    return holder
end

pools.bullet = {}
used.bullet = {}

function Detail:Bullet(text, state, color)
    local holder = acquire("bullet", createBullet)
    local width = self.width - 2 * PAD
    holder.fs:SetWidth(width - 18)
    holder.fs:SetText(text or "")
    local c = color or UI.color.text
    if state == true then
        UI.FitAtlas(holder.icon, 12, "UI-QuestTracker-Tracker-Check", "common-icon-checkmark")
        c = color or UI.color.green
        holder.icon:SetDesaturated(false)
        holder.icon:SetAlpha(1)
    else
        UI.FitAtlas(holder.icon, 8, "UI-QuestTracker-Objective-Nub", "common-icon-forwardarrow")
        holder.icon:SetDesaturated(false)
        holder.icon:SetAlpha(0.9)
    end
    holder.icon:ClearAllPoints()
    holder.icon:SetPoint("CENTER", holder, "TOPLEFT", 7, -7)
    holder.fs:SetTextColor(c[1], c[2], c[3])
    local height = math.max(14, holder.fs:GetStringHeight() or 14)
    holder:SetSize(width, height)
    holder:SetPoint("TOPLEFT", self.content, "TOPLEFT", PAD, self.y)
    self.y = self.y - height - 4
    return holder
end

local function createSection()
    local holder = CreateFrame("Frame", nil, Detail.content)
    holder:SetHeight(20)
    local fs = UI.CreateText(holder, "ARTWORK", "GameFontNormalSmall")
    fs:SetPoint("BOTTOMLEFT", 0, 5)
    fs:SetTextColor(unpack(UI.color.title))
    holder.fs = fs
    local line = UI.CreateLine(holder)
    line:SetHeight(1)
    line:SetPoint("BOTTOMLEFT", 0, 1)
    line:SetPoint("BOTTOMRIGHT", 0, 1)
    holder.line = line
    return holder
end

function Detail:Section(text)
    self.y = self.y - 8
    local holder = acquire("section", createSection)
    holder:SetWidth(self.width - 2 * PAD)
    holder.fs:SetText(text or "")
    holder:SetPoint("TOPLEFT", self.content, "TOPLEFT", PAD, self.y)
    self.y = self.y - 20 - 6
    return holder
end

local function createEntity()
    local row = CreateFrame("Button", nil, Detail.content)
    local bg = row:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    if not UI.SetAtlas(bg, "Legacy-Challenge-Cards-Bar") then
        bg:SetColorTexture(0, 0, 0, 0.35)
    end
    row.bg = bg
    local hover = row:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 0.82, 0, 0.07)
    row.hover = hover
    local icon = row:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("CENTER", row, "LEFT", 16, 0)
    row.icon = icon
    local title = UI.CreateText(row, "ARTWORK", "GameFontHighlight")
    title:SetPoint("TOPLEFT", 32, -5)
    title:SetJustifyH("LEFT")
    title:SetWordWrap(false)
    row.title = title
    local sub = UI.CreateText(row, "ARTWORK", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
    sub:SetJustifyH("LEFT")
    sub:SetJustifyV("TOP")
    sub:SetWordWrap(true)
    sub:SetSpacing(1)
    row.sub = sub
    row.pin = UI.CreatePinButton(row, 22)
    row.pin:SetPoint("RIGHT", row, "RIGHT", -6, 0)
    row:SetScript("OnClick", function(self)
        if self.onClick then
            UI.PlayClick()
            self.onClick()
        end
    end)
    return row
end

function Detail:Entity(spec)
    local row = acquire("entity", createEntity)
    local width = self.width - 2 * PAD
    local hasPin = ns:CanWaypoint(spec.loc)
    local textWidth = width - 32 - (hasPin and 34 or 8)
    row.title:SetWidth(textWidth)
    row.sub:SetWidth(textWidth)
    row.title:SetText(spec.title or "")
    row.sub:SetText(spec.sub or "")
    if spec.status then
        UI.ApplyStatusIcon(row.icon, spec.status, spec.quest, 20)
    else
        UI.FitAtlas(row.icon, spec.iconSize or 20, unpack(spec.atlases or { "QuestNormal" }))
        row.icon:SetDesaturated(spec.desaturate and true or false)
        row.icon:SetAlpha(spec.iconAlpha or 1)
    end
    row.pin:SetLocation(spec.loc, spec.pinTitle or spec.plainTitle or spec.title)
    row.onClick = spec.onClick
    row:EnableMouse(true)
    row.hover:SetShown(spec.onClick ~= nil)
    local subHeight = 0
    if spec.sub and spec.sub ~= "" then
        subHeight = (row.sub:GetStringHeight() or 11) + 2
    end
    local height = math.max(30, 10 + 13 + subHeight)
    row:SetSize(width, height)
    row:SetPoint("TOPLEFT", self.content, "TOPLEFT", PAD, self.y)
    self.y = self.y - height - 3
    return row
end

local function createStep()
    local row = CreateFrame("Button", nil, Detail.content)
    row:SetHeight(22)
    local hover = row:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 0.82, 0, 0.08)
    local current = row:CreateTexture(nil, "BACKGROUND")
    current:SetAllPoints()
    current:SetColorTexture(1, 0.82, 0, 0.10)
    row.current = current
    local rail = row:CreateTexture(nil, "BORDER")
    rail:SetWidth(1)
    rail:SetColorTexture(0.62, 0.44, 0.22, 0.6)
    rail:SetPoint("TOP", row, "TOPLEFT", 11, 0)
    rail:SetPoint("BOTTOM", row, "BOTTOMLEFT", 11, 0)
    row.rail = rail
    local icon = row:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("CENTER", row, "LEFT", 11, 0)
    row.icon = icon
    local fs = UI.CreateText(row, "ARTWORK", "GameFontHighlightSmall")
    fs:SetPoint("LEFT", 26, 0)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    row.fs = fs
    row:SetScript("OnClick", function(self)
        if self.questID then
            UI.PlayClick()
            ns:ShowQuest(self.questID)
        end
    end)
    row:SetScript("OnEnter", function(self)
        if not self.questID then
            return
        end
        local q = D.Quests[self.questID]
        local status, info, extra = ns:GetStatus(self.questID)
        local lines = { ns:RowStatusText(self.questID, status, info, extra) }
        if q and q.st and status ~= STATUS.DONE then
            local source = ns:SourceShortText(q.st[1])
            if source then
                lines[#lines + 1] = L.TIP_STARTS:format(source)
            end
        end
        lines[#lines + 1] = UI.Colorize(L.TIP_CLICK_QUEST, UI.color.dim)
        UI.ShowTooltip(self, ns:QuestLabel(self.questID), unpack(lines))
    end)
    row:SetScript("OnLeave", UI.HideTooltip)
    return row
end

function Detail:Step(id, isCurrent, position, total, suffix)
    local row = acquire("step", createStep)
    local width = self.width - 2 * PAD
    row:SetWidth(width)
    row.questID = id
    local q = D.Quests[id]
    local status = ns:GetStatus(id)
    UI.ApplyStatusIcon(row.icon, status, q, 15)
    local name = ns:QuestLabel(id)
    local color = UI.color.text
    if status == STATUS.DONE then
        color = UI.color.dim
    elseif isCurrent then
        color = UI.color.gold
    end
    local level = q and q.l and UI.Colorize("[" .. q.l .. "] ", UI.QuestLevelColor(q.l)) or ""
    local text = level .. UI.Colorize(name, color)
    if suffix then
        text = text .. "  " .. UI.Colorize(suffix, UI.color.dim)
    end
    row.fs:SetWidth(width - 30)
    row.fs:SetText(text)
    row.current:SetShown(isCurrent and true or false)
    row.rail:ClearAllPoints()
    if position and total and total > 1 then
        row.rail:Show()
        if position == 1 then
            row.rail:SetPoint("TOP", row, "LEFT", 11, 0)
            row.rail:SetPoint("BOTTOM", row, "BOTTOMLEFT", 11, 0)
        elseif position == total then
            row.rail:SetPoint("TOP", row, "TOPLEFT", 11, 0)
            row.rail:SetPoint("BOTTOM", row, "LEFT", 11, 0)
        else
            row.rail:SetPoint("TOP", row, "TOPLEFT", 11, 0)
            row.rail:SetPoint("BOTTOM", row, "BOTTOMLEFT", 11, 0)
        end
    else
        row.rail:Hide()
    end
    row:SetPoint("TOPLEFT", self.content, "TOPLEFT", PAD, self.y)
    self.y = self.y - 22
    return row
end

local function createBox()
    local box = CreateFrame("Frame", nil, Detail.content)
    local bg = box:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    if not UI.SetAtlas(bg, "Legacy-Challenge-Cards-Disable") then
        bg:SetColorTexture(0, 0, 0, 0.4)
    end
    local icon = box:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("CENTER", box, "LEFT", 24, 0)
    box.icon = icon
    local title = UI.CreateText(box, "ARTWORK", "GameFontNormal")
    title:SetPoint("TOPLEFT", 46, -9)
    title:SetJustifyH("LEFT")
    title:SetWordWrap(false)
    box.title = title
    local sub = UI.CreateText(box, "ARTWORK", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
    sub:SetJustifyH("LEFT")
    sub:SetJustifyV("TOP")
    sub:SetWordWrap(true)
    sub:SetSpacing(1)
    box.sub = sub
    return box
end

function Detail:StatusBox(status, q, title, sub)
    local box = acquire("box", createBox)
    local width = self.width - 2 * PAD
    UI.ApplyStatusIcon(box.icon, status, q, 26)
    local color = UI.StatusColor(status)
    box.title:SetWidth(width - 56)
    box.title:SetText(title or "")
    box.title:SetTextColor(color[1], color[2], color[3])
    box.sub:SetWidth(width - 56)
    box.sub:SetText(sub or "")
    local subHeight = (sub and sub ~= "") and ((box.sub:GetStringHeight() or 11) + 3) or 0
    local height = math.max(44, 18 + 14 + subHeight)
    box:SetSize(width, height)
    box:SetPoint("TOPLEFT", self.content, "TOPLEFT", PAD, self.y)
    self.y = self.y - height - 4
    return box
end

function ns:BossTag(name, d)
    if not d or not name then
        return nil
    end
    local index, total = ns:BossPosition(name, d)
    if index then
        return L.BOSS_TAG:format(index, total)
    end
    local siblings = ns.dungeonsByMap[d.map]
    if siblings then
        for i = 1, #siblings do
            local other = siblings[i]
            if other ~= d and ns.bossIndex[other.key][name] then
                return other.short or ns:DungeonName(other)
            end
        end
    end
    return nil
end

local function entityLabel(kind, id, d)
    local name, loc = ns:Entity(kind, id)
    if not name then
        return nil
    end
    local label = name
    local where
    if kind == 1 then
        local tag = ns:BossTag(name, d)
        if tag then
            where = tag
        end
    end
    if not where and loc then
        if loc.inside then
            if not ns:IsInDungeonContext(loc, d) then
                where = ns:InsideName(loc.inside)
            end
        else
            where = ns:LocationText(loc)
        end
    end
    return label, where, loc
end

function ns:ItemSourceText(itemID, d)
    local name, sources, more, vendor = ns:Item(itemID)
    if not name then
        return nil
    end
    local parts = {}
    if sources then
        for i = 1, #sources do
            local label, where = entityLabel(sources[i][1], sources[i][2], d)
            if label then
                if where then
                    label = label .. " " .. UI.Colorize("(" .. where .. ")", UI.color.dim)
                end
                parts[#parts + 1] = label
            end
        end
    end
    local text
    if #parts > 0 then
        text = table.concat(parts, ", ")
        if more and more > 0 then
            text = text .. " " .. UI.Colorize(L.AND_MORE:format(more), UI.color.dim)
        end
    elseif vendor then
        text = L.SOLD_BY_VENDOR
    end
    return name, text
end

local function sourceSpec(source, d, iconAtlases)
    local kind, id = source[1], source[2]
    if kind == 3 then
        local name, text = ns:ItemSourceText(id, d)
        if not name then
            return nil
        end
        return {
            atlases = iconAtlases,
            title = name,
            plainTitle = name,
            sub = text and L.ITEM_FROM:format(text) or L.ITEM_START_HINT,
        }
    end
    local name, loc = ns:Entity(kind, id)
    if not name then
        return nil
    end
    local sub = ns:LocationText(loc) or L.LOCATION_UNKNOWN
    if kind == 1 then
        local tag = ns:BossTag(name, d)
        if tag and loc and loc.inside then
            sub = sub .. "  ·  " .. tag
        end
    end
    if kind == 2 then
        sub = L.OBJECT_PREFIX .. "  ·  " .. sub
    end
    return { atlases = iconAtlases, title = name, plainTitle = name, sub = sub, loc = loc }
end

local function metaLine(q, status)
    local parts = {}
    if q.l then
        parts[#parts + 1] = L.META_LEVEL:format(UI.Colorize(tostring(q.l), UI.QuestLevelColor(q.l)))
    end
    if q.r and q.r > 1 then
        local color = ns.player.level >= q.r and UI.color.dim or UI.color.red
        parts[#parts + 1] = UI.Colorize(L.META_REQUIRES:format(q.r), color)
    end
    if q.g == 1 then
        parts[#parts + 1] = L.TAG_DUNGEON
    elseif q.g == 2 then
        parts[#parts + 1] = L.TAG_RAID
    elseif q.g == 3 then
        parts[#parts + 1] = L.TAG_ELITE
    end
    if q.s == 1 then
        parts[#parts + 1] = UI.Colorize(L.ALLIANCE, { 0.35, 0.6, 1 })
    elseif q.s == 2 then
        parts[#parts + 1] = UI.Colorize(L.HORDE, { 0.95, 0.3, 0.25 })
    end
    local classes = ns:ClassNames(q.c)
    if classes then
        parts[#parts + 1] = classes
    end
    local tags = ns:QuestTags(q, false)
    for i = 1, #tags do
        parts[#parts + 1] = tags[i]
    end
    return table.concat(parts, UI.Colorize("  ·  ", UI.color.faint))
end

local function statusDetail(id, q, status, info, extra)
    local visual = UI.status[status]
    local title = L[visual.key]
    local sub
    if status == STATUS.DONE then
        if UI.IsRepeatable(q) then
            sub = L.BOX_DONE_REPEAT
        else
            sub = L.BOX_DONE
        end
    elseif status == STATUS.TURNIN then
        local target = q.en and ns:SourceShortText(q.en[1])
        sub = target and L.BOX_TURNIN:format(target) or nil
    elseif status == STATUS.ACTIVE then
        local progress = ns:GetProgressText(id)
        sub = progress and L.BOX_ACTIVE_PROGRESS:format(progress) or L.BOX_ACTIVE
    elseif status == STATUS.FAILED then
        sub = L.BOX_FAILED
    elseif status == STATUS.AVAILABLE then
        local source = q.st and ns:SourceShortText(q.st[1])
        sub = source and L.BOX_AVAILABLE:format(source) or L.BOX_AVAILABLE_UNKNOWN
    elseif status == STATUS.LEVEL then
        title = L.STATUS_LEVEL:format(info or q.r or 0)
        sub = L.BOX_LEVEL:format(ns.player.level or 1)
    elseif status == STATUS.LOCKED and info == "item" then
        title = L.BOX_ITEM_TITLE
        sub = L.BOX_ITEM:format(ns:Item(extra) or L.UNKNOWN)
    elseif status == STATUS.LOCKED and info == "reputation" then
        title = L.BOX_REPUTATION_TITLE
        sub = L.BOX_REPUTATION:format(ns:Reputation(extra))
    elseif status == STATUS.LOCKED then
        title = L.BOX_LOCKED_TITLE
        sub = L.BOX_LOCKED:format(ns:QuestLabel(info))
    else
        title = L.STATUS_UNAVAILABLE
        if info == "faction" then
            sub = q.s == 1 and L.ONLY_ALLIANCE or L.ONLY_HORDE
        elseif info == "class" then
            sub = L.ONLY_CLASS:format(ns:ClassNames(q.c) or "?")
        elseif info == "race" then
            sub = L.ONLY_RACE
        elseif info == "skill" then
            sub = L.ONLY_SKILL:format(L["SKILL_" .. q.sk[1]], q.sk[2])
        elseif info == "exclusive" then
            sub = L.UNAVAILABLE_EXCLUSIVE:format(ns:QuestLabel(extra))
        elseif info == "skipped" then
            sub = L.BOX_SKIPPED:format(ns:QuestLabel(extra))
        end
    end
    return title, sub
end

function Detail:RenderQuest(id, d, toTop)
    local q = D.Quests[id]
    if not q then
        return
    end
    self.mode = "quest"
    self.questID = id
    self.dungeon = d
    self:Begin()

    local status, info, extra = ns:GetStatus(id)
    self:Text(ns:QuestLabel(id), "GameFontNormalLarge", UI.color.gold, 0, 3)
    if ns:QuestName(id) ~= ns:OriginalName(id) then
        self:Text(ns:OriginalName(id), "GameFontHighlightSmall", UI.color.text, 0, 3)
    end
    self:Text(metaLine(q, status), "GameFontHighlightSmall", UI.color.dim, 0, 8)

    local boxTitle, boxSub = statusDetail(id, q, status, info, extra)
    self:StatusBox(status, q, boxTitle, boxSub)

    local showPickup = status ~= STATUS.DONE and status ~= STATUS.TURNIN and status ~= STATUS.ACTIVE and status ~= STATUS.FAILED
    if q.st and #q.st > 0 then
        self:Section(showPickup and L.SEC_PICKUP or L.SEC_PICKUP_DONE)
        local shown = 0
        for i = 1, #q.st do
            if shown < 4 then
                local spec = sourceSpec(q.st[i], d, { "QuestNormal" })
                if spec then
                    spec.desaturate = not showPickup
                    spec.iconAlpha = showPickup and 1 or 0.7
                    spec.pinTitle = (spec.plainTitle or "") .. " - " .. ns:QuestName(id)
                    self:Entity(spec)
                    shown = shown + 1
                end
            end
        end
        if #q.st > 4 then
            self:Text(L.AND_MORE:format(#q.st - 4), "GameFontHighlightSmall", UI.color.dim)
        end
    end

    local leadIns = ns:GetLeadIns(id)
    if leadIns and showPickup then
        self:Text(L.LEADIN_HINT, "GameFontHighlightSmall", UI.color.dim, 0, 2)
        for i = 1, math.min(#leadIns, 4) do
            self:Step(leadIns[i], false, nil, nil, L.TAG_OPTIONAL)
        end
        self:Space(4)
    end

    local chain = ns:GetChain(id)
    local inChain = {}
    for i = 1, #chain do
        inChain[chain[i]] = true
    end
    if #chain > 1 then
        local doneCount = 0
        for i = 1, #chain do
            if ns:GetStatus(chain[i]) == STATUS.DONE then
                doneCount = doneCount + 1
            end
        end
        self:Section(L.SEC_CHAIN:format(doneCount, #chain))
        for i = 1, #chain do
            self:Step(chain[i], chain[i] == id, i, #chain)
        end
        self:Space(4)
    end

    self:Section(L.SEC_OBJECTIVES)
    local live = ns:GetLiveObjectives(id)
    if live then
        for i = 1, #live do
            local o = live[i]
            self:Bullet(ns:TranslatedLine(id, o.text) or o.text or "", o.finished and true or false)
        end
    elseif q.t then
        self:Text(ns:TranslatedObjective(id) or q.t, "GameFontHighlight", UI.color.text, 0, 6)
    elseif q.tr then
        self:Text(q.tr, "GameFontHighlight", UI.color.text, 0, 6)
    else
        self:Text(L.NO_OBJECTIVE_TEXT, "GameFontHighlightSmall", UI.color.dim, 0, 6)
    end
    if q.o then
        for i = 1, #q.o do
            local kind, eid = q.o[i][1], q.o[i][2]
            if kind == 3 then
                local name, text = ns:ItemSourceText(eid, d)
                if name then
                    local line = UI.Colorize(name, UI.color.text)
                    if text then
                        line = line .. UI.Colorize("  -  " .. L.FROM .. " ", UI.color.dim) .. text
                    end
                    self:Bullet(line, nil)
                end
            else
                local label, where = entityLabel(kind, eid, d)
                if label then
                    local line = label
                    if where then
                        line = line .. UI.Colorize("  -  " .. where, UI.color.dim)
                    end
                    self:Bullet(line, nil)
                end
            end
        end
    end
    if q.si then
        local name = ns:Item(q.si)
        if name then
            self:Text(L.PROVIDED_ITEM:format(name), "GameFontHighlightSmall", UI.color.dim, 0, 4)
        end
    end
    if q.ni then
        local names = {}
        for i = 1, #q.ni do
            local name = ns:Item(q.ni[i])
            if name then
                names[#names + 1] = name
            end
        end
        if #names > 0 then
            self:Text(L.NEEDED_ITEMS:format(table.concat(names, ", ")), "GameFontHighlightSmall", UI.color.dim, 0, 4)
        end
    end

    local note = ns:QuestNote(id)
    if note then
        self:Section(L.SEC_GUIDE)
        self:Text(note, "GameFontHighlight", UI.color.text, 0, 6)
    end

    if q.en and #q.en > 0 then
        self:Section(L.SEC_TURNIN)
        local shown = 0
        for i = 1, #q.en do
            if shown < 3 then
                local atlases = UI.IsRepeatable(q) and { "QuestRepeatableTurnin", "QuestTurnin" } or { "QuestTurnin" }
                local spec = sourceSpec(q.en[i], d, atlases)
                if spec then
                    spec.desaturate = status ~= STATUS.TURNIN
                    spec.iconAlpha = (status == STATUS.DONE) and 0.6 or 1
                    spec.pinTitle = (spec.plainTitle or "") .. " - " .. ns:QuestName(id)
                    self:Entity(spec)
                    shown = shown + 1
                end
            end
        end
    end

    local follow = ns:GetFollowUps(id, inChain)
    if follow then
        self:Section(L.SEC_UNLOCKS)
        for i = 1, math.min(#follow, 5) do
            self:Step(follow[i], false)
        end
        if #follow > 5 then
            self:Text(L.AND_MORE:format(#follow - 5), "GameFontHighlightSmall", UI.color.dim)
        end
    end

    self:Space(10)
    local footer = { L.FOOTER_ID:format(id) }
    if q.f then
        local changes = {}
        if math.floor(q.f / 16) % 2 == 1 then
            changes[#changes + 1] = L.CHANGE_GIVER
        end
        if math.floor(q.f / 32) % 2 == 1 then
            changes[#changes + 1] = L.CHANGE_OBJECTIVES
        end
        if math.floor(q.f / 64) % 2 == 1 then
            changes[#changes + 1] = L.CHANGE_LEVEL
        end
        if math.floor(q.f / 256) % 2 == 1 then
            changes[#changes + 1] = L.CHANGE_NAME
        end
        if #changes > 0 then
            footer[#footer + 1] = L.FOOTER_CHANGED:format(table.concat(changes, ", "))
        end
    end
    local keys = ns.questDungeons[id]
    if keys and #keys > 1 then
        local names = {}
        for i = 1, #keys do
            local other = ns.dungeonByKey[keys[i]]
            if other and other ~= d then
                names[#names + 1] = other.short or ns:DungeonName(other)
            end
        end
        if #names > 0 then
            footer[#footer + 1] = L.FOOTER_ALSO:format(table.concat(names, ", "))
        end
    end
    self:Text(table.concat(footer, "\n"), "GameFontDisableSmall", UI.color.faint, 0, 4)
    self:Finish(toTop)
end

local function questEntity(self, id, d)
    local q = D.Quests[id]
    local status, info, extra = ns:GetStatus(id)
    local loc
    local pinTitle
    local source
    if status == STATUS.TURNIN then
        source = q.en and q.en[1]
    else
        source = q.st and q.st[1]
    end
    if source and source[1] ~= 3 then
        local name, where = ns:Entity(source[1], source[2])
        loc = where
        pinTitle = (name or "") .. " - " .. ns:QuestName(id)
    end
    local level = q.l and UI.Colorize("[" .. q.l .. "] ", UI.QuestLevelColor(q.l)) or ""
    self:Entity({
        status = status,
        quest = q,
        title = level .. ns:QuestLabel(id),
        sub = ns:RowStatusText(id, status, info, extra),
        loc = loc,
        pinTitle = pinTitle,
        onClick = function()
            ns:SelectQuest(id)
        end,
    })
end

local OVERVIEW_NOW = {
    { "turnin", "SEC_OV_TURNIN" },
    { "active", "SEC_OV_ACTIVE" },
    { "pickup", "SEC_OV_PICKUP" },
    { "inside", "SEC_OV_INSIDE" },
}

local OVERVIEW_LATER = {
    { "locked", "SEC_OV_LOCKED" },
    { "item", "SEC_OV_ITEM" },
    { "reputation", "SEC_OV_REPUTATION" },
    { "level", "SEC_OV_LEVEL" },
    { "repeatable", "SEC_OV_REPEAT" },
}

local function overviewGroup(id, d)
    local status, why = ns:GetStatus(id)
    if status == STATUS.TURNIN then
        return "turnin"
    elseif status == STATUS.ACTIVE or status == STATUS.FAILED then
        return "active"
    elseif status == STATUS.DONE or status == STATUS.UNAVAILABLE then
        return nil
    end
    local q = D.Quests[id]
    if UI.IsRepeatable(q) then
        return "repeatable"
    elseif status == STATUS.AVAILABLE then
        return ns:IsPickedUpInside(q, d) and "inside" or "pickup"
    elseif status == STATUS.LEVEL then
        return "level"
    elseif why == "item" or why == "reputation" then
        return why
    end
    return "locked"
end

function ns:OverviewGroups(d)
    local groups = {}
    for i = 1, #d.quests do
        local name = overviewGroup(d.quests[i], d)
        if name then
            groups[name] = groups[name] or {}
            table.insert(groups[name], d.quests[i])
        end
    end
    return groups
end

function Detail:QuestGroups(entries, groups, d)
    for _, entry in ipairs(entries) do
        local ids = groups[entry[1]]
        if ids then
            self:Section(L[entry[2]]:format(#ids))
            for i = 1, #ids do
                questEntity(self, ids[i], d)
            end
        end
    end
end

function Detail:Bosses(d)
    if not d.bosses or #d.bosses == 0 then
        return
    end
    self:Section(L.SEC_BOSSES)
    local lines = {}
    for i = 1, #d.bosses do
        lines[#lines + 1] = UI.Colorize(i .. ".", UI.color.dim) .. " " .. d.bosses[i]
    end
    self:Text(table.concat(lines, "\n"), "GameFontHighlight", UI.color.text, 0, 6)
end

function Detail:RenderDungeon(d, toTop)
    self.mode = "dungeon"
    self.questID = nil
    self.dungeon = d
    self:Begin()

    self:Text(ns:DungeonName(d), "GameFontNormalLarge", UI.color.gold, 0, 3)
    local meta = { ns:LevelRange(d), L.META_PLAYERS:format(d.players or 5) }
    if d.new then
        meta[#meta + 1] = UI.Colorize(L.TAG_NEW_LONG, UI.color.blue)
    end
    self:Text(table.concat(meta, UI.Colorize("  ·  ", UI.color.faint)), "GameFontHighlightSmall", UI.color.dim, 0, 8)

    local note = ns:DungeonNote(d.key)
    if note then
        self:Text(note, "GameFontHighlight", UI.color.text, 0, 6)
    end

    local groups = ns:OverviewGroups(d)
    self:QuestGroups(OVERVIEW_NOW, groups, d)
    local s = ns:GetSummary(d)
    if s.done == s.total then
        self:Space(6)
        if s.total > 0 then
            self:Text(L.OV_ALL_DONE, "GameFontHighlight", UI.color.green, 0, 6)
        elseif not groups.repeatable then
            self:Text(L.OV_NOTHING, "GameFontHighlight", UI.color.dim, 0, 6)
        end
    end
    self:Bosses(d)
    self:QuestGroups(OVERVIEW_LATER, groups, d)

    if d.ent and #d.ent > 0 then
        self:Section(L.SEC_ENTRANCE)
        for i = 1, #d.ent do
            local e = d.ent[i]
            local loc = { m = e[1], x = e[2], y = e[3] }
            self:Entity({
                atlases = { d.raid and "Raid" or "Dungeon", "Dungeon" },
                iconSize = 22,
                title = ns:MapName(e[1]),
                sub = L.LOC_COORDS:format(e[2], e[3]),
                loc = loc,
                pinTitle = L.ENTRANCE_PIN:format(ns:DungeonName(d)),
            })
        end
    end

    self:Finish(toTop)
end

function Detail:RenderEmpty()
    self.mode = "empty"
    self:Begin()
    self:Space(30)
    self:Text(L.SELECT_DUNGEON, "GameFontHighlight", UI.color.dim)
    self:Finish(true)
end

function Detail:Relayout()
    if not self.content or not self.holder:IsVisible() then
        return
    end
    if self.rendering then
        self.relayoutPending = true
        return
    end
    if self.mode == "quest" and self.questID then
        self:RenderQuest(self.questID, self.dungeon, false)
    elseif self.mode == "dungeon" and self.dungeon then
        self:RenderDungeon(self.dungeon, false)
    end
end
