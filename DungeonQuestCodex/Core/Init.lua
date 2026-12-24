local ADDON, ns = ...

ns.ADDON = ADDON
ns.TITLE = "Dungeon Quest Codex"
ns.PREFIX = "|cffe6b85cDungeon Quest Codex|r"

local eventFrame = CreateFrame("Frame")
local handlers = {}
local listeners = {}

function ns:On(event, fn)
    local list = handlers[event]
    if not list then
        list = {}
        handlers[event] = list
        pcall(eventFrame.RegisterEvent, eventFrame, event)
    end
    list[#list + 1] = fn
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
    local list = handlers[event]
    if not list then
        return
    end
    for i = 1, #list do
        list[i](...)
    end
end)

function ns:Listen(name, fn)
    local list = listeners[name]
    if not list then
        list = {}
        listeners[name] = list
    end
    list[#list + 1] = fn
end

function ns:Fire(name, ...)
    local list = listeners[name]
    if not list then
        return
    end
    for i = 1, #list do
        list[i](...)
    end
end

function ns:Print(text)
    local frame = DEFAULT_CHAT_FRAME
    if frame and frame.AddMessage then
        frame:AddMessage(ns.PREFIX .. ": " .. tostring(text))
    end
end

ns.defaults = {
    version = 1,
    language = "auto",
    announce = true,
    autoSelect = true,
    minimap = { hide = false, angle = 208 },
    window = { scale = 1 },
    filters = {
        completed = true,
        otherFaction = false,
        otherClass = false,
        unavailable = false,
    },
}

local function applyDefaults(source, target)
    for key, value in pairs(source) do
        if type(value) == "table" then
            if type(target[key]) ~= "table" then
                target[key] = {}
            end
            applyDefaults(value, target[key])
        elseif target[key] == nil then
            target[key] = value
        end
    end
end

ns:On("ADDON_LOADED", function(name)
    if name ~= ADDON then
        return
    end
    if type(DungeonQuestCodexDB) ~= "table" then
        DungeonQuestCodexDB = {}
    end
    applyDefaults(ns.defaults, DungeonQuestCodexDB)
    ns.db = DungeonQuestCodexDB
    ns:Fire("DB_READY")
end)

ns:On("PLAYER_LOGIN", function()
    ns.loggedIn = true
    ns:Fire("LOGIN")
end)
