local function load(root)
    local ns = { Data = {} }
    for _, name in ipairs({ "Dungeons", "Quests", "Entities" }) do
        assert(loadfile(root .. "/" .. name .. ".lua"))("DungeonQuestCodex", ns)
    end
    return ns.Data
end
local function show(value)
    if type(value) ~= "table" then
        return tostring(value)
    end
    local keys, out = {}, {}
    for key in pairs(value) do
        keys[#keys + 1] = key
    end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, key in ipairs(keys) do
        out[#out + 1] = (type(key) == "number" and "" or key .. "=") .. show(value[key])
    end
    return "{" .. table.concat(out, ",") .. "}"
end
local before, after = load(arg[1]), load(arg[2])
local ids = {}
for id in pairs(before.Quests) do
    ids[#ids + 1] = id
end
table.sort(ids)
local changed = 0
for _, id in ipairs(ids) do
    local a, b = before.Quests[id], after.Quests[id]
    if not b then
        print("ZMIZEL", id, a.n)
    else
        local keys = {}
        for key in pairs(a) do
            keys[key] = true
        end
        for key in pairs(b) do
            keys[key] = true
        end
        local line = {}
        for key in pairs(keys) do
            local x, y = show(a[key]), show(b[key])
            if x ~= y then
                line[#line + 1] = key .. ": " .. x:sub(1, 90) .. " => " .. y:sub(1, 90)
            end
        end
        if #line > 0 then
            changed = changed + 1
            table.sort(line)
            print(id, a.n, table.concat(line, " | "))
        end
    end
end
print("zmeneno", changed)
local moved = 0
for _, kind in ipairs({ "NPC", "Obj", "Item" }) do
    local list = {}
    for id in pairs(before[kind]) do
        list[#list + 1] = id
    end
    table.sort(list)
    for _, id in ipairs(list) do
        if after[kind][id] and show(before[kind][id]) ~= show(after[kind][id]) then
            moved = moved + 1
            print(kind, id, show(before[kind][id]):sub(1, 110), "=>", show(after[kind][id]):sub(1, 110))
        end
    end
end
print("entity zmeneno", moved)
