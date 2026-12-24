local _, ns = ...

local L = ns.L

local category

local function varType(name, fallback)
    if Settings and Settings.VarType and Settings.VarType[name] then
        return Settings.VarType[name]
    end
    return fallback
end

local function addCheckbox(key, label, tooltip, getter, setter)
    local setting = Settings.RegisterProxySetting(category, "DQC_" .. key, varType("Boolean", "boolean"), label, getter(ns.defaults), function()
        return getter(ns.db) and true or false
    end, function(value)
        setter(value and true or false)
    end)
    Settings.CreateCheckbox(category, setting, tooltip)
end

local function build()
    local layout
    category, layout = Settings.RegisterVerticalLayoutCategory(ns.TITLE)

    if CreateSettingsListSectionHeaderInitializer and layout and layout.AddInitializer then
        layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(L.OPT_GENERAL))
    end

    addCheckbox("minimap", L.OPT_MINIMAP, L.OPT_MINIMAP_TIP, function(db)
        return not db.minimap.hide
    end, function(value)
        ns.db.minimap.hide = not value
        ns:UpdateMinimapButton()
    end)

    addCheckbox("announce", L.OPT_ANNOUNCE, L.OPT_ANNOUNCE_TIP, function(db)
        return db.announce
    end, function(value)
        ns.db.announce = value
    end)

    addCheckbox("autoSelect", L.OPT_AUTOSELECT, L.OPT_AUTOSELECT_TIP, function(db)
        return db.autoSelect
    end, function(value)
        ns.db.autoSelect = value
    end)

    local languageSetting = Settings.RegisterProxySetting(category, "DQC_language", varType("String", "string"), L.OPT_LANGUAGE, "auto", function()
        return ns.db.language or "auto"
    end, function(value)
        local before = ns.language
        ns.db.language = value
        ns:ApplyLanguage()
        if ns.language ~= before then
            ns:Print(L.OPT_LANGUAGE_CHANGED)
            ns:RefreshUI(false)
        end
    end)
    Settings.CreateDropdown(category, languageSetting, function()
        local container = Settings.CreateControlTextContainer()
        container:Add("auto", L.OPT_LANGUAGE_AUTO)
        for _, code in ipairs(ns.LocaleOrder) do
            container:Add(code, ns.Locales[code].name)
        end
        return container:GetData()
    end, L.OPT_LANGUAGE_TIP)

    local scaleSetting = Settings.RegisterProxySetting(category, "DQC_scale", varType("Number", "number"), L.OPT_SCALE, 1, function()
        return ns.db.window.scale or 1
    end, function(value)
        ns.db.window.scale = value
        ns:ApplyWindowScale()
    end)
    local sliderOptions = Settings.CreateSliderOptions(0.7, 1.3, 0.05)
    if sliderOptions.SetLabelFormatter and MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label then
        sliderOptions:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(value)
            return ("%d%%"):format(math.floor(value * 100 + 0.5))
        end)
    end
    Settings.CreateSlider(category, scaleSetting, sliderOptions, L.OPT_SCALE_TIP)

    if CreateSettingsListSectionHeaderInitializer and layout and layout.AddInitializer then
        layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(L.OPT_FILTERS))
    end

    local filters = {
        { "completed", L.FILTER_COMPLETED, L.OPT_FILTER_COMPLETED_TIP },
        { "unavailable", L.FILTER_UNAVAILABLE, L.OPT_FILTER_UNAVAILABLE_TIP },
        { "otherClass", L.FILTER_OTHER_CLASS, L.OPT_FILTER_CLASS_TIP },
        { "otherFaction", L.FILTER_OTHER_FACTION, L.OPT_FILTER_FACTION_TIP },
    }
    for _, entry in ipairs(filters) do
        local key = entry[1]
        addCheckbox("filter_" .. key, entry[2], entry[3], function(db)
            return db.filters[key]
        end, function(value)
            ns.db.filters[key] = value
            ns:RefreshUI(true)
        end)
    end

    if CreateSettingsButtonInitializer and layout and layout.AddInitializer then
        layout:AddInitializer(CreateSettingsButtonInitializer(L.OPT_RESET, L.OPT_RESET_BUTTON, function()
            ns:ResetWindow()
        end, L.OPT_RESET_TIP, true))
    end

    Settings.RegisterAddOnCategory(category)
end

local returnToWindow = false
local panelHooked = false

local function restoreWindow()
    if not returnToWindow or SettingsPanel:IsShown() then
        return
    end
    returnToWindow = false
    if InCombatLockdown and InCombatLockdown() then
        return
    end
    if GameMenuFrame and GameMenuFrame:IsShown() and HideUIPanel then
        HideUIPanel(GameMenuFrame)
    end
    if not ns:IsOpen() then
        ns:Open(ns.selectedDungeon, ns.selectedQuest)
    end
end

local function hookPanel()
    if panelHooked or not SettingsPanel or not SettingsPanel.HookScript then
        return
    end
    panelHooked = true
    SettingsPanel:HookScript("OnHide", function()
        if returnToWindow and C_Timer and C_Timer.After then
            C_Timer.After(0, restoreWindow)
        end
    end)
end

function ns:OpenOptions()
    if not category then
        ns:Print(L.OPT_UNAVAILABLE)
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        ns:Print(L.OPT_COMBAT)
        return
    end
    local id = category.GetID and category:GetID() or category.ID
    if Settings and Settings.OpenToCategory and id then
        returnToWindow = returnToWindow or ns:IsOpen()
        hookPanel()
        pcall(Settings.OpenToCategory, id)
    end
end

ns:Listen("LOGIN", function()
    if not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterProxySetting) then
        return
    end
    local ok = pcall(build)
    if not ok then
        category = nil
    end
end)
