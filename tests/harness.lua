local ADDON_DIR = arg[1]
local TEST_DIR = arg[2]
local api = dofile(TEST_DIR .. "/apidata.lua")

local problems = {}
local problemOrder = {}
local function problem(message)
    if not problems[message] then
        problems[message] = 0
        problemOrder[#problemOrder + 1] = message
    end
    problems[message] = problems[message] + 1
end

local state
local stats = { frames = 0, textures = 0, fontstrings = 0, atlasSets = 0, rowsInitialized = 0, questsRendered = 0, dungeonsRendered = 0, clicks = 0, tooltips = 0 }
local unknownAtlasRequests = {}
local chatLog = {}

local methodCache = {}
local function methodsFor(wtype)
    local cached = methodCache[wtype]
    if cached then
        return cached
    end
    local set = {}
    local visited = {}
    local function add(name)
        local w = api.widgets[name]
        if not w or visited[name] then
            return
        end
        visited[name] = true
        for _, m in ipairs(w.methods) do
            set[m] = true
        end
        for _, parent in ipairs(w.inherits) do
            add(parent)
        end
    end
    add(wtype)
    methodCache[wtype] = set
    return set
end

local INTRINSIC = { EventFrame = "Frame", DropdownButton = "Button", EventButton = "Button", EventEditBox = "EditBox" }
local POINTS = { TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true, RIGHT = true, BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true }
local LAYERS = { BACKGROUND = true, BORDER = true, ARTWORK = true, OVERLAY = true, HIGHLIGHT = true }
local STRATA = { BACKGROUND = true, LOW = true, MEDIUM = true, HIGH = true, DIALOG = true, FULLSCREEN = true, FULLSCREEN_DIALOG = true, TOOLTIP = true }
local FONTS = {}
for _, name in ipairs({ "GameFontNormal", "GameFontHighlight", "GameFontDisable", "GameFontNormalSmall", "GameFontHighlightSmall", "GameFontDisableSmall", "GameFontNormalLarge", "GameFontHighlightLarge", "GameFontNormalHuge", "NumberFontNormalSmall", "NumberFontNormal", "GameFontNormalMed3", "GameTooltipText", "GameTooltipHeaderText" }) do
    FONTS[name] = true
end
local CZECH = { "ě", "č", "ř", "ů", "ď", "ť", "ň", "Ě", "Č", "Ř", "Ů", "Ď", "Ť", "Ň" }
local function needsCzechFont(text)
    if type(text) ~= "string" then
        return false
    end
    for _, letter in ipairs(CZECH) do
        if text:find(letter, 1, true) then
            return true
        end
    end
    return false
end
local function checkBlizzardText(text, where)
    if needsCzechFont(text) then
        problem(where .. " shows letters the default font does not have: " .. text)
    end
end
local handlerCache = {}
local function handlersFor(wtype)
    local cached = handlerCache[wtype]
    if cached then
        return cached
    end
    local set = {}
    local visited = {}
    local function add(name)
        local w = api.widgets[name]
        if not w or visited[name] then
            return
        end
        visited[name] = true
        for _, h in ipairs(w.handlers or {}) do
            set[h] = true
        end
        for _, parent in ipairs(w.inherits) do
            add(parent)
        end
    end
    add(wtype)
    handlerCache[wtype] = set
    return set
end

local Mock = {}
local impl = {}
local function noop() end

local function isA(wtype, base, visited)
    if wtype == base then
        return true
    end
    visited = visited or {}
    local w = api.widgets[wtype]
    if not w or visited[wtype] then
        return false
    end
    visited[wtype] = true
    for _, parent in ipairs(w.inherits) do
        if isA(parent, base, visited) then
            return true
        end
    end
    return false
end

Mock.__index = function(t, k)
    local extras = rawget(t, "_extra")
    if extras and extras[k] ~= nil then
        return extras[k]
    end
    local allowed = methodsFor(rawget(t, "_type"))
    if allowed[k] then
        return impl[k] or noop
    end
    return nil
end

local function new(wtype, name, parent)
    local o = { _type = wtype, _name = name, _parent = parent, _scripts = {}, _shown = true, _w = 0, _h = 0, _kids = {}, _points = {} }
    setmetatable(o, Mock)
    if name then
        rawset(_G, name, o)
    end
    if parent and type(parent) == "table" and rawget(parent, "_kids") then
        parent._kids[#parent._kids + 1] = o
    end
    return o
end

local function isNumber(v)
    return type(v) == "number" and v == v
end

function impl.SetSize(self, w, h)
    if not isNumber(w) or not isNumber(h) then
        problem("SetSize with non-number on " .. self._type)
    end
    self._w, self._h = w or 0, h or 0
    local s = self._scripts.OnSizeChanged
    if s then
        s(self, w, h)
    end
end
function impl.SetWidth(self, w)
    if not isNumber(w) then
        problem("SetWidth with non-number on " .. self._type)
    end
    self._w = w or 0
end
function impl.SetHeight(self, h)
    if not isNumber(h) then
        problem("SetHeight with non-number on " .. self._type)
    end
    self._h = h or 0
end
function impl.GetWidth(self)
    return self._w
end
function impl.GetHeight(self)
    return self._h
end
function impl.GetSize(self)
    return self._w, self._h
end
function impl.SetPoint(self, point, a, b, c, d)
    if type(point) ~= "string" or not POINTS[point] then
        problem("SetPoint invalid point " .. tostring(point))
    end
    if type(a) == "string" and not POINTS[a] then
        problem("SetPoint invalid relative point " .. tostring(a))
    end
    if type(b) == "string" and not POINTS[b] then
        problem("SetPoint invalid relative point " .. tostring(b))
    end
    for _, v in ipairs({ c, d }) do
        if v ~= nil and not isNumber(v) then
            problem("SetPoint non-number offset")
        end
    end
    if type(a) == "table" and rawget(a, "_type") == nil then
        problem("SetPoint relative to a non-region table")
    end
    self._points[#self._points + 1] = { point, a, b, c, d }
end
function impl.ClearAllPoints(self)
    self._points = {}
end
function impl.SetAllPoints(self, other)
    self._points = { { "ALL", other } }
end
function impl.GetPoint(self, index)
    local p = self._points[index or 1]
    if not p then
        return nil
    end
    return p[1], UIParent, p[1], 0, 0
end
function impl.GetCenter()
    return 100, 100
end
function impl.GetEffectiveScale()
    return 1
end
function impl.GetScale(self)
    return self._scale or 1
end
function impl.SetScale(self, s)
    if not isNumber(s) or s <= 0 then
        problem("SetScale invalid")
    end
    self._scale = s
end
function impl.Show(self)
    if self._name == "DungeonQuestCodexTooltip" then
        stats.ownTooltips = (stats.ownTooltips or 0) + 1
        for line = 1, 1 + #(self._lines or {}) do
            local text = rawget(_G, "DungeonQuestCodexTooltipTextLeft" .. line)
            local font = text and text._font
            local file = type(font) == "table" and rawget(font, "_fontFile")
            if not file or file:find("Fonts\\FRIZQT", 1, true) == 1 then
                problem("own tooltip line " .. line .. " is shown without the Czech font")
            end
        end
    end
    local was = self._shown
    self._shown = true
    if not was and self._scripts.OnShow then
        self._scripts.OnShow(self)
    end
end
function impl.Hide(self)
    local was = self._shown
    self._shown = false
    if was and self._scripts.OnHide then
        self._scripts.OnHide(self)
    end
end
function impl.SetShown(self, shown)
    if shown then
        impl.Show(self)
    else
        impl.Hide(self)
    end
end
function impl.IsShown(self)
    return self._shown
end
function impl.IsVisible(self)
    local o = self
    while o and type(o) == "table" do
        if not rawget(o, "_shown") then
            return false
        end
        o = rawget(o, "_parent")
    end
    return true
end
function impl.GetParent(self)
    return self._parent
end
function impl.SetParent(self, parent)
    self._parent = parent
end
function impl.GetName(self)
    return self._name
end
function impl.GetObjectType(self)
    return self._type
end
function impl.SetScript(self, name, fn)
    if not handlersFor(self._type)[name] then
        problem("SetScript " .. tostring(name) .. " is not a handler of " .. self._type)
    end
    if fn ~= nil and type(fn) ~= "function" then
        problem("SetScript non-function for " .. tostring(name))
    end
    self._scripts[name] = fn
end
function impl.GetScript(self, name)
    return self._scripts[name]
end
function impl.HookScript(self, name, fn)
    if not handlersFor(self._type)[name] then
        problem("HookScript " .. tostring(name) .. " is not a handler of " .. self._type)
    end
    local old = self._scripts[name]
    self._scripts[name] = function(...)
        if old then
            old(...)
        end
        fn(...)
    end
end
function impl.CreateTexture(self, name, layer, template, sublevel)
    if layer ~= nil and not LAYERS[layer] then
        problem("CreateTexture invalid layer " .. tostring(layer))
    end
    if sublevel ~= nil and (not isNumber(sublevel) or sublevel < -8 or sublevel > 7) then
        problem("CreateTexture invalid sublevel")
    end
    stats.textures = stats.textures + 1
    return new("Texture", name, self)
end
function impl.CreateMaskTexture(self)
    return new("MaskTexture", nil, self)
end
function impl.CreateFontString(self, name, layer, font)
    if layer ~= nil and not LAYERS[layer] then
        problem("CreateFontString invalid layer " .. tostring(layer))
    end
    if font ~= nil and not FONTS[font] then
        problem("CreateFontString unverified font " .. tostring(font))
    end
    stats.fontstrings = stats.fontstrings + 1
    local fs = new("FontString", name, self)
    fs._font = font
    return fs
end
function impl.SetFontObject(self, font)
    if type(font) == "string" and not FONTS[font] then
        problem("SetFontObject unverified font " .. tostring(font))
    elseif type(font) ~= "string" and type(font) ~= "table" then
        problem("SetFontObject invalid argument")
    end
    self._font = font
end
function impl.GetFontObject(self)
    return self._font
end
function impl.SetText(self, text, r, g, b)
    if text ~= nil and type(text) ~= "string" and type(text) ~= "number" then
        problem("SetText with " .. type(text) .. " on " .. self._type)
    end
    if type(text) == "string" then
        if text:find("%%[ds%.]") then
            problem("SetText with unformatted placeholder: " .. text:sub(1, 60))
        end
        if needsCzechFont(text) then
            local font = self._type == "Button" and self._normalFont or self._font
            local file = type(font) == "table" and rawget(font, "_fontFile")
            if self._type == "GameTooltip" then
                if self._name == "GameTooltip" then
                    problem("shared tooltip shows letters the default font does not have: " .. text:sub(1, 60))
                end
            elseif self._type == "EditBox" then
                problem("edit box with Czech letters: " .. text:sub(1, 60))
            elseif not file or file:find("Fonts\\FRIZQT", 1, true) == 1 then
                problem("text uses letters the default font does not have: " .. text:sub(1, 60))
            end
        end
        local opens = select(2, text:gsub("|c%x%x%x%x%x%x%x%x", ""))
        local closes = select(2, text:gsub("|r", ""))
        if opens ~= closes then
            problem("SetText unbalanced color codes: " .. text:sub(1, 80))
        end
    end
    self._text = text
    for _, v in ipairs({ r, g, b }) do
        if not isNumber(v) then
            problem("SetText color non-number")
        end
    end
end
function impl.IsTruncated(self)
    return state ~= nil and state.truncated == true
end
function impl.GetText(self)
    return self._text
end
function impl.GetStringHeight(self)
    local text = tostring(self._text or "")
    local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|A.-|a", "##")
    local width = self._w > 0 and self._w or 200
    local lines = 0
    for segment in (plain .. "\n"):gmatch("(.-)\n") do
        lines = lines + math.max(1, math.ceil(#segment * 6.2 / width))
    end
    return lines * 13
end
function impl.GetStringWidth(self)
    return #tostring(self._text or "") * 6
end
function impl.SetTextColor(self, r, g, b, a)
    if not isNumber(r) or not isNumber(g) or not isNumber(b) or (a ~= nil and not isNumber(a)) then
        problem("SetTextColor non-number on " .. self._type)
    end
end
function impl.SetShadowColor(self, r, g, b, a)
    if not isNumber(r) or not isNumber(g) or not isNumber(b) then
        problem("SetShadowColor non-number")
    end
end
function impl.SetShadowOffset(self, x, y)
    if not isNumber(x) or not isNumber(y) then
        problem("SetShadowOffset non-number")
    end
end
function impl.SetJustifyH(self, v)
    if v ~= "LEFT" and v ~= "CENTER" and v ~= "RIGHT" then
        problem("SetJustifyH invalid " .. tostring(v))
    end
end
function impl.SetJustifyV(self, v)
    if v ~= "TOP" and v ~= "MIDDLE" and v ~= "BOTTOM" then
        problem("SetJustifyV invalid " .. tostring(v))
    end
end
function impl.SetAtlas(self, name, useSize)
    stats.atlasSets = stats.atlasSets + 1
    if type(name) ~= "string" then
        problem("SetAtlas non-string")
        return
    end
    local info = api.atlases[name:lower()]
    if not info then
        problem("SetAtlas unknown atlas " .. name)
        return
    end
    self._atlas = name
    if useSize then
        self._w, self._h = info[1], info[2]
    end
end
local checkedMedia = {}
local function checkAddonTexture(value, where)
    local relative = value:match("^[Ii]nterface[\\/][Aa]dd[Oo]ns[\\/]DungeonQuestCodex[\\/](.+)$")
    if not relative then
        if value:lower():find("addons", 1, true) then
            problem(where .. " points into another addon folder: " .. value)
        end
        return
    end
    if checkedMedia[value] ~= nil then
        return
    end
    checkedMedia[value] = true
    local handle = io.open(ADDON_DIR .. "/" .. relative:gsub("\\", "/"), "rb")
    if not handle then
        problem(where .. " file missing in the addon: " .. value)
        return
    end
    local header = handle:read(18)
    handle:close()
    if not relative:lower():find("%.tga$") then
        problem(where .. " is not a .tga file: " .. value)
        return
    end
    if not header or #header < 18 then
        problem(where .. " truncated texture: " .. value)
        return
    end
    local kind, bits = header:byte(3), header:byte(17)
    local width = header:byte(13) + header:byte(14) * 256
    local height = header:byte(15) + header:byte(16) * 256
    local function powerOfTwo(n)
        while n > 1 and n % 2 == 0 do
            n = n / 2
        end
        return n == 1
    end
    if kind ~= 2 or bits ~= 32 then
        problem(where .. " must be an uncompressed 32-bit TGA: " .. value)
    end
    if not powerOfTwo(width) or not powerOfTwo(height) then
        problem(where .. " size is not a power of two: " .. value)
    end
end

function impl.SetTexture(self, value, a, b)
    if value ~= nil and type(value) ~= "string" and type(value) ~= "number" then
        problem("SetTexture invalid argument type " .. type(value))
    end
    if type(value) == "string" then
        checkAddonTexture(value, "SetTexture")
    end
    self._texture = value
end
function impl.SetTexCoord(self, ...)
    local n = select("#", ...)
    if n ~= 4 and n ~= 8 then
        problem("SetTexCoord wrong arg count " .. n)
    end
    for i = 1, n do
        local v = select(i, ...)
        if not isNumber(v) then
            problem("SetTexCoord non-number")
        elseif v < -0.5 or v > 1.5 then
            problem("SetTexCoord out of range " .. tostring(v))
        end
    end
end
function impl.SetColorTexture(self, r, g, b, a)
    if not isNumber(r) or not isNumber(g) or not isNumber(b) or (a ~= nil and not isNumber(a)) then
        problem("SetColorTexture non-number")
    end
end
function impl.SetVertexColor(self, r, g, b, a)
    if not isNumber(r) or not isNumber(g) or not isNumber(b) then
        problem("SetVertexColor non-number")
    end
end
function impl.SetGradient(self, orientation, c1, c2)
    if orientation ~= "HORIZONTAL" and orientation ~= "VERTICAL" then
        problem("SetGradient invalid orientation")
    end
    if type(c1) ~= "table" or type(c2) ~= "table" then
        problem("SetGradient expects color objects")
    end
end
function impl.SetAlpha(self, a)
    if not isNumber(a) or a < 0 or a > 1 then
        problem("SetAlpha invalid " .. tostring(a))
    end
end
function impl.SetBlendMode(self, mode)
    if mode ~= "ADD" and mode ~= "BLEND" and mode ~= "DISABLE" and mode ~= "ALPHAKEY" and mode ~= "MOD" then
        problem("SetBlendMode invalid " .. tostring(mode))
    end
end
function impl.SetDrawLayer(self, layer, sublevel)
    if not LAYERS[layer] then
        problem("SetDrawLayer invalid layer " .. tostring(layer))
    end
end
function impl.AddMaskTexture(self, mask)
    if type(mask) ~= "table" or mask._type ~= "MaskTexture" then
        problem("AddMaskTexture invalid mask")
    end
end
function impl.SetStatusBarTexture(self, tex)
    if type(tex) ~= "table" and type(tex) ~= "string" and type(tex) ~= "number" then
        problem("SetStatusBarTexture invalid")
    end
end
function impl.SetMinMaxValues(self, a, b)
    if not isNumber(a) or not isNumber(b) then
        problem("SetMinMaxValues non-number")
    end
end
function impl.SetValue(self, v)
    if not isNumber(v) then
        problem("SetValue non-number")
    end
    self._value = v
end
function impl.RegisterEvent(self, event)
    if not api.events[event] then
        error("Attempt to register unknown event \"" .. tostring(event) .. "\"", 2)
    end
    self._events = self._events or {}
    self._events[event] = true
    return true
end
function impl.SetFrameStrata(self, strata)
    if not STRATA[strata] then
        problem("SetFrameStrata invalid " .. tostring(strata))
    end
end
function impl.SetFrameLevel(self, level)
    if not isNumber(level) then
        problem("SetFrameLevel non-number")
    end
end
function impl.RegisterForClicks(self, ...)
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if type(v) ~= "string" or not v:find("Button") and v ~= "AnyUp" and v ~= "AnyDown" then
            problem("RegisterForClicks invalid " .. tostring(v))
        end
    end
end
function impl.RegisterForDrag(self, ...)
    for i = 1, select("#", ...) do
        if type(select(i, ...)) ~= "string" then
            problem("RegisterForDrag invalid")
        end
    end
end
function impl.SetHighlightTexture(self, tex)
    if tex == nil then
        problem("SetHighlightTexture nil")
    end
end
function impl.SetOwner(self, owner, anchor)
    if type(owner) ~= "table" then
        problem("GameTooltip:SetOwner invalid owner")
    end
    if type(anchor) ~= "string" or not anchor:find("^ANCHOR_") then
        problem("GameTooltip:SetOwner invalid anchor")
    end
    if self._name == "DungeonQuestCodexTooltip" then
        for line = 1, 30 do
            _G["DungeonQuestCodexTooltipTextLeft" .. line]._font = nil
        end
    end
    self._lines = {}
end
function impl.NumLines(self)
    return 1 + #(self._lines or {})
end
function impl.SetNormalFontObject(self, font)
    self._normalFont = font
end
function impl.GetFont(self)
    return self._fontFile, self._fontSize, self._fontFlags or ""
end
function impl.CopyFontObject(self, other)
    local source = type(other) == "string" and rawget(_G, other) or other
    if type(source) ~= "table" then
        problem("CopyFontObject invalid source")
        return
    end
    self._fontFile, self._fontSize, self._fontFlags = source._fontFile, source._fontSize, source._fontFlags
end
function impl.SetFont(self, file, size, flags)
    if type(file) ~= "string" or not isNumber(size) or type(flags) ~= "string" then
        problem("SetFont invalid arguments")
        return false
    end
    local addon = file:match("^Interface\\AddOns\\([^\\]+)\\")
    if addon and not (addon == "WowfCZ" and os.getenv("DQC_WOWFCZ")) then
        return false
    end
    if not addon and not file:find("^Fonts\\") then
        return false
    end
    self._fontFile, self._fontSize, self._fontFlags = file, size, flags
    return true
end
function impl.AddLine(self, text, r, g, b, wrap)
    if self._name == "GameTooltip" then
        checkBlizzardText(text, "shared tooltip")
    end
    if text ~= nil and type(text) ~= "string" and type(text) ~= "number" then
        problem("GameTooltip:AddLine invalid text type " .. type(text))
    end
    if type(text) == "string" and text:find("%%[ds]") then
        problem("Tooltip line with unformatted placeholder: " .. text:sub(1, 60))
    end
    self._lines = self._lines or {}
    self._lines[#self._lines + 1] = text
end
function impl.SetAutoFocus(self, v)
    if type(v) ~= "boolean" then
        problem("SetAutoFocus non-boolean")
    end
end
function impl.SetWordWrap(self, v)
    if type(v) ~= "boolean" then
        problem("SetWordWrap non-boolean")
    end
end
function impl.SetSpacing(self, v)
    if not isNumber(v) then
        problem("SetSpacing non-number")
    end
end
function impl.SetDesaturated(self, v)
    if type(v) ~= "boolean" then
        problem("SetDesaturated non-boolean")
    end
end
function impl.EnableMouse(self, v)
    if type(v) ~= "boolean" then
        problem("EnableMouse non-boolean")
    end
end
function impl.SetMovable(self, v)
    if type(v) ~= "boolean" then
        problem("SetMovable non-boolean")
    end
end
function impl.SetClampedToScreen(self, v)
    if type(v) ~= "boolean" then
        problem("SetClampedToScreen non-boolean")
    end
end
function impl.SetToplevel(self, v)
    if type(v) ~= "boolean" then
        problem("SetToplevel non-boolean")
    end
end

local views = {}

local function makeListView()
    local view = { kind = "list" }
    function view:SetElementExtent(n)
        if not isNumber(n) then
            problem("SetElementExtent non-number")
        end
        self.extent = n
    end
    function view:SetElementExtentCalculator(fn)
        self.calculator = fn
    end
    function view:SetElementInitializer(frameType, init)
        self.factory = function(factory)
            factory(frameType, init)
        end
    end
    function view:SetElementFactory(fn)
        self.factory = fn
    end
    function view:SetPadding() end
    function view:SetPanExtent(n)
        if not isNumber(n) or n <= 0 then
            problem("SetPanExtent invalid extent")
        end
        self.panExtent = n
    end
    return view
end

local function scrollBoxListSetup(box)
    box._extra = box._extra or {}
    box._rows = {}
    box._extra.SetDataProvider = function(self, provider, retain)
        if type(provider) ~= "table" or not provider._items then
            problem("SetDataProvider invalid provider")
            return
        end
        self._provider = provider
        self._rows = {}
        local view = self._view
        if not view or not view.factory then
            problem("ScrollBox has no view/factory")
            return
        end
        for index, data in ipairs(provider._items) do
            if view.calculator then
                local extent = view.calculator(index, data)
                if not isNumber(extent) then
                    problem("extent calculator returned non-number")
                end
            elseif not view.extent then
                problem("list view without extent")
            end
            view.factory(function(frameType, init)
                local base = INTRINSIC[frameType] or frameType
                if not api.widgets[base] then
                    problem("factory unknown frame type " .. tostring(frameType))
                end
                local row = new(base, nil, self)
                row._elementData = data
                row._extra = { GetElementData = function(r) return r._elementData end }
                init(row, data)
                stats.rowsInitialized = stats.rowsInitialized + 1
                self._rows[#self._rows + 1] = row
            end, data)
        end
    end
    box._extra.ForEachFrame = function(self, fn)
        for _, row in ipairs(self._rows) do
            fn(row, row._elementData)
        end
    end
    box._extra.ScrollToElementData = function(self, data, alignment, offset, noInterpolation)
        if not isNumber(alignment) or alignment < -1 or alignment > 1 then
            problem("ScrollToElementData invalid alignment " .. tostring(alignment))
        end
        if offset ~= nil and not isNumber(offset) then
            problem("ScrollToElementData invalid offset")
        end
        local found = false
        for _, item in ipairs(self._provider and self._provider._items or {}) do
            if item == data then
                found = true
            end
        end
        if not found then
            problem("ScrollToElementData with data not in provider")
        end
    end
    box._extra.FullUpdate = noop
    box._extra.ScrollToBegin = noop
    box._extra.SetEdgeFadeLength = function(self, length)
        if not isNumber(length) or length <= 0 then
            problem("SetEdgeFadeLength invalid length")
        end
        self._edgeFade = length
    end
    box._extra.GetDataProvider = function(self)
        return self._provider
    end
end

local function scrollBoxSetup(box)
    box._extra = box._extra or {}
    box._extra.FullUpdate = function(self, immediately)
        local found = false
        for _, kid in ipairs(self._kids) do
            if rawget(kid, "scrollable") then
                found = true
                if kid._h <= 0 then
                    problem("scroll content has no height at FullUpdate")
                end
            end
        end
        if not found then
            problem("WowScrollBox FullUpdate without a scrollable child")
        end
    end
    box._extra.ScrollToBegin = noop
    box._extra.SetEdgeFadeLength = function(self, length)
        if not isNumber(length) or length <= 0 then
            problem("SetEdgeFadeLength invalid length")
        end
        self._edgeFade = length
    end
end

local menuLog = {}
local templateSetup = {
    GameTooltipTemplate = function(f)
        for line = 1, 30 do
            new("FontString", f._name .. "TextLeft" .. line, f)
        end
    end,
    PortraitFrameTemplate = function(f)
        f._extra = {
            SetTitle = function(self, text)
                if type(text) ~= "string" then
                    problem("SetTitle non-string")
                end
            end,
            SetPortraitAtlasRaw = function(self, atlas)
                if not api.atlases[tostring(atlas):lower()] then
                    problem("SetPortraitAtlasRaw unknown atlas " .. tostring(atlas))
                end
            end,
            SetPortraitToAsset = noop,
            SetPortraitTextureRaw = function(self, texture)
                if type(texture) ~= "string" then
                    problem("SetPortraitTextureRaw non-string")
                else
                    checkAddonTexture(texture, "SetPortraitTextureRaw")
                end
                self._portraitTexture = texture
            end,
        }
        f.TitleContainer = new("Frame", nil, f)
        f.CloseButton = new("Button", nil, f)
        f.NineSlice = new("Frame", nil, f)
        f.Bg = new("Texture", nil, f)
    end,
    WowScrollBoxList = scrollBoxListSetup,
    WowScrollBox = scrollBoxSetup,
    MinimalScrollBar = function(f)
        f._extra = { SetHideIfUnscrollable = noop }
    end,
    SearchBoxTemplate = function(f)
        f._scripts.OnTextChanged = function() end
    end,
    UIPanelButtonTemplate = function() end,
    WowStyle1FilterDropdownTemplate = function(f)
        f.Text = new("FontString", nil, f)
        f.Text._font = "GameFontNormal"
        f.text = "Filter"
        f._extra = {
            SetText = function(self, text)
                self.text = text
                self.Text:SetText(text)
            end,
            SetupMenu = function(self, generator)
                self.Text:SetText(self.text)
                local owner, root = self, {}
                function root:CreateTitle(text)
                    if type(text) ~= "string" then
                        problem("menu CreateTitle non-string")
                    end
                    checkBlizzardText(text, "menu title")
                end
                function root:CreateCheckbox(text, isSelected, setSelected)
                    if type(text) ~= "string" or type(isSelected) ~= "function" or type(setSelected) ~= "function" then
                        problem("menu CreateCheckbox invalid arguments")
                    end
                    checkBlizzardText(text, "menu checkbox")
                    menuLog[#menuLog + 1] = { text = text, isSelected = isSelected, setSelected = function()
                        setSelected()
                        owner.Text:SetText(owner.text)
                    end }
                end
                function root:CreateDivider() end
                generator(self, root)
            end,
        }
    end,
}

local function createFrame(frameType, name, parent, template)
    if type(frameType) ~= "string" then
        error("CreateFrame: invalid frame type", 2)
    end
    local base = INTRINSIC[frameType] or frameType
    if not api.widgets[base] then
        error("CreateFrame: unknown frame type " .. frameType, 2)
    end
    if parent ~= nil and (type(parent) ~= "table" or rawget(parent, "_type") == nil) then
        problem("CreateFrame with invalid parent")
    end
    stats.frames = stats.frames + 1
    local f = new(base, name, parent)
    f._frameType = frameType
    if template then
        for part in tostring(template):gmatch("[^,%s]+") do
            local known = api.templates[part]
            if known == nil then
                problem("CreateFrame unknown template " .. part)
            else
                local expected = INTRINSIC[known] or known
                if known ~= "" and expected ~= base and not isA(base, expected) and not isA(expected, base) then
                    problem("CreateFrame template " .. part .. " is for " .. known .. " but used with " .. frameType)
                end
            end
            local setup = templateSetup[part]
            if setup then
                setup(f)
            elseif known ~= nil then
                problem("harness has no setup for template " .. part)
            end
        end
    end
    return f
end

state = {
    faction = "Alliance", classFile = "WARRIOR", classID = 1, raceID = 1, level = 25,
    completed = {}, log = {}, objectives = {}, instance = nil, locale = "enUS", combat = false,
}

local timers = {}
local function runTimers()
    local guard = 0
    while #timers > 0 and guard < 200 do
        guard = guard + 1
        local batch = timers
        timers = {}
        for _, fn in ipairs(batch) do
            fn()
        end
    end
end

local defined = {}
local function define(name, value, skipCheck)
    if not skipCheck and not api.globals[name] then
        problem("harness defines global not present in the client API list: " .. name)
    end
    local head, tail = name:match("^([%w_]+)%.([%w_]+)$")
    if head then
        local t = rawget(_G, head)
        if not t then
            t = {}
            rawset(_G, head, t)
        end
        t[tail] = value
    else
        rawset(_G, name, value)
    end
    defined[name] = true
end

rawset(_G, "UIParent", new("Frame", "UIParent"))
UIParent._w, UIParent._h = 1228, 768
rawset(_G, "Minimap", new("Minimap", "Minimap", UIParent))
Minimap._w, Minimap._h = 140, 140
rawset(_G, "GameTooltip", new("GameTooltip", "GameTooltip", UIParent))
for name in pairs(FONTS) do
    local object = new("Font", name)
    object._fontFile = name:find("^Number") and "Fonts\\ARIALN.TTF" or "Fonts\\FRIZQT__.TTF"
    object._fontSize, object._fontFlags = 12, ""
end
define("CreateFont", function(name)
    if type(name) ~= "string" or name == "" then
        problem("CreateFont without a name")
    end
    return new("Font", name)
end)
if os.getenv("DQC_WOWFCZ") then
    rawset(_G, "WowfCZ", { API = { Quest = {
        version = 1,
        GetTitle = function(id)
            if type(id) ~= "number" then
                problem("GetTitle without a quest number")
            end
            if state.sameTitle then
                return "Český název č. " .. (state.sameTitle[id] or id)
            end
            if id % 7 == 0 then
                error("simulated failure of the other addon")
            end
            return id % 3 ~= 0 and "Český název č. " .. id or nil
        end,
        GetText = function(id)
            return id % 3 ~= 0 and { title = "x", objective = "Český úkol questu č. " .. id } or nil
        end,
        GetObjective = function(id, original)
            if type(original) ~= "string" then
                problem("GetObjective without the original line")
            end
            return id % 2 == 0 and "Zabito nepřátel: " .. original or nil
        end,
        GetFontPath = function() return "Interface\\AddOns\\WowfCZ\\Fonts\\FRIZQT__.ttf" end,
    } } })
end
define("C_SkillInfo.GetSkillLineInfoByID", function(id)
    local rank = state.skills and state.skills[id]
    return rank and { skillID = id, rank = rank, maxRank = 300 } or nil
end)
define("C_Item.GetItemCount", function(id, bank) return state.items and state.items[id] or 0 end)
define("C_Reputation.GetFactionDataByID", function(id)
    local standing = state.reputation and state.reputation[id]
    return standing and { factionID = id, name = "Faction" .. id, currentStanding = standing } or nil
end)
rawset(_G, "DEFAULT_CHAT_FRAME", { AddMessage = function(_, text)
    if type(text) ~= "string" then
        problem("AddMessage non-string")
    else
        if text:find("%%[ds]") then
            problem("chat message with unformatted placeholder: " .. text:sub(1, 80))
        end
        chatLog[#chatLog + 1] = text
    end
end })
rawset(_G, "UISpecialFrames", {})
rawset(_G, "SOUNDKIT", { IG_MAINMENU_OPTION_CHECKBOX_ON = 856, IG_QUEST_LIST_OPEN = 875, IG_QUEST_LIST_CLOSE = 876 })
rawset(_G, "LOCALIZED_CLASS_NAMES_MALE", { WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest", SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid" })
rawset(_G, "RAID_CLASS_COLORS", { WARRIOR = { r = 0.78, g = 0.61, b = 0.43 }, PALADIN = { r = 0.96, g = 0.55, b = 0.73 }, MAGE = { r = 0.25, g = 0.78, b = 0.92 } })
rawset(_G, "ScrollBoxConstants", { RetainScrollPosition = true, DiscardScrollPosition = false, UpdateImmediately = true, NoScrollInterpolation = true, AlignBegin = 0, AlignCenter = 0.5, AlignEnd = 1, AlignNearest = -1 })
rawset(_G, "ScrollUtil", {
    InitScrollBoxListWithScrollBar = function(box, bar, view)
        if type(box) ~= "table" or type(bar) ~= "table" or type(view) ~= "table" then
            problem("InitScrollBoxListWithScrollBar invalid arguments")
        end
        box._view = view
    end,
    InitScrollBoxWithScrollBar = function(box, bar, view)
        box._view = view
        local found = false
        for _, kid in ipairs(box._kids) do
            if rawget(kid, "scrollable") then
                found = true
            end
        end
        if not found then
            problem("InitScrollBoxWithScrollBar called before a scrollable child exists")
        end
    end,
})
rawset(_G, "UiMapPoint", { CreateFromCoordinates = function(map, x, y)
    if not isNumber(map) or not isNumber(x) or not isNumber(y) or x < 0 or x > 1 or y < 0 or y > 1 then
        problem("UiMapPoint.CreateFromCoordinates invalid arguments")
    end
    return { uiMapID = map, position = { x = x, y = y } }
end })
rawset(_G, "MinimalSliderWithSteppersMixin", { Label = { Left = 1, Right = 2, Top = 3, Min = 4, Max = 5 } })

define("CreateFrame", createFrame)
define("CreateScrollBoxListLinearView", function() local v = makeListView() views[#views + 1] = v return v end)
define("CreateScrollBoxLinearView", function() return { kind = "plain", SetPanExtent = function() end } end)
define("CreateDataProvider", function(items)
    if type(items) ~= "table" then
        problem("CreateDataProvider non-table")
        items = {}
    end
    return { _items = items }
end)
define("GetLocale", function() return state.locale end)
define("UnitFactionGroup", function(unit) return state.faction, state.faction end)
define("UnitClass", function(unit) return state.classFile, state.classFile, state.classID end)
define("UnitRace", function(unit) return "Race", "Race", state.raceID end)
define("UnitLevel", function(unit) return state.level end)
define("IsInInstance", function()
    if state.instance then
        return true, state.instance.kind
    end
    return false, "none"
end)
define("GetInstanceInfo", function()
    if state.instance then
        return "Name", state.instance.kind, 1, "Normal", 5, 0, false, state.instance.map
    end
    return "Azeroth", "none", 0, "", 0, 0, false, 0
end)
define("InCombatLockdown", function() return state.combat end)
define("IsShiftKeyDown", function() return state.shift or false end)
define("IsModifiedClick", function(action) return state.modified or false end)
define("GetCursorPosition", function() return 300, 300 end)
define("PlaySound", function(id)
    if not isNumber(id) then
        problem("PlaySound non-number")
    end
end)
define("GetQuestDifficultyColor", function(level)
    if not isNumber(level) then
        problem("GetQuestDifficultyColor non-number")
    end
    return { r = 1, g = 0.82, b = 0, font = "QuestDifficulty_Standard" }
end)
define("CreateColor", function(r, g, b, a) return { r = r, g = g, b = b, a = a } end)
define("CreateAtlasMarkup", function(atlas, h, w)
    if not api.atlases[tostring(atlas):lower()] then
        problem("CreateAtlasMarkup unknown atlas " .. tostring(atlas))
    end
    return "|A:" .. atlas .. ":" .. tostring(h) .. ":" .. tostring(w) .. "|a"
end)
define("GetQuestLink", function(id) return "|cffffff00|Hquest:" .. id .. "|h[Quest]|h|r" end)
define("OpenWorldMap", function(map)
    if not isNumber(map) then
        problem("OpenWorldMap non-number")
    end
    state.mapOpened = map
end)
define("C_QuestLog.IsQuestFlaggedCompleted", function(id) return state.completed[id] or false end)
define("C_QuestLog.IsOnQuest", function(id) return state.log[id] ~= nil end)
define("C_QuestLog.ReadyForTurnIn", function(id) return state.log[id] == "ready" end)
define("C_QuestLog.IsComplete", function(id) return state.log[id] == "ready" end)
define("C_QuestLog.IsFailed", function(id) return state.log[id] == "failed" end)
define("C_QuestLog.GetQuestObjectives", function(id) return state.objectives[id] or {} end)
define("C_QuestLog.GetTitleForQuestID", function(id) return state.titles and state.titles[id] or nil end)
define("C_Map.GetMapInfo", function(map)
    if not isNumber(map) then
        problem("C_Map.GetMapInfo non-number")
        return nil
    end
    return { mapID = map, name = "Zone" .. map, mapType = 3 }
end)
define("C_Map.CanSetUserWaypointOnMap", function(map) return true end)
define("C_Map.SetUserWaypoint", function(point)
    if type(point) ~= "table" then
        problem("SetUserWaypoint invalid point")
    end
    state.waypoint = point
    return true
end)
define("C_SuperTrack.SetSuperTrackedUserWaypoint", function(v) state.supertracked = v end)
define("C_Timer.After", function(seconds, fn)
    if not isNumber(seconds) or type(fn) ~= "function" then
        problem("C_Timer.After invalid arguments")
        return
    end
    timers[#timers + 1] = fn
end)
local hiddenFiles = {}
define("GetFileIDFromPath", function(path)
    if type(path) ~= "string" then
        problem("GetFileIDFromPath non-string")
        return nil
    end
    local relative = path:match("^[Ii]nterface[\\/][Aa]dd[Oo]ns[\\/]DungeonQuestCodex[\\/](.+)$")
    if not relative or hiddenFiles[path] or os.getenv("DQC_NO_MEDIA") then
        return nil
    end
    local handle = io.open(ADDON_DIR .. "/" .. relative:gsub("\\", "/"), "rb")
    if not handle then
        return nil
    end
    handle:close()
    return -1000
end)
define("C_Texture.GetAtlasInfo", function(name)
    if type(name) ~= "string" then
        problem("GetAtlasInfo non-string")
        return nil
    end
    local info = api.atlases[name:lower()]
    if not info then
        unknownAtlasRequests[name] = true
        return nil
    end
    return { width = info[1], height = info[2] }
end)
define("C_Item.GetItemNameByID", function(id) return nil end)
define("C_LFGList.GetActivityInfoTable", function(id) return { fullName = "Activity " .. tostring(id) } end)

local settingsLog = { checkboxes = 0, dropdowns = 0, sliders = 0, proxies = {} }
local settingsPanel = new("Frame", "SettingsPanel")
settingsPanel:Hide()
rawset(_G, "SettingsPanel", settingsPanel)
local gameMenu = new("Frame", "GameMenuFrame")
gameMenu:Hide()
rawset(_G, "GameMenuFrame", gameMenu)
define("HideUIPanel", function(frame)
    if state.combat then
        problem("HideUIPanel called in combat")
    end
    frame:Hide()
end)
local function openCenterPanel()
    for _, frameName in ipairs(UISpecialFrames) do
        local special = rawget(_G, frameName)
        if special and special:IsShown() then
            special:Hide()
        end
    end
end
rawset(_G, "Settings", {
    VarType = { Boolean = "boolean", Number = "number", String = "string" },
    RegisterVerticalLayoutCategory = function(name)
        if type(name) ~= "string" then
            problem("Settings category name non-string")
        end
        return { GetID = function() return 4242 end, name = name }, { AddInitializer = function(_, init)
            if init == nil then
                problem("layout:AddInitializer(nil)")
            end
        end }
    end,
    RegisterProxySetting = function(category, variable, variableType, name, defaultValue, getValue, setValue)
        if type(category) ~= "table" or type(variable) ~= "string" or type(name) ~= "string" or type(getValue) ~= "function" or type(setValue) ~= "function" then
            problem("RegisterProxySetting invalid arguments for " .. tostring(variable))
        end
        if type(defaultValue) ~= variableType then
            problem("RegisterProxySetting default type mismatch for " .. tostring(variable) .. ": " .. type(defaultValue) .. " vs " .. tostring(variableType))
        end
        if select(2, name:gsub("[^\128-\191]", "")) > 28 then
            problem("option label is cut off in the settings panel: " .. name)
        end
        checkBlizzardText(name, "option label")
        local current = getValue()
        if type(current) ~= variableType then
            problem("RegisterProxySetting getter type mismatch for " .. tostring(variable))
        end
        local setting = { variable = variable, get = getValue, set = setValue, vtype = variableType, GetVariableType = function() return variableType end }
        settingsLog.proxies[#settingsLog.proxies + 1] = setting
        return setting
    end,
    CreateCheckbox = function(category, setting, tooltip)
        settingsLog.checkboxes = settingsLog.checkboxes + 1
        checkBlizzardText(tooltip, "option tooltip")
        return {}
    end,
    CreateDropdown = function(category, setting, options, tooltip)
        settingsLog.dropdowns = settingsLog.dropdowns + 1
        local data = options()
        if type(data) ~= "table" or #data == 0 then
            problem("Settings dropdown options returned no data")
        end
        return {}
    end,
    CreateSlider = function(category, setting, options, tooltip)
        settingsLog.sliders = settingsLog.sliders + 1
        if type(options) ~= "table" then
            problem("Settings slider without options")
        end
        return {}
    end,
    CreateSliderOptions = function(minValue, maxValue, rate)
        return { minValue = minValue, maxValue = maxValue, SetLabelFormatter = function(self, labelType, formatter)
            if type(formatter) == "function" then
                local text = formatter(1)
                if type(text) ~= "string" then
                    problem("slider formatter returned non-string")
                end
            end
        end }
    end,
    CreateControlTextContainer = function()
        local data = {}
        return { Add = function(_, value, label)
            if type(label) ~= "string" then
                problem("dropdown option label non-string")
            end
            data[#data + 1] = { value = value, label = label }
        end, GetData = function() return data end }
    end,
    RegisterAddOnCategory = function(category) settingsLog.registered = true end,
    OpenToCategory = function(id)
        settingsLog.opened = id
        openCenterPanel()
        settingsPanel:Show()
    end,
})
define("CreateSettingsListSectionHeaderInitializer", function(name)
    checkBlizzardText(name, "option header")
    return { name = name }
end)
define("CreateSettingsButtonInitializer", function(name, buttonText, click) settingsLog.button = click return { name = name } end)
rawset(_G, "ChatFrameUtil", { InsertLink = function(text) state.linked = text return false end, OpenChat = function(text) state.chatOpened = text end })
rawset(_G, "SlashCmdList", {})

local undefinedReads = {}
setmetatable(_G, {
    __index = function(_, key)
        undefinedReads[key] = (undefinedReads[key] or 0) + 1
        return nil
    end,
})

local ns = {}
local function loadAddon()
    local toc = io.open(ADDON_DIR .. "/DungeonQuestCodex.toc")
    local files = {}
    for line in toc:lines() do
        line = line:gsub("\r", "")
        local iconPath = line:match("^##%s*IconTexture:%s*(.-)%s*$")
        if iconPath then
            checkAddonTexture(iconPath, "TOC IconTexture")
            if not iconPath:match("^[Ii]nterface[\\/][Aa]dd[Oo]ns[\\/]DungeonQuestCodex[\\/]") then
                problem("TOC IconTexture is not inside the addon: " .. iconPath)
            end
        end
        if line ~= "" and not line:find("^##") and not line:find("^#") then
            files[#files + 1] = (line:gsub("\\", "/"))
        end
    end
    toc:close()
    for _, file in ipairs(files) do
        local chunk, err = loadfile(ADDON_DIR .. "/" .. file)
        if not chunk then
            error("load error in " .. file .. ": " .. tostring(err))
        end
        local ok, runErr = xpcall(function() chunk("DungeonQuestCodex", ns) end, debug.traceback)
        if not ok then
            error("runtime error loading " .. file .. ":\n" .. tostring(runErr))
        end
    end
    return files
end

local eventFrames = {}
local realNew = createFrame
local function fire(event, ...)
    local args = { ... }
    local function visit(frame)
        if rawget(frame, "_events") and frame._events[event] and frame._scripts.OnEvent then
            frame._scripts.OnEvent(frame, event, unpack(args))
        end
    end
    for _, frame in ipairs(eventFrames) do
        visit(frame)
    end
end

do
    local original = createFrame
    define("CreateFrame", function(...)
        local f = original(...)
        eventFrames[#eventFrames + 1] = f
        return f
    end)
end

local errors = {}
local function guarded(label, fn)
    local ok, err = xpcall(fn, debug.traceback)
    if not ok then
        errors[#errors + 1] = label .. ":\n" .. tostring(err)
    end
    return ok
end

local files = loadAddon()
print("loaded " .. #files .. " files")
local shippedLocales = {}
for code in pairs(ns.Locales) do
    shippedLocales[code] = true
end

local function runScript(frame, script, ...)
    local fn = frame._scripts[script]
    if fn then
        fn(frame, ...)
        return true
    end
    return false
end

local function walk(frame, fn, seen)
    seen = seen or {}
    if seen[frame] then
        return
    end
    seen[frame] = true
    fn(frame)
    for _, kid in ipairs(frame._kids) do
        walk(kid, fn, seen)
    end
end

local function exerciseWidgets(root)
    walk(root, function(frame)
        if frame._type ~= "Texture" and frame._type ~= "FontString" and frame._type ~= "MaskTexture" and impl.IsVisible(frame) then
            if frame._scripts.OnEnter then
                guarded("OnEnter", function()
                    frame._scripts.OnEnter(frame)
                    stats.tooltips = stats.tooltips + 1
                end)
            end
            if frame._scripts.OnLeave then
                guarded("OnLeave", function() frame._scripts.OnLeave(frame) end)
            end
        end
    end)
end

local function randomState(seed, faction, classFile, classID, raceID, level)
    math.randomseed(seed)
    state.faction, state.classFile, state.classID, state.raceID, state.level = faction, classFile, classID, raceID, level
    state.completed, state.log, state.objectives = {}, {}, {}
    for id, q in pairs(ns.Data.Quests) do
        local roll = math.random()
        if roll < 0.25 then
            state.completed[id] = true
        elseif roll < 0.32 then
            state.log[id] = "active"
            local n = math.random(1, 3)
            local list = {}
            for i = 1, n do
                local required = math.random(1, 12)
                local have = math.random(0, required)
                list[i] = { text = "Objective " .. i .. ": " .. have .. "/" .. required, type = "monster", finished = have == required, numFulfilled = have, numRequired = required }
            end
            state.objectives[id] = list
        elseif roll < 0.36 then
            state.log[id] = "ready"
            state.objectives[id] = { { text = "Thing: 5/5", type = "item", finished = true, numFulfilled = 5, numRequired = 5 } }
        elseif roll < 0.37 then
            state.log[id] = "failed"
        end
    end
end

guarded("ADDON_LOADED", function() fire("ADDON_LOADED", "SomeOtherAddon") fire("ADDON_LOADED", "DungeonQuestCodex") end)
if os.getenv("DQC_LANG") then
    ns.db.language = os.getenv("DQC_LANG")
    ns:ApplyLanguage()
    if ns.language ~= os.getenv("DQC_LANG") then
        problem("language did not switch to " .. os.getenv("DQC_LANG"))
    end
    print("language: " .. ns.language .. (os.getenv("DQC_WOWFCZ") and " with the WowfCZ font" or ""))
end
guarded("PLAYER_LOGIN", function() fire("PLAYER_LOGIN") end)
guarded("PLAYER_ENTERING_WORLD", function() fire("PLAYER_ENTERING_WORLD", true, false) runTimers() end)

if not ns.db then
    errors[#errors + 1] = "ns.db not initialised after ADDON_LOADED"
end

local scenarios = {
    { 1, "Alliance", "WARRIOR", 1, 1, 22 },
    { 2, "Horde", "SHAMAN", 7, 6, 60 },
    { 3, "Alliance", "PALADIN", 2, 3, 60 },
    { 4, "Horde", "PALADIN", 2, 96, 45 },
    { 5, "Alliance", "MAGE", 8, 95, 8 },
    { 6, "Horde", "WARLOCK", 9, 5, 60 },
}

local statusCounts = {}
for index, sc in ipairs(scenarios) do
    randomState(sc[1], sc[2], sc[3], sc[4], sc[5], sc[6])
    if index == 1 then
        state.completed, state.log, state.objectives = {}, {}, {}
    end
    guarded("scenario " .. index .. " refresh", function()
        ns:UpdatePlayer()
        ns:InvalidateStatus()
        fire("QUEST_LOG_UPDATE")
        runTimers()
    end)
    guarded("scenario " .. index .. " open", function()
        if not ns:IsOpen() then
            SlashCmdList["DUNGEONQUESTCODEX"]("")
        else
            ns:RefreshUI(false)
        end
        runTimers()
    end)
    if not ns:IsOpen() then
        errors[#errors + 1] = "window did not open in scenario " .. index
    end
    for _, d in ipairs(ns.Data.Dungeons) do
        guarded("select dungeon " .. d.key, function()
            ns:SelectDungeon(d.key)
            stats.dungeonsRendered = stats.dungeonsRendered + 1
            local summary = ns:GetSummary(d)
            if summary.done + summary.turnin + summary.active + summary.available + summary.locked ~= summary.total then
                problem("summary does not add up for " .. d.key)
            end
        end)
        local filtersBackup = {}
        for k, v in pairs(ns.db.filters) do
            filtersBackup[k] = v
            ns.db.filters[k] = true
        end
        ns:InvalidateStatus()
        guarded("show all " .. d.key, function() ns:RefreshUI(false) end)
        for _, id in ipairs(d.quests) do
            guarded("select quest " .. id .. " in " .. d.key, function()
                ns:SelectQuest(id)
                stats.questsRendered = stats.questsRendered + 1
                local status = ns:GetStatus(id)
                statusCounts[status] = (statusCounts[status] or 0) + 1
                local chain = ns:GetChain(id)
                local found = false
                for _, step in ipairs(chain) do
                    if step == id then
                        found = true
                    end
                    if not ns.Data.Quests[step] then
                        problem("chain step without data: " .. tostring(step))
                    end
                end
                if not found then
                    problem("chain does not contain its own quest " .. id)
                end
                if #chain > 40 then
                    problem("chain suspiciously long for " .. id .. ": " .. #chain)
                end
            end)
        end
        for k, v in pairs(filtersBackup) do
            ns.db.filters[k] = v
        end
        ns:InvalidateStatus()
        guarded("restore filters " .. d.key, function() ns:SelectQuest(nil) ns:RefreshUI(false) end)
    end
    if index == 2 then
        guarded("widget hover pass", function() exerciseWidgets(DungeonQuestCodexFrame) end)
    end
end

guarded("long zone names", function()
    local function newTags()
        ns:RefreshUI(false)
        local count, rows = 0, 0
        ns.DungeonList.scrollBox:ForEachFrame(function(frame)
            if frame.dungeon and frame.dungeon.new and frame.sub then
                rows = rows + 1
                if frame.sub:GetText():find(ns.L.TAG_NEW, 1, true) then
                    count = count + 1
                end
            end
        end)
        return count, rows
    end
    state.truncated = false
    local count, rows = newTags()
    if rows == 0 or count ~= rows then
        problem(("new tag shown on %d of %d rows with enough space"):format(count, rows))
    end
    state.truncated = true
    count, rows = newTags()
    if rows == 0 or count ~= 0 then
        problem(("new tag kept on %d of %d rows without enough space"):format(count, rows))
    end
    state.truncated = false
    ns:RefreshUI(false)
end)

guarded("language switch", function()
    local before = ns.db.language
    for _, code in ipairs({ "csCZ", "enUS", "csCZ", "enUS" }) do
        ns.db.language = code
        ns:ApplyLanguage()
        ns:RefreshUI(false)
        ns.QuestList:UpdateRows()
        exerciseWidgets(DungeonQuestCodexFrame.settings)
        exerciseWidgets(DungeonQuestCodexFrame.overview)
        for _, field in ipairs({ { "overview", "BTN_OVERVIEW" }, { "overallLabel", "OVERALL" } }) do
            local text = DungeonQuestCodexFrame[field[1]]:GetText()
            if text ~= ns.Locales[code].strings[field[2]] then
                problem(("%s shows %s after switching to %s"):format(field[1], tostring(text), code))
            end
        end
        local font = DungeonQuestCodexFrame.overallLabel._font
        local file = type(font) == "table" and font._fontFile or "?"
        if (file:find("Fonts\\FRIZQT", 1, true) == 1) == (code == "csCZ") then
            problem("wrong font " .. file .. " for " .. code)
        end
    end
    ns.db.language = before
    ns:ApplyLanguage()
    ns:RefreshUI(false)
end)

guarded("texts of the Czech addon", function()
    local ready = os.getenv("DQC_WOWFCZ") ~= nil and ns.language == "csCZ"
    ns:Open("VC", 166)
    local seen = {}
    ns.QuestList.scrollBox:ForEachFrame(function(row)
        seen[#seen + 1] = tostring(row.title:GetText())
    end)
    walk(ns.Detail.content, function(frame)
        if frame._type == "FontString" and impl.IsVisible(frame) and frame._text then
            seen[#seen + 1] = tostring(frame._text)
        end
    end)
    local all = table.concat(seen, "\n")
    local czech = all:find("Český název č. 166", 1, true) ~= nil and all:find("The Defias Brotherhood", 1, true) ~= nil
    if ready and not czech then
        problem("the Czech title or the original below it is missing")
    elseif not ready and all:find("Český název", 1, true) then
        problem("Czech titles shown although they should not be")
    end
    if ns:OriginalName(166) ~= "The Defias Brotherhood" then
        problem("the original quest name is lost")
    end
    if ready and (ns:TranslatedObjective(166) ~= "Český úkol questu č. 166" or ns:QuestName(7 * 24) ~= ns:OriginalName(7 * 24)) then
        problem("Czech objectives or the fallback after a failure do not work")
    end
    for _, text in ipairs({ "the defias brotherhood", ready and "český název č. 166" or "brotherhood", ready and "ČESKÝ NÁZEV Č. 166" or "BROTHERHOOD", ready and "cesky nazev c. 166" or "Defias" }) do
        ns.DungeonList.filterText = text
        ns.DungeonList:Refresh()
        local found = false
        for _, item in ipairs(ns.DungeonList.items) do
            found = found or (item.dungeon and item.dungeon.key == "VC")
        end
        if not found then
            problem("search does not find the Deadmines by " .. text)
        end
    end
    ns.DungeonList.filterText = ""
    ns.DungeonList:Refresh()
end)

guarded("quest parts", function()
    state.faction, state.classFile, state.classID, state.raceID, state.level = "Alliance", "SHAMAN", 7, 3, 60
    state.completed, state.log, state.objectives = {}, {}, {}
    ns:UpdatePlayer()
    ns:InvalidateStatus()
    state.sameTitle = {}
    for _, ids in pairs(ns.sameName) do
        for _, id in ipairs(ids) do
            state.sameTitle[id] = ids[1]
        end
    end
    state.sameTitle[3802] = 3802
    ns:InvalidateStatus()
    local czech = os.getenv("DQC_WOWFCZ") ~= nil and ns.language == "csCZ"
    local wanted = { [96265] = "1/3", [96266] = "2/3", [97252] = "3/3", [97269] = "1/4", [96769] = "2/4", [97272] = "3/4", [97273] = "4/4", [3801] = czech and "no" or "1/2", [3802] = czech and "no" or "2/2", [166] = "7/7", [5305] = "no", [3982] = "1/2", [4001] = "2/2" }
    for id, want in pairs(wanted) do
        local position, total = ns:QuestPart(id)
        local got = position and (position .. "/" .. total) or "no"
        if got ~= want then
            problem(("quest %d (%s) is part %s instead of %s"):format(id, ns:QuestName(id), got, want))
        end
    end
    local listed = {}
    for id in pairs(ns.questDungeons) do
        local position, total = ns:QuestPart(id)
        if position then
            listed[#listed + 1] = ns:QuestLabel(id)
        end
    end
    table.sort(listed)
    print("numbered steps: " .. #listed)
    if os.getenv("DQC_PARTS") then
        print(table.concat(listed, "\n"))
    end
    state.sameTitle = nil
    ns:InvalidateStatus()
end)

guarded("overview groups", function()
    local checked, sizes = 0, {}
    for seed = 1, 8 do
        local horde = seed % 2 == 0
        randomState(seed + 500, horde and "Horde" or "Alliance", "SHAMAN", 7, horde and 6 or 3, 36 + seed * 3)
        ns:UpdatePlayer()
        ns:InvalidateStatus()
        for _, d in ipairs(ns.Data.Dungeons) do
            local s, groups = ns:GetSummary(d), ns:OverviewGroups(d)
            local function size(name)
                local count = groups[name] and #groups[name] or 0
                sizes[name] = (sizes[name] or 0) + count
                return count
            end
            local turnin, active, pickup, inside = size("turnin"), size("active"), size("pickup"), size("inside")
            local waiting = size("locked") + size("item") + size("reputation") + size("level")
            size("repeatable")
            checked = checked + 1
            if s.turnin ~= turnin or s.active ~= active or s.available ~= pickup + inside or s.locked ~= waiting then
                problem(("overview of %s does not match its header: %d/%d turn in, %d/%d active, %d/%d+%d available, %d/%d waiting"):format(d.key, s.turnin, turnin, s.active, active, s.available, pickup, inside, s.locked, waiting))
            end
        end
    end
    for _, name in ipairs({ "turnin", "active", "pickup", "inside", "locked", "level", "repeatable" }) do
        if (sizes[name] or 0) == 0 then
            problem("overview group never filled: " .. name)
        end
    end
    state.completed, state.log, state.objectives = {}, {}, {}
    state.faction, state.raceID, state.level = "Alliance", 3, 60
    ns:UpdatePlayer()
    ns:InvalidateStatus()
    local groups = ns:OverviewGroups(ns.dungeonByKey.BRD)
    local rocknot = false
    for _, id in ipairs(groups.repeatable or {}) do
        rocknot = rocknot or id == 4295
    end
    if not rocknot then
        problem("Rocknot's Ale is not listed as repeatable")
    end
    if os.getenv("DQC_GROUPS") then
        for _, d in ipairs(ns.Data.Dungeons) do
            local g = ns:OverviewGroups(d)
            for _, name in ipairs({ "pickup", "inside", "repeatable" }) do
                for _, id in ipairs(g[name] or {}) do
                    print(d.key, name, id, ns:OriginalName(id), ns:SourceShortText(ns:Quest(id).st and ns:Quest(id).st[1]))
                end
            end
        end
    end
    local insideTotal = 0
    for _, d in ipairs(ns.Data.Dungeons) do
        for _, id in ipairs(d.quests) do
            if ns:IsPickedUpInside(ns:Quest(id), d) then
                insideTotal = insideTotal + 1
            end
        end
    end
    if insideTotal < 40 or insideTotal > 200 then
        problem("suspicious number of quests picked up inside: " .. insideTotal)
    end
    for _, d in ipairs(ns.Data.Dungeons) do
        for _, id in ipairs(d.quests) do
            for _, part in ipairs({ "st", "en" }) do
                for _, source in ipairs(ns:Quest(id)[part] or {}) do
                    if source[1] ~= 3 then
                        local name, loc = ns:Entity(source[1], source[2])
                        if not loc then
                            problem(("quest %d: %s has no known location"):format(id, tostring(name)))
                        end
                    end
                end
            end
        end
    end
    print("overview groups compared with the header: " .. checked .. ", picked up inside: " .. insideTotal)
end)

guarded("row clicks", function()
    ns:SelectDungeon("VC")
    local clicked = 0
    walk(DungeonQuestCodexFrame, function(frame)
        if frame._type == "Button" and frame._scripts.OnClick and impl.IsVisible(frame) and frame ~= DungeonQuestCodexFrame.CloseButton and clicked < 400 then
            clicked = clicked + 1
            frame._scripts.OnClick(frame, "LeftButton")
            stats.clicks = stats.clicks + 1
        end
    end)
    runTimers()
end)

guarded("pin left click", function()
    ns.db.filters.completed = true
    state.completed[166] = nil
    state.log[166] = nil
    ns:InvalidateStatus()
    ns:SelectDungeon("VC", 166)
    local pins = 0
    walk(DungeonQuestCodexFrame, function(frame)
        if frame._type == "Button" and rawget(frame, "loc") and frame._scripts.OnClick and impl.IsVisible(frame) then
            pins = pins + 1
            frame._scripts.OnClick(frame, "LeftButton")
        end
    end)
    if pins == 0 then
        problem("no visible waypoint pin on the Defias Brotherhood detail")
    end
end)

guarded("pin right click and shift", function()
    ns:SelectDungeon("VC")
    state.shift = true
    walk(DungeonQuestCodexFrame, function(frame)
        if frame._type == "Button" and rawget(frame, "loc") and frame._scripts.OnClick then
            frame._scripts.OnClick(frame, "RightButton")
        end
    end)
    state.shift = false
    if not state.mapOpened then
        problem("right-clicking a pin did not open the map")
    end
    if not state.waypoint then
        problem("clicking a pin never set a waypoint")
    end
end)

guarded("chat link", function()
    state.modified = true
    ns:LinkQuest(166)
    state.modified = false
    if not state.linked then
        problem("LinkQuest did not produce a link")
    end
end)

guarded("search", function()
    local search = ns.DungeonList.search
    search._text = "bandana"
    runScript(search, "OnTextChanged")
    local count = 0
    for _, item in ipairs(ns.DungeonList.items) do
        if item.dungeon then
            count = count + 1
        end
    end
    if count == 0 then
        problem("search for 'bandana' found no dungeon")
    end
    local function resultRow(key)
        local item, row
        for _, entry in ipairs(ns.DungeonList.items) do
            if entry.dungeon and entry.dungeon.key == key then
                item = entry
            end
        end
        ns.DungeonList.scrollBox:ForEachFrame(function(frame)
            if frame.dungeon and frame.dungeon.key == key then
                row = frame
            end
        end)
        return item, row
    end
    ns:Open("BRD")
    search._text = "the "
    runScript(search, "OnTextChanged")
    local item, row = resultRow("VC")
    if not item or not row or not item.found or #item.found < 2 then
        problem("search for 'the ' has no found quests in the Deadmines")
    else
        if not row.sub:GetText():find(ns:QuestLabel(item.found[1]), 1, true) then
            problem("found quest is not shown on the dungeon row")
        end
        if not row.badges:GetText():find("+" .. (#item.found - 1), 1, true) then
            problem("number of further found quests is not shown")
        end
        runScript(row, "OnEnter")
        runScript(row, "OnLeave")
        for step = 1, #item.found + 1 do
            runScript(row, "OnClick", "LeftButton")
            local want = item.found[(step - 1) % #item.found + 1]
            if ns.selectedDungeon ~= "VC" or ns.selectedQuest ~= want then
                problem(("click %d on a search result opened quest %s instead of %d"):format(step, tostring(ns.selectedQuest), want))
            end
        end
    end
    search._text = "blackrock depths"
    runScript(search, "OnTextChanged")
    item, row = resultRow("BRD")
    if not item or item.found then
        problem("a dungeon found by its name lists quests")
    elseif row then
        runScript(row, "OnClick", "LeftButton")
        if ns.selectedDungeon ~= "BRD" or ns.selectedQuest ~= nil then
            problem("a dungeon found by its name does not open its overview")
        end
    end
    search._text = "onyxia"
    runScript(search, "OnTextChanged")
    ns:SelectDungeon("VC")
    runScript(search, "OnEnterPressed")
    if ns.selectedDungeon == "VC" then
        problem("Enter in the search box does not open the first result")
    end
    search._text = "zzzzqqq"
    runScript(search, "OnTextChanged")
    runScript(search, "OnEnterPressed")
    if #ns.DungeonList.items ~= 0 then
        problem("nonsense search still lists dungeons")
    end
    search._text = ""
    runScript(search, "OnTextChanged")
end)

guarded("filter menu", function()
    if #menuLog == 0 then
        problem("filter dropdown menu was not built")
    end
    for _, entry in ipairs(menuLog) do
        local before = entry.isSelected()
        entry.setSelected()
        local after = entry.isSelected()
        if before == after then
            problem("filter checkbox did not toggle: " .. entry.text)
        end
        entry.setSelected()
    end
    local shown = DungeonQuestCodexFrame.filter.Text:GetText()
    if shown ~= ns.L.BTN_FILTER then
        problem("filter button says " .. tostring(shown) .. " instead of " .. ns.L.BTN_FILTER)
    end
end)

guarded("events", function()
    fire("QUEST_ACCEPTED", 166)
    fire("QUEST_TURNED_IN", 166, 100, 0)
    fire("QUEST_REMOVED", 166, false)
    fire("PLAYER_LEVEL_UP", 23)
    runTimers()
    if ns:GetStatus(166) ~= ns.STATUS.DONE then
        problem("QUEST_TURNED_IN did not mark the quest done for the session")
    end
end)

guarded("instance announce", function()
    state.instance = { kind = "party", map = 36 }
    local before = #chatLog
    fire("PLAYER_ENTERING_WORLD", false, false)
    fire("ZONE_CHANGED_NEW_AREA")
    runTimers()
    if #chatLog == before then
        problem("no announcement when entering Deadmines")
    end
    local s = ns:GetSummary(ns.dungeonByKey.VC)
    if not chatLog[#chatLog]:find(ns.L.ANNOUNCE_DONE:format(s.done, s.total), 1, true) then
        problem("the entry summary counts other quests than the window: " .. chatLog[#chatLog])
    end
    ns:Toggle()
    ns:Toggle()
    if ns.selectedDungeon ~= "VC" then
        problem("window did not auto-select the current dungeon, got " .. tostring(ns.selectedDungeon))
    end
    state.instance = { kind = "party", map = 189 }
    fire("ZONE_CHANGED_NEW_AREA")
    runTimers()
    state.instance = nil
    fire("ZONE_CHANGED_NEW_AREA")
    runTimers()
end)

guarded("slash commands", function()
    local run = SlashCmdList["DUNGEONQUESTCODEX"]
    run("help")
    run("minimap")
    run("minimap")
    run("reset")
    run("options")
    run("scholo")
    if ns.selectedDungeon ~= "SCHOLO" then
        problem("/dqc scholo did not open Scholomance")
    end
    run("dire maul")
    run("definitely not a dungeon")
    run("")
    run("")
end)

guarded("options", function()
    if not settingsLog.registered then
        problem("options category not registered")
    end
    for _, setting in ipairs(settingsLog.proxies) do
        local value = setting.get()
        if setting.vtype == "boolean" then
            setting.set(not value)
            if setting.get() == value then
                problem("option did not change: " .. setting.variable)
            end
            setting.set(value)
        elseif setting.vtype == "number" then
            setting.set(1.1)
            setting.set(value)
        elseif setting.vtype == "string" then
            setting.set("enUS")
            local before = #chatLog
            setting.set("auto")
            if #chatLog ~= before then
                problem("the language message appears although the language stayed the same")
            end
            setting.set("csCZ")
            if #chatLog ~= before + 1 then
                problem("no message after a real language change")
            end
            setting.set("enUS")
            setting.set(value)
        end
    end
    if settingsLog.button then
        settingsLog.button()
    end
    ns:OpenOptions()
    if settingsLog.opened ~= 4242 then
        problem("OpenOptions did not open the category")
    end
end)

guarded("minimap and compartment", function()
    local button = rawget(_G, "DungeonQuestCodexMinimapButton")
    if not button then
        problem("minimap button was not created")
        return
    end
    runScript(button, "OnEnter")
    runScript(button, "OnLeave")
    runScript(button, "OnClick", "LeftButton")
    runScript(button, "OnClick", "LeftButton")
    runScript(button, "OnClick", "RightButton")
    runScript(button, "OnDragStart")
    runScript(button, "OnUpdate", 0.1)
    runScript(button, "OnDragStop")
    DungeonQuestCodex_OnAddonCompartmentClick("DungeonQuestCodex", "LeftButton")
    DungeonQuestCodex_OnAddonCompartmentEnter("DungeonQuestCodex", button)
    DungeonQuestCodex_OnAddonCompartmentLeave("DungeonQuestCodex", button)
    DungeonQuestCodex_OnAddonCompartmentClick("DungeonQuestCodex", "RightButton")
    DungeonQuestCodex_Toggle()
end)

guarded("localized client", function()
    state.locale = "deDE"
    state.titles = { [166] = "Die Bruderschaft der Defias" }
    ns:RegisterLocale("deDE", "Deutsch", { TITLE = "Dungeonquests" })
    ns.db.language = "auto"
    ns:ApplyLanguage()
    if ns.L.TITLE ~= "Dungeonquests" then
        problem("locale switch did not apply")
    end
    if ns.L.STATUS_DONE ~= "Completed" then
        problem("missing locale key does not fall back to English")
    end
    if ns:QuestName(166) ~= "Die Bruderschaft der Defias" then
        problem("client quest title not used on a localized client")
    end
    ns:Open("VC")
    ns:SelectQuest(166)
    state.locale = "enUS"
    state.titles = nil
    ns.db.language = "auto"
    ns:ApplyLanguage()
    ns:RefreshUI(false)
end)

local L = ns.L
local missingKeys = {}
do
    local strings = ns.Locales.enUS.strings
    for _, file in ipairs(files) do
        local handle = io.open(ADDON_DIR .. "/" .. file)
        local text = handle:read("*a")
        handle:close()
        if not file:find("Locales/") and not file:find("Data/") then
            for key in text:gmatch("L%.([A-Z][A-Z0-9_]+)") do
                if strings[key] == nil then
                    missingKeys[key] = file
                end
            end
            for key in text:gmatch('L%["([A-Z][A-Z0-9_]+)"%]') do
                if strings[key] == nil then
                    missingKeys[key] = file
                end
            end
            for key in text:gmatch('"([A-Z][A-Z0-9]+_[A-Z0-9_]+)"') do
                if (key:find("^FILTER_") or key:find("^STATUS_") or key:find("^GROUP_") or key:find("^SKILL_%d")) and strings[key] == nil then
                    missingKeys[key] = file
                end
            end
        end
    end
    local usedAnywhere = {}
    for _, file in ipairs(files) do
        if not file:find("Locales/") then
            local handle = io.open(ADDON_DIR .. "/" .. file)
            local text = handle:read("*a")
            handle:close()
            for key in text:gmatch("[A-Z][A-Z0-9]+_?[A-Z0-9_]*") do
                usedAnywhere[key] = true
            end
        end
    end
    local unused = {}
    for key in pairs(strings) do
        if not usedAnywhere[key] and not key:find("^SKILL_") and not key:find("^STANDING_") then
            unused[#unused + 1] = key
        end
    end
    table.sort(unused)
    if #unused > 0 then
        print("locale keys never referenced: " .. table.concat(unused, ", "))
    end
end

do
    local Detail = ns.Detail
    local dungeon = ns.dungeonByKey and ns.dungeonByKey["VC"]
    local ok, err = pcall(function()
        ns:Open("VC")
        if not dungeon or not Detail.content or not Detail.holder:IsVisible() then
            problem("resize regression test could not open the window")
            return
        end
        local function shownWidgets()
            local count = 0
            for _, kid in ipairs(Detail.content._kids) do
                if rawget(kid, "_shown") then
                    count = count + 1
                end
            end
            return count
        end
        Detail:RenderDungeon(dungeon, true)
        local clean = shownWidgets()
        local holder = Detail.holder
        local realGetWidth = holder.GetWidth
        local fired = false
        rawset(holder, "GetWidth", function(self)
            if not fired then
                fired = true
                local handler = self._scripts.OnSizeChanged
                if handler then
                    handler(self, 330, 400)
                end
            end
            return realGetWidth(self)
        end)
        Detail:RenderDungeon(dungeon, true)
        rawset(holder, "GetWidth", nil)
        local after = shownWidgets()
        if not fired then
            problem("resize regression test did not fire the size handler")
        end
        if clean == 0 then
            problem("resize regression test rendered nothing")
        end
        if after ~= clean then
            problem(("detail drawn twice when the size handler fires during a render: %d widgets instead of %d"):format(after, clean))
        end
        print(("resize-during-render test: %d widgets before, %d after"):format(clean, after))
    end)
    if not ok then
        problem("resize regression test error: " .. tostring(err))
    end
end

do
    local function expect(open, label)
        runTimers()
        if (ns:IsOpen() and true or false) ~= open then
            problem("options return test: window should be " .. (open and "open" or "closed") .. " " .. label)
        end
    end
    local ok, err = pcall(function()
        state.combat = false
        state.instance = nil
        settingsPanel:Hide()
        runTimers()
        local quest = ns.dungeonByKey["VC"].quests[1]
        ns:Open("VC", quest)
        ns:OpenOptions()
        expect(false, "while the settings are shown")
        settingsPanel:Hide()
        openCenterPanel()
        gameMenu:Show()
        expect(true, "after the Close button")
        if gameMenu:IsShown() then
            problem("options return test: the game menu stays in front of the window")
        end
        if ns.selectedDungeon ~= "VC" or ns.selectedQuest ~= quest then
            problem("options return test: selection was lost")
        end
        ns:OpenOptions()
        settingsPanel:Hide()
        expect(true, "after Escape closes the settings")
        openCenterPanel()
        expect(false, "after another panel opens from the game menu")
        ns:Open("VC", quest)
        ns:OpenOptions()
        state.combat = true
        settingsPanel:Hide()
        expect(false, "when the settings close in combat")
        state.combat = false
        ns:OpenOptions()
        settingsPanel:Hide()
        gameMenu:Show()
        expect(false, "when it was closed before the settings opened")
        if not gameMenu:IsShown() then
            problem("options return test: the game menu was closed although the window was not open before")
        end
        gameMenu:Hide()

        local other = ns.dungeonByKey["BRD"].quests[1]
        ns:Open("BRD", other)
        ns:Toggle()
        state.instance = { kind = "party", map = 36 }
        ns:Open()
        if ns.selectedDungeon ~= "VC" then
            problem("instance open test: window did not open on the current dungeon")
        end
        if ns.selectedQuest ~= nil then
            problem("instance open test: a quest of another dungeon stayed selected")
        end
        state.instance = nil
        ns:Toggle()
        print("options return and instance open tests finished")
    end)
    if not ok then
        problem("options return test error: " .. tostring(err))
    end
end

do
    local ok, err = pcall(function()
        state.instance, state.combat = nil, false
        state.faction, state.classFile, state.classID, state.raceID, state.level = "Alliance", "SHAMAN", 7, 3, 60
        state.completed, state.log, state.objectives, state.items, state.skills = {}, {}, {}, {}, {}
        ns:UpdatePlayer()
        local function status(id)
            ns:InvalidateStatus()
            return ns:GetStatus(id)
        end
        local function want(id, expected, reason, label)
            local got, why = status(id)
            if got ~= expected or why ~= reason then
                problem(("requirement test %s: quest %d has status %s (%s)"):format(label, id, tostring(got), tostring(why)))
            end
        end
        local S = ns.STATUS
        want(98969, S.LOCKED, "item", "token missing")
        state.items[279033] = 1
        want(98969, S.AVAILABLE, nil, "token in the bags")
        want(98970, S.UNAVAILABLE, "class", "token of another class")
        want(5305, S.UNAVAILABLE, "skill", "no blacksmithing")
        state.skills[164] = 200
        want(5305, S.UNAVAILABLE, "skill", "blacksmithing too low")
        state.skills[164] = 300
        want(5305, S.AVAILABLE, nil, "blacksmithing learned")
        want(92066, S.LOCKED, "reputation", "faction not met yet")
        state.reputation = { [576] = -3500 }
        want(92066, S.LOCKED, "reputation", "below Neutral")
        for _, id in ipairs({ 92066, 92070 }) do
            ns:Open("BMH", id)
        end
        ns:SelectQuest(nil)
        if not ns:OverviewGroups(ns.dungeonByKey["BMH"]).reputation then
            problem("requirement test: the overview has no group for missing reputation")
        end
        state.reputation[576] = 0
        want(92066, S.AVAILABLE, nil, "Neutral reached")
        state.completed[96265] = true
        state.reputation[2819] = 8999
        want(96266, S.LOCKED, "reputation", "just below Honored")
        state.reputation[2819] = 9000
        want(96266, S.AVAILABLE, nil, "Honored reached")
        state.completed[96265] = nil
        state.level = 40
        ns:UpdatePlayer()
        want(98969, S.LEVEL, 60, "token but low level")
        state.level = 60
        ns:UpdatePlayer()
        for _, key in ipairs({ "UBRS", "BD", "HS", "STRATM" }) do
            state.items = {}
            ns:Open(key)
            for _, id in ipairs(ns.dungeonByKey[key].quests) do
                ns:SelectQuest(id)
            end
        end
        print("item, profession and reputation requirement tests finished")
    end)
    if not ok then
        problem("requirement test error: " .. tostring(err))
    end
end

do
    local base = ns.Locales.enUS.strings
    for code, locale in pairs(ns.Locales) do
        if code ~= "enUS" and shippedLocales[code] then
            local missing, extra = {}, {}
            for key, text in pairs(base) do
                local other = locale.strings[key]
                if other == nil then
                    missing[#missing + 1] = key
                else
                    local function shape(value)
                        local out = {}
                        for spec in value:gsub("%%%%", ""):gmatch("%%[%d%.]*%a") do
                            out[#out + 1] = spec
                        end
                        return table.concat(out, " ")
                    end
                    if shape(text) ~= shape(other) then
                        problem(code .. " placeholder mismatch in " .. key .. ": " .. other)
                    end
                end
            end
            for key in pairs(locale.strings) do
                if base[key] == nil then
                    extra[#extra + 1] = key
                end
            end
            table.sort(missing)
            table.sort(extra)
            if #missing > 0 then
                problem(code .. " lacks texts: " .. table.concat(missing, ", "))
            end
            if #extra > 0 then
                problem(code .. " has unknown texts: " .. table.concat(extra, ", "))
            end
            local notes, english = ns.NotesByLocale[code], ns.NotesByLocale.enUS
            if notes then
                local lost, total = 0, 0
                for _, part in ipairs({ "quests", "dungeons" }) do
                    for key in pairs(english[part]) do
                        total = total + 1
                        if notes[part][key] == nil then
                            lost = lost + 1
                        end
                    end
                    for key in pairs(notes[part]) do
                        if english[part][key] == nil then
                            problem(code .. " note without an English original: " .. tostring(key))
                        end
                    end
                end
                print(("%s notes: %d of %d translated"):format(code, total - lost, total))
                if lost > 0 then
                    problem(code .. " misses " .. lost .. " notes")
                end
            end
        end
    end
end

do
    local frame = rawget(_G, "DungeonQuestCodexFrame")
    local button = rawget(_G, "DungeonQuestCodexMinimapButton")
    local expectMedia = not os.getenv("DQC_NO_MEDIA")
    if not frame or not button or not button.icon then
        problem("logo test: window or minimap button missing")
    else
        local portrait = rawget(frame, "_portraitTexture")
        local small = button.icon._texture
        if expectMedia then
            if type(portrait) ~= "string" or not portrait:find("Icon128", 1, true) then
                problem("logo test: window portrait does not use the addon logo")
            end
            if type(small) ~= "string" or not small:find("Icon64", 1, true) then
                problem("logo test: minimap button does not use the addon logo")
            end
        else
            if portrait ~= nil then
                problem("logo test: portrait set to a file the client has not indexed")
            end
            if type(small) == "string" and small:find("AddOns", 1, true) then
                problem("logo test: minimap icon set to a file the client has not indexed")
            end
        end
        print("logo test: portrait=" .. tostring(portrait) .. " minimap=" .. tostring(small))
    end
end

print(("frames=%d textures=%d fontstrings=%d atlasSets=%d rows=%d questRenders=%d dungeonRenders=%d clicks=%d tooltips=%d"):format(
    stats.frames, stats.textures, stats.fontstrings, stats.atlasSets, stats.rowsInitialized, stats.questsRendered, stats.dungeonsRendered, stats.clicks, stats.tooltips))
local parts = {}
for status, count in pairs(statusCounts) do
    parts[#parts + 1] = status .. "=" .. count
end
table.sort(parts)
print("status distribution: " .. table.concat(parts, " "))
print("settings: checkboxes=" .. settingsLog.checkboxes .. " dropdowns=" .. settingsLog.dropdowns .. " sliders=" .. settingsLog.sliders)
print("chat lines: " .. #chatLog)
for i = 1, math.min(#chatLog, 14) do
    print("   " .. chatLog[i])
end

local undefinedList = {}
for key, count in pairs(undefinedReads) do
    if not defined[key] then
        undefinedList[#undefinedList + 1] = key .. (api.globals[key] and " (exists in client)" or " (NOT in client function list)") .. " x" .. count
    end
end
table.sort(undefinedList)
print("undefined globals read by the addon: " .. #undefinedList)
for _, line in ipairs(undefinedList) do
    print("   " .. line)
end

local atlasFallbacks = {}
for name in pairs(unknownAtlasRequests) do
    atlasFallbacks[#atlasFallbacks + 1] = name
end
table.sort(atlasFallbacks)
print("atlas names requested but not in the client: " .. (#atlasFallbacks > 0 and table.concat(atlasFallbacks, ", ") or "none"))

local keyList = {}
for key, file in pairs(missingKeys) do
    keyList[#keyList + 1] = key .. " (" .. file .. ")"
end
table.sort(keyList)
print("missing locale keys: " .. (#keyList > 0 and table.concat(keyList, ", ") or "none"))

print("problems: " .. #problemOrder)
for _, message in ipairs(problemOrder) do
    print("   [" .. problems[message] .. "x] " .. message)
end
print("errors: " .. #errors)
for i = 1, math.min(#errors, 12) do
    print("---- error " .. i .. " ----")
    print(errors[i])
end
if #errors > 0 or #problemOrder > 0 or #keyList > 0 then
    os.exit(1)
end
