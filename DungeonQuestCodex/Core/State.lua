local _, ns = ...

local D = ns.Data
local L = ns.L

local STATUS = {
    DONE = 1,
    TURNIN = 2,
    ACTIVE = 3,
    FAILED = 4,
    AVAILABLE = 5,
    LEVEL = 6,
    LOCKED = 7,
    UNAVAILABLE = 8,
}
ns.STATUS = STATUS

ns.player = { side = 0, classBit = 0, level = 1 }

local QL = C_QuestLog or {}
local apiCompleted = QL.IsQuestFlaggedCompleted
local apiOnQuest = QL.IsOnQuest
local apiReady = QL.ReadyForTurnIn
local apiComplete = QL.IsComplete
local apiFailed = QL.IsFailed
local apiObjectives = QL.GetQuestObjectives

local function hasItem(itemID)
    if not C_Item or not C_Item.GetItemCount then
        return true
    end
    local ok, owned = pcall(function()
        return (C_Item.GetItemCount(itemID, true) or 0) > 0
    end)
    return not ok or owned
end

local function hasSkill(skill)
    if not C_SkillInfo or not C_SkillInfo.GetSkillLineInfoByID then
        return true
    end
    local ok, known = pcall(function()
        local line = C_SkillInfo.GetSkillLineInfoByID(skill[1])
        return line ~= nil and (line.rank or 0) >= skill[2]
    end)
    return not ok or known
end

local function hasReputation(need)
    if not C_Reputation or not C_Reputation.GetFactionDataByID then
        return true
    end
    local ok, reached = pcall(function()
        local data = C_Reputation.GetFactionDataByID(need[1])
        return data ~= nil and (data.currentStanding or 0) >= need[2]
    end)
    return not ok or reached
end

local statusCache = {}
local summaryCache = {}
local partCache = {}
local sessionDone = {}

function ns:UpdatePlayer()
    local p = ns.player
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    p.faction = faction
    p.side = faction == "Alliance" and 1 or faction == "Horde" and 2 or 0
    local _, classFile, classID
    if UnitClass then
        _, classFile, classID = UnitClass("player")
    end
    p.classFile = classFile
    p.classID = classID
    p.classBit = classID and 2 ^ (classID - 1) or 0
    local raceID
    if UnitRace then
        _, _, raceID = UnitRace("player")
    end
    p.raceID = raceID
    p.level = UnitLevel and UnitLevel("player") or 1
    if not p.level or p.level < 1 then
        p.level = 1
    end
end

function ns:IsQuestDone(id)
    if sessionDone[id] then
        return true
    end
    if apiCompleted and apiCompleted(id) then
        return true
    end
    return false
end

function ns:IsOnQuest(id)
    if apiOnQuest and apiOnQuest(id) then
        return true
    end
    return false
end

function ns:IsForPlayer(q)
    local p = ns.player
    if q.s and p.side ~= 0 and q.s ~= p.side then
        return false, "faction"
    end
    if q.c and p.classBit > 0 and math.floor(q.c / p.classBit) % 2 ~= 1 then
        return false, "class"
    end
    if q.rc and p.raceID then
        local match = false
        for i = 1, #q.rc do
            if q.rc[i] == p.raceID then
                match = true
                break
            end
        end
        if not match then
            return false, "race"
        end
    end
    return true
end

function ns:PickPrereq(list)
    if not list then
        return nil
    end
    for i = 1, #list do
        local id = list[i]
        if D.Quests[id] and ns:IsQuestDone(id) then
            return id
        end
    end
    for i = 1, #list do
        local id = list[i]
        if D.Quests[id] and ns:IsOnQuest(id) then
            return id
        end
    end
    local first
    for i = 1, #list do
        local id = list[i]
        local q = D.Quests[id]
        if q then
            first = first or id
            if ns:IsForPlayer(q) then
                return id
            end
        end
    end
    return first
end

