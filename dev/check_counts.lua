dofile(arg[1])
local dev = DungeonQuestCodexDB.dev
local ns = { Data = {} }
assert(loadfile(arg[2] .. "/Data/Quests.lua"))("DungeonQuestCodex", ns)
local ids = {}
for id in pairs(ns.Data.Quests) do
    ids[#ids + 1] = id
end
table.sort(ids)
local compared, bad = 0, 0
for _, id in ipairs(ids) do
    local q = ns.Data.Quests[id]
    local objectives = dev.objectives[id]
    if q.t and objectives and objectives ~= "" then
        local have = {}
        for number in q.t:gmatch("%d+") do
            have[tonumber(number)] = true
        end
        for part in (objectives .. "|"):gmatch("(.-)|") do
            local text, kind, count = part:match("^(.-)#(.-)#(%d+)$")
            count = tonumber(count)
            if count and count > 1 then
                compared = compared + 1
                if not have[count] then
                    bad = bad + 1
                    print(id, q.n, "server:", text, count, "| text:", q.t:sub(1, 150))
                end
            end
        end
    end
end
print("porovnano", compared, "nesedi", bad)
