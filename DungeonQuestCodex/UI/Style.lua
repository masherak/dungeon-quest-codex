local _, ns = ...

local UI = {}
ns.UI = UI

local STATUS = ns.STATUS

UI.color = {
    gold = { 1, 0.82, 0 },
    title = { 0.96, 0.80, 0.44 },
    text = { 0.93, 0.89, 0.82 },
    dim = { 0.66, 0.61, 0.54 },
    faint = { 0.46, 0.43, 0.39 },
    green = { 0.36, 0.86, 0.38 },
    red = { 0.94, 0.34, 0.28 },
    blue = { 0.45, 0.75, 1 },
    orange = { 1, 0.58, 0.18 },
    bronze = { 0.62, 0.44, 0.22 },
}

UI.MEDIA = "Interface\\AddOns\\DungeonQuestCodex\\Media\\"
UI.ICON_SMALL = UI.MEDIA .. "Icon64.tga"
UI.ICON_LARGE = UI.MEDIA .. "Icon128.tga"

UI.ART_CROP = {
    [1] = { left = 0.03, right = 0.97, center = 0.57, aspect = 4 / 3, thumb = { 0.34, 0.66, 0.36, 0.78 } },
    [2] = { left = 0, right = 1, center = 0.5, aspect = 16 / 9, thumb = { 0.33, 0.67, 0.2, 0.8 } },
}

local OWN_FONT = {
    csCZ = "Fonts\\ARIALN.TTF",
}

local fontObjects = {}

local function trySetFont(object, file, size, flags)
    local ok, success = pcall(object.SetFont, object, file, size, flags or "")
    return ok and success ~= false
end

local function applyFontFile(object, base)
    local file, size, flags = base:GetFont()
    local own = OWN_FONT[ns.language]
    if own then
        local translated = ns:TranslatedFont()
        if translated and trySetFont(object, translated, size, flags) then
            return
        end
        if trySetFont(object, own, size, flags) then
            return
        end
    end
    trySetFont(object, file, size, flags)
end

function UI.FontObject(name)
    local entry = fontObjects[name]
    if entry then
        return entry.object
    end
    local base = _G[name]
    if not CreateFont or type(base) ~= "table" or not base.GetFont then
        return name
    end
    local object = CreateFont("DungeonQuestCodex" .. name)
    object:CopyFontObject(base)
    fontObjects[name] = { object = object, base = base }
    applyFontFile(object, base)
    return object
end

function UI.ApplyFonts()
    for _, entry in pairs(fontObjects) do
        applyFontFile(entry.object, entry.base)
    end
end

function UI.UsesOwnFont()
    return OWN_FONT[ns.language] ~= nil
end

function UI.CreateText(parent, layer, font)
    local text = parent:CreateFontString(nil, layer, font)
    text:SetFontObject(UI.FontObject(font))
    return text
end

function UI.HasFile(path)
    if not GetFileIDFromPath then
        return true
    end
    local ok, id = pcall(GetFileIDFromPath, path)
    return ok and id ~= nil
end

