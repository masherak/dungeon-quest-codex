dofile(arg[1])
local dev = DungeonQuestCodexDB.dev
if not dev then
    print("NO DEV DATA")
    return
end
local ns = { Data = {} }
for _, name in ipairs({ "Quests", "Entities" }) do
    assert(loadfile(arg[2] .. "/Data/" .. name .. ".lua"))("DungeonQuestCodex", ns)
end
print("build", dev.build, "loaded", dev.loaded, "missing", dev.missing, "done", dev.done)
local ids = {}
for id in pairs(dev.quests) do
    ids[#ids + 1] = id
end
table.sort(ids)
print("--- questy, ktere server nezna:")
for _, id in ipairs(ids) do
    if dev.quests[id] == false then
        local q = ns.Data.Quests[id]
        print(id, q and q.n or "(kandidat)")
    end
end
print("--- jiny nazev:")
for _, id in ipairs(ids) do
    local q = ns.Data.Quests[id]
    local title = dev.quests[id]
    if q and title and title ~= q.n then
        print(id, q.n, "->", title)
    end
end
print("--- novi kandidati:")
for _, id in ipairs(ids) do
    if not ns.Data.Quests[id] then
        print(id, tostring(dev.quests[id]), dev.objectives[id] or "", dev.tags[id] or "")
    end
end
print("--- predmety chybejici nebo s jinym nazvem:")
local items = {}
for id in pairs(dev.items) do
    items[#items + 1] = id
end
table.sort(items)
for _, id in ipairs(items) do
    local ours = ns.Data.Item[id]
    local name = dev.items[id]
    if not ours then
        print("novy", id, tostring(name))
    elseif name ~= ours[1] then
        print("rozdil", id, ours[1], "->", tostring(name))
    end
end
print("--- pisma:")
for name, value in pairs(dev.fonts) do
    print(name, value)
end
print("--- frakce:")
for id, value in pairs(dev.factions) do
    print(id, value:match("name=([^;]*)"))
end
print("--- vchody:", #dev.entrances)
print("--- aktivity (dungeony a raidy):")
local acts = {}
for id in pairs(dev.activities) do
    acts[#acts + 1] = id
end
table.sort(acts)
for _, id in ipairs(acts) do
    local text = dev.activities[id]
    local name = text:match("fullName=([^;]*)")
    if (id >= 796 and id <= 840) or id >= 1600 then
        print(id, name, text:match("minLevel=([^;]*)"), text:match("maxLevelSuggestion=([^;]*)"), text:match("maxNumPlayers=([^;]*)"), text:match("mapID=([^;]*)"), text:match("categoryID=([^;]*)"))
    end
end
