local _, ns = ...

ns.Locales = {}
ns.LocaleOrder = {}
ns.NotesByLocale = {}

local active
local fallback

function ns:RegisterLocale(code, displayName, strings)
    if not ns.Locales[code] then
        ns.LocaleOrder[#ns.LocaleOrder + 1] = code
    end
    ns.Locales[code] = { name = displayName, strings = strings }
    if code == "enUS" then
        fallback = strings
        if not active then
            active = strings
        end
    end
end

function ns:RegisterNotes(code, notes)
    notes.quests = notes.quests or {}
    notes.dungeons = notes.dungeons or {}
    ns.NotesByLocale[code] = notes
end

ns.L = setmetatable({}, {
    __index = function(_, key)
        local value = active and active[key]
        if value == nil and fallback then
            value = fallback[key]
        end
        if value == nil then
            value = key
        end
        return value
    end,
})

function ns:ResolveLanguage()
    local want = ns.db and ns.db.language or "auto"
    if want == "auto" then
        want = GetLocale and GetLocale() or "enUS"
    end
    if not ns.Locales[want] then
        want = "enUS"
    end
    return want
end

function ns:ApplyLanguage()
    local code = ns:ResolveLanguage()
    ns.language = code
    fallback = ns.Locales.enUS and ns.Locales.enUS.strings
    active = (ns.Locales[code] and ns.Locales[code].strings) or fallback
    ns.Notes = ns.NotesByLocale[code] or ns.NotesByLocale.enUS or { quests = {}, dungeons = {} }
    ns.NotesFallback = ns.NotesByLocale.enUS or ns.Notes
    ns.useClientNames = (GetLocale and GetLocale() or "enUS") ~= "enUS" and code ~= "enUS"
    if ns.UI and ns.UI.ApplyFonts then
        ns.UI.ApplyFonts()
    end
    if ns.InvalidateStatus then
        ns:InvalidateStatus()
    end
end

function ns:QuestNote(id)
    local note = ns.Notes and ns.Notes.quests[id]
    if note == nil and ns.NotesFallback then
        note = ns.NotesFallback.quests[id]
    end
    return note
end

function ns:DungeonNote(key)
    local note = ns.Notes and ns.Notes.dungeons[key]
    if note == nil and ns.NotesFallback then
        note = ns.NotesFallback.dungeons[key]
    end
    return note
end

local function czechQuests()
    if ns.language ~= "csCZ" then
        return nil
    end
    local api = type(WowfCZ) == "table" and WowfCZ.API
    local quests = type(api) == "table" and api.Quest
    if type(quests) == "table" and quests.version == 1 then
        return quests
    end
    return nil
end

local function lookup(method, ...)
    local quests = czechQuests()
    if not quests or type(quests[method]) ~= "function" then
        return nil
    end
    local ok, value = pcall(quests[method], ...)
    if ok then
        return value
    end
    return nil
end

local function filled(value)
    if type(value) == "string" and value ~= "" then
        return value
    end
    return nil
end

function ns:TranslatedTitle(id)
    return filled(lookup("GetTitle", id))
end

function ns:TranslatedObjective(id)
    local text = lookup("GetText", id)
    return type(text) == "table" and filled(text.objective) or nil
end

function ns:TranslatedLine(id, original)
    return filled(lookup("GetObjective", id, original))
end

function ns:TranslatedFont()
    return filled(lookup("GetFontPath"))
end

ns:Listen("DB_READY", function()
    ns:ApplyLanguage()
end)