function UI.Hex(c)
    return ("|cff%02x%02x%02x"):format(math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
end

function UI.Colorize(text, c)
    return UI.Hex(c) .. text .. "|r"
end

local atlasKnown = {}

function UI.HasAtlas(name)
    if not name then
        return false
    end
    local known = atlasKnown[name]
    if known == nil then
        known = false
        if C_Texture and C_Texture.GetAtlasInfo then
            local ok, info = pcall(C_Texture.GetAtlasInfo, name)
            known = ok and info ~= nil
        end
        atlasKnown[name] = known
    end
    return known
end

function UI.SetAtlas(texture, name, useSize)
    if UI.HasAtlas(name) then
        texture:SetAtlas(name, useSize and true or false)
        return true
    end
    return false
end

function UI.FirstAtlas(...)
    for i = 1, select("#", ...) do
        local name = select(i, ...)
        if UI.HasAtlas(name) then
            return name
        end
    end
    return nil
end

function UI.SetFirstAtlas(texture, useSize, ...)
    local name = UI.FirstAtlas(...)
    if name then
        texture:SetAtlas(name, useSize and true or false)
    else
        texture:SetTexture(nil)
    end
    return name
end

function UI.FitAtlas(texture, box, ...)
    local name = UI.SetFirstAtlas(texture, false, ...)
    local width, height = box, box
    if name then
        local info = C_Texture.GetAtlasInfo(name)
        local w, h = info and info.width or 0, info and info.height or 0
        if w > 0 and h > 0 then
            local scale = box / math.max(w, h)
            width, height = math.max(1, w * scale), math.max(1, h * scale)
        end
    end
    texture:SetSize(width, height)
    return name
end

UI.status = {
    [STATUS.DONE] = { atlases = { "UI-QuestTracker-Tracker-Check", "common-icon-checkmark" }, color = "green", key = "STATUS_DONE" },
    [STATUS.TURNIN] = { atlases = { "QuestTurnin" }, color = "gold", key = "STATUS_TURNIN" },
    [STATUS.ACTIVE] = { atlases = { "QuestTurnin" }, desaturate = true, color = "text", key = "STATUS_ACTIVE" },
    [STATUS.FAILED] = { atlases = { "questlog-questtypeicon-questfailed", "common-icon-redx" }, color = "red", key = "STATUS_FAILED" },
    [STATUS.AVAILABLE] = { atlases = { "QuestNormal" }, color = "gold", key = "STATUS_AVAILABLE" },
    [STATUS.LEVEL] = { atlases = { "QuestNormal" }, desaturate = true, alpha = 0.85, color = "dim", key = "STATUS_LEVEL" },
    [STATUS.LOCKED] = { atlases = { "questlog-questtypeicon-lock" }, color = "dim", key = "STATUS_LOCKED" },
    [STATUS.UNAVAILABLE] = { atlases = { "common-icon-redx" }, alpha = 0.45, color = "faint", key = "STATUS_UNAVAILABLE" },
}

local REPEAT_AVAILABLE = { "QuestDaily", "QuestNormal" }
local REPEAT_TURNIN = { "QuestRepeatableTurnin", "QuestTurnin" }

function UI.IsRepeatable(q)
    if not q or not q.f then
        return false
    end
    return q.f % 2 == 1 or math.floor(q.f / 2) % 2 == 1 or math.floor(q.f / 4) % 2 == 1
end

function UI.ApplyStatusIcon(texture, status, q, box)
    local visual = UI.status[status] or UI.status[STATUS.UNAVAILABLE]
    local names = visual.atlases
    if UI.IsRepeatable(q) then
        if status == STATUS.AVAILABLE or status == STATUS.LEVEL then
            names = REPEAT_AVAILABLE
        elseif status == STATUS.TURNIN or status == STATUS.ACTIVE then
            names = REPEAT_TURNIN
        end
    end
    UI.FitAtlas(texture, box or 18, unpack(names))
    texture:SetDesaturated(visual.desaturate and true or false)
    texture:SetAlpha(visual.alpha or 1)
end

function UI.StatusColor(status)
    local visual = UI.status[status] or UI.status[STATUS.UNAVAILABLE]
    return UI.color[visual.color]
end

function UI.QuestLevelColor(level)
    if level and GetQuestDifficultyColor then
        local ok, c = pcall(GetQuestDifficultyColor, level)
        if ok and type(c) == "table" and c.r then
            return { c.r, c.g, c.b }
        end
    end
    return UI.color.gold
end

function UI.DungeonLevelColor(d)
    local level = ns.player.level or 1
    if level < d.min - 2 then
        return UI.color.red
    elseif level < d.min then
        return UI.color.orange
    elseif level <= d.max then
        return UI.color.gold
    elseif level <= d.max + 4 then
        return UI.color.green
    end
    return UI.color.dim
end

function UI.ArtBannerCoords(d, width, height)
    local crop = UI.ART_CROP[d.artKind or 1]
    local span = (crop.right - crop.left)
    local fraction = (height / width) * crop.aspect * span
    local top = crop.center - fraction / 2
    local bottom = crop.center + fraction / 2
    return crop.left, crop.right, top, bottom
end

function UI.ArtThumbCoords(d)
    local crop = UI.ART_CROP[d.artKind or 1]
    return unpack(crop.thumb)
end

function UI.Font(fontString, r, g, b, shadow)
    if r then
        fontString:SetTextColor(r, g, b)
    end
    if shadow then
        fontString:SetShadowColor(0, 0, 0, 1)
        fontString:SetShadowOffset(1, -1)
    end
end