local function computeStatus(id)
    local q = D.Quests[id]
    if not q then
        return STATUS.UNAVAILABLE, "unknown"
    end
    if ns:IsQuestDone(id) then
        return STATUS.DONE
    end
    if ns:IsOnQuest(id) then
        if apiFailed and apiFailed(id) then
            return STATUS.FAILED
        end
        if (apiReady and apiReady(id)) or (apiComplete and apiComplete(id)) then
            return STATUS.TURNIN
        end
        return STATUS.ACTIVE
    end
    local eligible, why = ns:IsForPlayer(q)
    if not eligible then
        return STATUS.UNAVAILABLE, why
    end
    if q.sk and not hasSkill(q.sk) then
        return STATUS.UNAVAILABLE, "skill"
    end
    if q.ex then
        for i = 1, #q.ex do
            local other = q.ex[i]
            if ns:IsQuestDone(other) or ns:IsOnQuest(other) then
                return STATUS.UNAVAILABLE, "exclusive", other
            end
        end
    end
    if q.bf and (ns:IsQuestDone(q.bf) or ns:IsOnQuest(q.bf)) then
        return STATUS.UNAVAILABLE, "skipped", q.bf
    end
    if q.nx and D.Quests[q.nx] and (ns:IsQuestDone(q.nx) or ns:IsOnQuest(q.nx)) then
        return STATUS.UNAVAILABLE, "skipped", q.nx
    end
    if q.pa then
        for i = 1, #q.pa do
            local pre = q.pa[i]
            if not ns:IsQuestDone(pre) then
                return STATUS.LOCKED, pre
            end
        end
    end
    if q.p and #q.p > 0 then
        local any = false
        for i = 1, #q.p do
            if ns:IsQuestDone(q.p[i]) then
                any = true
                break
            end
        end
        if not any then
            local pick = ns:PickPrereq(q.p)
            if pick then
                return STATUS.LOCKED, pick
            end
        end
    end
    if q.pq and not ns:IsOnQuest(q.pq) and not ns:IsQuestDone(q.pq) then
        return STATUS.LOCKED, q.pq
    end
    if q.r and ns.player.level < q.r then
        return STATUS.LEVEL, q.r
    end
    if q.rp and not hasReputation(q.rp) then
        return STATUS.LOCKED, "reputation", q.rp
    end
    if q.hi and not hasItem(q.hi) then
        return STATUS.LOCKED, "item", q.hi
    end
    return STATUS.AVAILABLE
end

function ns:GetStatus(id)
    local cached = statusCache[id]
    if cached then
        return cached[1], cached[2], cached[3]
    end
    local status, info, extra = computeStatus(id)
    statusCache[id] = { status, info, extra }
    return status, info, extra
end

function ns:InvalidateStatus()
    statusCache = {}
    summaryCache = {}
    partCache = {}
end

function ns:GetLiveObjectives(id)
    if not apiObjectives or not ns:IsOnQuest(id) then
        return nil
    end
    local ok, list = pcall(apiObjectives, id)
    if ok and type(list) == "table" and #list > 0 then
        return list
    end
    return nil
end

function ns:GetProgressText(id)
    local list = ns:GetLiveObjectives(id)
    if not list then
        return nil
    end
    local total, finished = #list, 0
    for i = 1, total do
        if list[i].finished then
            finished = finished + 1
        end
    end
    if total == 1 then
        local o = list[1]
        if o.numRequired and o.numRequired > 1 then
            return L.PROGRESS_COUNT:format(o.numFulfilled or 0, o.numRequired)
        end
        return nil
    end
    return L.PROGRESS_OBJECTIVES:format(finished, total)
end

function ns:IsFilteredOut(status, why)
    local filters = ns.db and ns.db.filters or ns.defaults.filters
    if status == STATUS.DONE then
        return not filters.completed
    end
    if status == STATUS.UNAVAILABLE then
        if why == "faction" then
            return not filters.otherFaction
        elseif why == "class" or why == "race" or why == "skill" then
            return not filters.otherClass
        end
        return not filters.unavailable
    end
    return false
end

