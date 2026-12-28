local _, ns = ...

local D = ns.Data
local L = ns.L

ns.dungeonByKey = {}
ns.dungeonsByMap = {}
ns.questDungeons = {}
ns.unlocks = {}
ns.bossIndex = {}
ns.sameName = {}

local GROUP_NAME_KEY = { SM = "GROUP_SM", BRS = "GROUP_BRS", STRAT = "GROUP_STRAT", DM = "GROUP_DM" }

local function addUnique(list, value)
    for i = 1, #list do
        if list[i] == value then
            return
        end
    end
    list[#list + 1] = value
end

function ns:InitData()
    if ns.dataReady then
        return
    end
    ns.dataReady = true
    for index, d in ipairs(D.Dungeons) do
        d.index = index
        ns.dungeonByKey[d.key] = d
        local list = ns.dungeonsByMap[d.map]
        if not list then
            list = {}
            ns.dungeonsByMap[d.map] = list
        end
        list[#list + 1] = d
        local bosses = {}
        for i, name in ipairs(d.bosses) do
            bosses[name] = i
        end
        ns.bossIndex[d.key] = bosses
        for _, id in ipairs(d.quests) do
            local keys = ns.questDungeons[id]
            if not keys then
                keys = {}
                ns.questDungeons[id] = keys
            end
            addUnique(keys, d.key)
        end
    end
    local byName = {}
    for id, q in pairs(D.Quests) do
        if q.n then
            byName[q.n] = byName[q.n] or {}
            table.insert(byName[q.n], id)
        end
    end
    for name, ids in pairs(byName) do
        if #ids > 1 then
            table.sort(ids)
            ns.sameName[name] = ids
        end
    end
    ns:BuildUnlocks()
end

function ns:BuildUnlocks()
    local unlocks = {}
    for id, q in pairs(D.Quests) do
        if q.p then
            for _, pre in ipairs(q.p) do
                local list = unlocks[pre]
                if not list then
                    list = {}
                    unlocks[pre] = list
                end
                addUnique(list, id)
            end
        end
        if q.pa then
            for _, pre in ipairs(q.pa) do
                local list = unlocks[pre]
                if not list then
                    list = {}
                    unlocks[pre] = list
                end
                addUnique(list, id)
            end
        end
    end
    for _, list in pairs(unlocks) do
        table.sort(list)
    end
    ns.unlocks = unlocks
end

function ns:ApplyFactionData(side)
    local letter = side == 1 and "A" or side == 2 and "H" or nil
    if not letter or ns.factionApplied then
        return
    end
    ns.factionApplied = letter
    for _, q in pairs(D.Quests) do
        local overlay = q.fa and q.fa[letter]
        if overlay then
            for key, value in pairs(overlay) do
                if key == "nx" and value == 0 then
                    q.nx = nil
                else
                    q[key] = value
                end
            end
        end
    end
    ns:BuildUnlocks()
end

function ns:Quest(id)
    return D.Quests[id]
end

function ns:OriginalName(id)
    if ns.useClientNames and C_QuestLog and C_QuestLog.GetTitleForQuestID then
        local title = C_QuestLog.GetTitleForQuestID(id)
        if title and title ~= "" then
            return title
        end
    end
    local q = D.Quests[id]
    if q and q.n then
        return q.n
    end
    return L.QUEST_FALLBACK:format(id)
end

function ns:QuestName(id)
    return ns:TranslatedTitle(id) or ns:OriginalName(id)
end

function ns:QuestLabel(id)
    local name = ns:QuestName(id)
    local position, total = ns:QuestPart(id)
    if position then
        return L.QUEST_PART:format(name, position, total)
    end
    return name
end

function ns:LevelRange(d)
    if d.min == d.max then
        return L.META_LEVEL:format(d.min)
    end
    return L.META_LEVELS:format(d.min, d.max)
end

local function locationOf(entry)
    local second = entry[2]
    if type(second) == "number" then
        return { m = second, x = entry[3], y = entry[4], also = entry[5] }
    elseif type(second) == "string" then
        return { inside = second }
    end
    return nil
end

function ns:NPC(id)
    local entry = D.NPC[id]
    if entry then
        return entry[1], locationOf(entry)
    end
    return nil
end

function ns:Object(id)
    local entry = D.Obj[id]
    if entry then
        return entry[1], locationOf(entry)
    end
    return nil
end

function ns:Item(id)
    local entry = D.Item[id]
    if not entry then
        return nil
    end
    local name = entry[1]
    if ns.useClientNames and C_Item and C_Item.GetItemNameByID then
        local localized = C_Item.GetItemNameByID(id)
        if localized and localized ~= "" then
            name = localized
        end
    end
    return name, entry[2], entry[3] or 0, entry[4] == 1
end

function ns:Reputation(need)
    local name = D.Faction[need[1]]
    if ns.useClientNames and C_Reputation and C_Reputation.GetFactionDataByID then
        local ok, data = pcall(C_Reputation.GetFactionDataByID, need[1])
        if ok and type(data) == "table" and data.name and data.name ~= "" then
            name = data.name
        end
    end
    return L["STANDING_" .. need[2]], name or L.UNKNOWN
end

function ns:Entity(kind, id)
    if kind == 1 then
        return ns:NPC(id)
    elseif kind == 2 then
        return ns:Object(id)
    end
    local name = ns:Item(id)
    return name, nil
end

function ns:MapName(mapID)
    if C_Map and C_Map.GetMapInfo then
        local info = C_Map.GetMapInfo(mapID)
        if info and info.name and info.name ~= "" then
            return info.name
        end
    end
    return D.MapNames[mapID] or L.MAP_FALLBACK:format(mapID)
end

function ns:DungeonName(d)
    if ns.useClientNames and C_LFGList and C_LFGList.GetActivityInfoTable then
        local ok, info = pcall(C_LFGList.GetActivityInfoTable, d.act)
        if ok and type(info) == "table" and info.fullName and info.fullName ~= "" then
            return info.fullName
        end
    end
    return d.name
end

function ns:InsideName(key)
    local d = ns.dungeonByKey[key]
    if not d then
        return key
    end
    if d.group and d.group ~= "DM" and not (d.group == "BRS" and key == "UBRS") then
        return L[GROUP_NAME_KEY[d.group]]
    end
    return ns:DungeonName(d)
end

function ns:LocationText(loc)
    if not loc then
        return nil
    end
    if loc.inside then
        return L.LOC_INSIDE:format(ns:InsideName(loc.inside))
    end
    return L.LOC_FORMAT:format(ns:MapName(loc.m), loc.x, loc.y)
end

function ns:BossPosition(name, d)
    if not d or not name then
        return nil
    end
    local index = ns.bossIndex[d.key] and ns.bossIndex[d.key][name]
    if index then
        return index, #d.bosses
    end
    return nil
end

function ns:IsInDungeonContext(loc, d)
    if not loc or not loc.inside or not d then
        return false
    end
    if loc.inside == d.key then
        return true
    end
    local other = ns.dungeonByKey[loc.inside]
    return other ~= nil and other.map == d.map
end

local function sourcePlaces(sources, d)
    local inside, outside = false, false
    for i = 1, sources and #sources or 0 do
        local kind, id = sources[i][1], sources[i][2]
        local isInside, isOutside
        if kind == 3 then
            local _, origins = ns:Item(id)
            isInside, isOutside = sourcePlaces(origins, d)
        else
            local _, loc = ns:Entity(kind, id)
            isInside = ns:IsInDungeonContext(loc, d)
            isOutside = loc ~= nil and not isInside
        end
        inside = inside or isInside
        outside = outside or isOutside
    end
    return inside, outside
end

function ns:IsPickedUpInside(q, d)
    local inside, outside = sourcePlaces(q.st, d)
    return inside and not outside
end
