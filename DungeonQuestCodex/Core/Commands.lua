local _, ns = ...

local L = ns.L
local D = ns.Data

local function findDungeon(text)
    text = text:lower()
    for _, d in ipairs(D.Dungeons) do
        if d.key:lower() == text then
            return d
        end
    end
    for _, d in ipairs(D.Dungeons) do
        if ns:DungeonName(d):lower():find(text, 1, true) or (d.short and d.short:lower():find(text, 1, true)) then
            return d
        end
    end
    return nil
end

local function handle(message)
    message = (message or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local command, rest = message:match("^(%S*)%s*(.-)$")
    command = (command or ""):lower()
    if command == "" then
        ns:Toggle()
    elseif command == "options" or command == "config" or command == "settings" then
        ns:OpenOptions()
    elseif command == "minimap" then
        ns.db.minimap.hide = not ns.db.minimap.hide
        ns:UpdateMinimapButton()
        ns:Print(ns.db.minimap.hide and L.CMD_MINIMAP_OFF or L.CMD_MINIMAP_ON)
    elseif command == "reset" then
        ns:ResetWindow()
        ns:Print(L.CMD_RESET)
    elseif command == "help" or command == "?" then
        ns:Print(L.CMD_HELP_1)
        ns:Print(L.CMD_HELP_2)
        ns:Print(L.CMD_HELP_3)
        ns:Print(L.CMD_HELP_4)
    else
        local d = findDungeon(message)
        if d then
            ns:Open(d.key)
        else
            ns:Print(L.CMD_UNKNOWN:format(message))
        end
    end
end

SLASH_DUNGEONQUESTCODEX1 = "/dqc"
SLASH_DUNGEONQUESTCODEX2 = "/dungeonquestcodex"
SlashCmdList["DUNGEONQUESTCODEX"] = handle

BINDING_HEADER_DUNGEONQUESTCODEX = ns.TITLE
BINDING_NAME_DUNGEONQUESTCODEX_TOGGLE = L.BINDING_TOGGLE

function DungeonQuestCodex_Toggle()
    ns:Toggle()
end
