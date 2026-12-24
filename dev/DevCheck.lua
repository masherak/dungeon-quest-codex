
do
    local EXTRA = {
        1442, 5305, 5306, 5307, 5505, 5511, 5514, 5537, 5538, 5801, 5802, 5803, 5804, 964, 7649, 7650, 7651, 7667, 7668, 7761, 7848, 8258,
        78270, 78307, 84377, 92014, 92015, 92593, 93314, 96265, 96266, 96494, 96769, 97169, 97175, 97176, 97177, 97178, 97179, 97180, 97181,
        97182, 97183, 97184, 97185, 97252, 97267, 97269, 97270, 97271, 97272, 97273, 97883, 98969, 98970, 98974, 98979, 98981, 99004, 99008,
        99010, 99015, 99019, 99020, 99025, 99027, 99030, 99033, 99036, 99039, 99042, 99233, 99234, 99600, 99602,
    }
    local EXTRA_ITEMS = {
        18769, 18770, 18771, 18987, 227911, 269027, 275985, 276786, 277136, 277153, 277154, 277172, 279026, 279027, 279028, 279029, 279030,
        279031, 279032, 279033, 279034, 279035, 279036, 279037, 279038, 279039, 279040, 279041, 279042, 285808, 285868, 285872, 285873,
        285949, 285951, 285952, 285953, 285960, 285962,
    }
    local FONTS = { "GameFontNormal", "GameFontNormalSmall", "GameFontNormalLarge", "GameFontNormalHuge", "GameFontHighlight", "GameFontHighlightSmall", "GameFontDisable", "GameFontDisableSmall", "NumberFontNormalSmall", "GameTooltipText", "GameTooltipHeaderText", "ChatFontNormal" }

    local function flat(value)
        local out = {}
        for key, item in pairs(value) do
            local kind = type(item)
            if kind == "string" or kind == "number" or kind == "boolean" then
                out[#out + 1] = tostring(key) .. "=" .. tostring(item)
            end
        end
        table.sort(out)
        return table.concat(out, ";")
    end

    local running

    SLASH_DQCDEV1 = "/dqcdev"
    SlashCmdList["DQCDEV"] = function()
        if running then
            return
        end
        running = true
        local dev = { build = table.concat({ tostring((GetBuildInfo())), tostring((select(2, GetBuildInfo()))) }, " "), quests = {}, objectives = {}, tags = {}, items = {}, entrances = {}, activities = {}, fonts = {}, factions = {}, loaded = 0, missing = 0 }
        DungeonQuestCodexDB.dev = dev
        for _, name in ipairs(FONTS) do
            local object = _G[name]
            if object and object.GetFont then
                local path, size, flags = object:GetFont()
                dev.fonts[name] = tostring(path) .. ";" .. tostring(size) .. ";" .. tostring(flags)
            end
        end
        dev.fonts.wowfcz = tostring(GetFileIDFromPath("Interface\\AddOns\\WowfCZ\\Fonts\\FRIZQT__.ttf"))
        dev.fonts.arialn = tostring(GetFileIDFromPath("Fonts\\ARIALN.TTF"))
        for _, id in ipairs({ 2819, 2765, 609, 529 }) do
            local ok, data = pcall(C_Reputation.GetFactionDataByID, id)
            if ok and data then
                dev.factions[id] = flat(data)
            end
        end
        for map = 1, 3500 do
            local info = C_Map.GetMapInfo(map)
            if info then
                local ok, list = pcall(C_EncounterJournal.GetDungeonEntrancesForMap, map)
                if ok and list then
                    for _, entry in ipairs(list) do
                        local x, y = 0, 0
                        if entry.position then
                            x, y = entry.position:GetXY()
                        end
                        dev.entrances[#dev.entrances + 1] = ("%d;%s;%s;%.4f;%.4f;%s;%s"):format(map, tostring(info.name), tostring(entry.name), x, y, tostring(entry.journalInstanceID), tostring(entry.description))
                    end
                end
            end
        end
        for id = 1, 2600 do
            local ok, data = pcall(C_LFGList.GetActivityInfoTable, id)
            if ok and type(data) == "table" then
                dev.activities[id] = flat(data)
            end
        end
        local queue, seen = {}, {}
        for id in pairs(ns.Data.Quests) do
            seen[id] = true
            queue[#queue + 1] = id
        end
        for _, id in ipairs(EXTRA) do
            if not seen[id] then
                seen[id] = true
                queue[#queue + 1] = id
            end
        end
        table.sort(queue)
        local items, seenItems = {}, {}
        for id in pairs(ns.Data.Item or {}) do
            seenItems[id] = true
            items[#items + 1] = id
        end
        for _, id in ipairs(EXTRA_ITEMS) do
            if not seenItems[id] then
                items[#items + 1] = id
            end
        end
        local watcher = CreateFrame("Frame")
        watcher:RegisterEvent("QUEST_DATA_LOAD_RESULT")
        watcher:SetScript("OnEvent", function(_, _, id, success)
            if seen[id] and dev.quests[id] == nil then
                dev.quests[id] = success and "loaded" or false
                if success then
                    dev.loaded = dev.loaded + 1
                else
                    dev.missing = dev.missing + 1
                end
            end
        end)
        local index = 0
        local ticker
        ticker = C_Timer.NewTicker(0.08, function()
            index = index + 1
            if index <= #queue then
                C_QuestLog.RequestLoadQuestByID(queue[index])
                return
            end
            local position = index - #queue
            if position <= #items then
                local id = items[position]
                if C_Item.DoesItemExistByID(id) then
                    C_Item.RequestLoadItemDataByID(id)
                end
                return
            end
            ticker:Cancel()
            C_Timer.After(6, function()
                for _, id in ipairs(queue) do
                    if dev.quests[id] == "loaded" then
                        dev.quests[id] = C_QuestLog.GetTitleForQuestID(id) or "?"
                        local objectives = C_QuestLog.GetQuestObjectives(id)
                        if objectives then
                            local lines = {}
                            for _, objective in ipairs(objectives) do
                                lines[#lines + 1] = tostring(objective.text) .. "#" .. tostring(objective.type) .. "#" .. tostring(objective.numRequired)
                            end
                            dev.objectives[id] = table.concat(lines, "|")
                        end
                        local tag = C_QuestLog.GetQuestTagInfo(id)
                        if tag then
                            dev.tags[id] = flat(tag)
                        end
                    end
                end
                for _, id in ipairs(items) do
                    if C_Item.DoesItemExistByID(id) then
                        dev.items[id] = C_Item.GetItemNameByID(id) or "?"
                    else
                        dev.items[id] = false
                    end
                end
                dev.done = true
                watcher:UnregisterAllEvents()
                running = nil
                print(("DQC dev done: quests %d, loaded %d, missing %d, items %d, entrances %d"):format(#queue, dev.loaded, dev.missing, #items, #dev.entrances))
            end)
        end)
        print(("DQC dev start: %d quests, %d items"):format(#queue, #items))
    end
end