function ns:GetVisibleQuests(d)
    local out = {}
    for i = 1, #d.quests do
        local id = d.quests[i]
        local status, why = ns:GetStatus(id)
        if not ns:IsFilteredOut(status, why) then
            out[#out + 1] = id
        end
    end
    return out
end

local function countQuest(s, id)
    local q = D.Quests[id]
    local status = ns:GetStatus(id)
    local repeatable = q and q.f and q.f % 2 == 1
    if status == STATUS.UNAVAILABLE then
        s.hidden = s.hidden + 1
        return
    end
    if repeatable and status ~= STATUS.TURNIN and status ~= STATUS.ACTIVE and status ~= STATUS.FAILED then
        s.hidden = s.hidden + 1
        return
    end
    s.total = s.total + 1
    if status == STATUS.DONE then
        s.done = s.done + 1
    elseif status == STATUS.TURNIN then
        s.turnin = s.turnin + 1
    elseif status == STATUS.ACTIVE or status == STATUS.FAILED then
        s.active = s.active + 1
    elseif status == STATUS.AVAILABLE then
        s.available = s.available + 1
    else
        s.locked = s.locked + 1
    end
end

function ns:CountQuests(dungeons)
    local s = { total = 0, done = 0, turnin = 0, active = 0, available = 0, locked = 0, hidden = 0 }
    local seen = {}
    for _, d in ipairs(dungeons) do
        for _, id in ipairs(d.quests) do
            if not seen[id] then
                seen[id] = true
                countQuest(s, id)
            end
        end
    end
    return s
end

function ns:GetSummary(d)
    local cached = summaryCache[d.key]
    if not cached then
        cached = ns:CountQuests({ d })
        summaryCache[d.key] = cached
    end
    return cached
end

function ns:SummaryText(s)
    local parts = {}
    if s.turnin > 0 then
        parts[#parts + 1] = L.ANNOUNCE_TURNIN:format(s.turnin)
    end
    if s.active > 0 then
        parts[#parts + 1] = L.ANNOUNCE_ACTIVE:format(s.active)
    end
    if s.available > 0 then
        parts[#parts + 1] = L.ANNOUNCE_AVAILABLE:format(s.available)
    end
    parts[#parts + 1] = L.ANNOUNCE_DONE:format(s.done, s.total)
    return table.concat(parts, ", ")
end

function ns:GetChain(id)
    local visited = {}
    local steps = {}
    local function visit(qid, depth)
        if visited[qid] then
            return
        end
        visited[qid] = true
        local q = D.Quests[qid]
        if q and depth < 16 then
            if q.pa then
                for i = 1, #q.pa do
                    if D.Quests[q.pa[i]] then
                        visit(q.pa[i], depth + 1)
                    end
                end
            end
            if q.p and #q.p > 0 then
                local pick = ns:PickPrereq(q.p)
                if pick then
                    visit(pick, depth + 1)
                end
            end
            if q.pq and D.Quests[q.pq] then
                visit(q.pq, depth + 1)
            end
        end
        steps[#steps + 1] = qid
    end
    visit(id, 0)
    local current = id
    for _ = 1, 12 do
        local q = D.Quests[current]
        local nextID = q and q.nx
        if nextID and (visited[nextID] or not D.Quests[nextID]) then
            nextID = nil
        end
        if not nextID then
            local unlocked = ns.unlocks[current]
            if unlocked then
                local candidate
                local count = 0
                for i = 1, #unlocked do
                    local other = unlocked[i]
                    local oq = D.Quests[other]
                    if oq and not visited[other] and ns:IsForPlayer(oq) then
                        candidate = candidate or other
                        count = count + 1
                    end
                end
                if count == 1 then
                    nextID = candidate
                end
            end
        end
        if not nextID then
            break
        end
        visited[nextID] = true
        steps[#steps + 1] = nextID
        current = nextID
    end
    return steps
end

local function earlierParts(id, siblings)
    local steps = ns:GetChain(id)
    local count, includes = 0, {}
    for i = 1, #steps do
        local step = steps[i]
        if step == id then
            break
        end
        if siblings[step] then
            count = count + 1
            includes[step] = true
        end
    end
    return count, includes
end

function ns:QuestPart(id)
    local cached = partCache[id]
    if cached == nil then
        cached = false
        local q = D.Quests[id]
        local ids = q and q.n and ns.sameName[q.n]
        if ids then
            local shown = ns:QuestName(id)
            local mine = ns:IsForPlayer(q)
            local siblings = {}
            for i = 1, #ids do
                if ns:QuestName(ids[i]) == shown then
                    siblings[ids[i]] = true
                end
            end
            local before = earlierParts(id, siblings)
            local total = before + 1
            for i = 1, #ids do
                local other = ids[i]
                if other ~= id and siblings[other] and (not mine or ns:IsForPlayer(D.Quests[other])) then
                    local count, includes = earlierParts(other, siblings)
                    if includes[id] and count + 1 > total then
                        total = count + 1
                    end
                end
            end
            if total > 1 then
                cached = { before + 1, total }
            end
        end
        partCache[id] = cached
    end
    if cached then
        return cached[1], cached[2]
    end
    return nil
end

function ns:GetLeadIns(id)
    local q = D.Quests[id]
    if not q or not q.bc then
        return nil
    end
    local out = {}
    for i = 1, #q.bc do
        local other = q.bc[i]
        local oq = D.Quests[other]
        if oq and ns:IsForPlayer(oq) then
            out[#out + 1] = other
        end
    end
    if #out == 0 then
        return nil
    end
    return out
end

function ns:GetFollowUps(id, exclude)
    local unlocked = ns.unlocks[id]
    if not unlocked then
        return nil
    end
    local out = {}
    for i = 1, #unlocked do
        local other = unlocked[i]
        local oq = D.Quests[other]
        if oq and not (exclude and exclude[other]) and ns:IsForPlayer(oq) then
            out[#out + 1] = other
        end
    end
    if #out == 0 then
        return nil
    end
    return out
end

function ns:CurrentDungeons()
    if not IsInInstance or not GetInstanceInfo then
        return nil
    end
    local inInstance, instanceType = IsInInstance()
    if not inInstance or (instanceType ~= "party" and instanceType ~= "raid") then
        return nil
    end
    local mapID = select(8, GetInstanceInfo())
    if not mapID then
        return nil
    end
    return ns.dungeonsByMap[mapID], mapID
end

local lastAnnouncedMap

local function announce()
    local list, mapID = ns:CurrentDungeons()
    local previous = ns.currentDungeon
    ns.currentDungeon = list and list[1] or nil
    if ns.currentDungeon ~= previous then
        ns:Fire("REFRESH")
    end
    if not list then
        lastAnnouncedMap = nil
        return
    end
    if lastAnnouncedMap == mapID then
        return
    end
    lastAnnouncedMap = mapID
    if not (ns.db and ns.db.announce) then
        return
    end
    local s = ns:CountQuests(list)
    if s.total == 0 then
        return
    end
    local name = list[1].group and L["GROUP_" .. list[1].group] or ns:DungeonName(list[1])
    ns:Print(L.ANNOUNCE_LINE:format(name, ns:SummaryText(s)))
end

local refreshPending = false

function ns:QueueRefresh()
    if refreshPending then
        return
    end
    refreshPending = true
    local function run()
        refreshPending = false
        ns:InvalidateStatus()
        ns:Fire("REFRESH")
    end
    if C_Timer and C_Timer.After then
        local busy = InCombatLockdown and InCombatLockdown()
        C_Timer.After(busy and 1.5 or 0.3, run)
    else
        run()
    end
end

ns:Listen("LOGIN", function()
    ns:InitData()
    ns:UpdatePlayer()
    ns:ApplyFactionData(ns.player.side)
    ns:InvalidateStatus()
end)

ns:On("QUEST_ACCEPTED", function()
    ns:QueueRefresh()
end)

ns:On("QUEST_REMOVED", function()
    ns:QueueRefresh()
end)

ns:On("QUEST_TURNED_IN", function(id)
    local q = id and D.Quests[id]
    if q and not (q.f and q.f % 2 == 1) then
        sessionDone[id] = true
    end
    ns:QueueRefresh()
end)

ns:On("QUEST_LOG_UPDATE", function()
    ns:QueueRefresh()
end)

local function refreshOpenWindow()
    if ns:IsOpen() then
        ns:QueueRefresh()
    end
end

ns:On("BAG_UPDATE_DELAYED", refreshOpenWindow)
ns:On("SKILL_LINES_CHANGED", refreshOpenWindow)
ns:On("UPDATE_FACTION", refreshOpenWindow)

ns:On("PLAYER_LEVEL_UP", function(level)
    ns.player.level = tonumber(level) or (UnitLevel and UnitLevel("player")) or ns.player.level
    ns:QueueRefresh()
end)

ns:On("PLAYER_ENTERING_WORLD", function()
    if not ns.dataReady then
        return
    end
    ns:UpdatePlayer()
    ns:ApplyFactionData(ns.player.side)
    ns:InvalidateStatus()
    if C_Timer and C_Timer.After then
        C_Timer.After(3, announce)
    else
        announce()
    end
    ns:Fire("REFRESH")
end)

ns:On("ZONE_CHANGED_NEW_AREA", function()
    if not ns.dataReady then
        return
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(1, announce)
    else
        announce()
    end
end)
