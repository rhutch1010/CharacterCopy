local _, ns = ...
local L = ns.L

local Options = {}
ns.Options = Options

function Options:Init()
    if self.initialized then
        return
    end
    self.initialized = true

    if not (Settings
        and Settings.RegisterVerticalLayoutCategory
        and Settings.RegisterAddOnSetting
        and Settings.CreateCheckbox
        and Settings.RegisterAddOnCategory
        and Settings.VarType) then
        ns.Print(L.OPTIONS_UNAVAILABLE)
        return
    end

    local db = ns.db
    local category = Settings.RegisterVerticalLayoutCategory(L.OPTIONS_CATEGORY_NAME)
    self.category = category
    self.settings = {}

    -- 1. Default Export Scope (Dropdown)
    if Settings.CreateDropdown and Settings.CreateControlTextContainer then
        local scopeSetting = Settings.RegisterAddOnSetting(
            category,
            "GearCopy_EXPORT_SCOPE",
            "exportScope",
            db,
            Settings.VarType.String,
            L.OPTIONS_SCOPE_NAME,
            ns.DEFAULTS.exportScope
        )
        local function GetScopeOptions()
            local container = Settings.CreateControlTextContainer()
            container:Add("full", L.OPTIONS_SCOPE_FULL)
            container:Add("gear", L.OPTIONS_SCOPE_GEAR)
            return container:GetData()
        end
        Settings.CreateDropdown(category, scopeSetting, GetScopeOptions, L.OPTIONS_SCOPE_TOOLTIP)
        if scopeSetting and scopeSetting.SetValueChangedCallback then
            scopeSetting:SetValueChangedCallback(function(_, value)
                if ns.CopyFrame then
                    ns.CopyFrame.currentScope = value
                end
                ns.ApplySettingChange("exportScope")
            end)
        end
        self.settings.exportScope = scopeSetting

        -- 2. Default Export Format (Dropdown)
        local formatSetting = Settings.RegisterAddOnSetting(
            category,
            "GearCopy_FORMAT",
            "format",
            db,
            Settings.VarType.String,
            L.OPTIONS_FORMAT_NAME,
            ns.DEFAULTS.format
        )
        local function GetFormatOptions()
            local container = Settings.CreateControlTextContainer()
            container:Add("markdown", L.OPTIONS_FORMAT_MARKDOWN)
            container:Add("compact", L.OPTIONS_FORMAT_COMPACT)
            container:Add("json", L.OPTIONS_FORMAT_JSON)
            return container:GetData()
        end
        Settings.CreateDropdown(category, formatSetting, GetFormatOptions, L.OPTIONS_FORMAT_TOOLTIP)
        if formatSetting and formatSetting.SetValueChangedCallback then
            formatSetting:SetValueChangedCallback(function(_, value)
                if ns.CopyFrame then
                    ns.CopyFrame.currentFormat = value
                end
                ns.ApplySettingChange("format")
            end)
        end
        self.settings.format = formatSetting
    end

    -- Helper for boolean checkboxes bound directly to GearCopyDB
    local function AddCheckbox(variable, key, label, tooltip)
        local setting = Settings.RegisterAddOnSetting(
            category,
            variable,
            key,
            db,
            Settings.VarType.Boolean,
            label,
            ns.DEFAULTS[key]
        )
        Settings.CreateCheckbox(category, setting, tooltip)
        if setting and setting.SetValueChangedCallback then
            setting:SetValueChangedCallback(function()
                ns.ApplySettingChange(key)
            end)
        end
        self.settings[key] = setting
    end

    AddCheckbox("GearCopy_INCLUDE_SUMMARY", "includeCharacterSummary", L.OPTIONS_SUMMARY_NAME, L.OPTIONS_SUMMARY_TOOLTIP)
    AddCheckbox("GearCopy_INCLUDE_TALENTS", "includeTalents", L.OPTIONS_TALENTS_NAME, L.OPTIONS_TALENTS_TOOLTIP)
    AddCheckbox("GearCopy_INCLUDE_ACTIVE_QUESTS", "includeActiveQuests", L.OPTIONS_ACTIVE_QUESTS_NAME, L.OPTIONS_ACTIVE_QUESTS_TOOLTIP)
    AddCheckbox("GearCopy_INCLUDE_AVAILABLE_QUESTS", "includeAvailableQuests", L.OPTIONS_AVAILABLE_QUESTS_NAME, L.OPTIONS_AVAILABLE_QUESTS_TOOLTIP)
    AddCheckbox("GearCopy_INCLUDE_COMPLETED_QUESTS", "includeCompletedQuests", L.OPTIONS_COMPLETED_QUESTS_NAME, L.OPTIONS_COMPLETED_QUESTS_TOOLTIP)
    AddCheckbox("GearCopy_INCLUDE_PROFESSIONS", "includeProfessions", L.OPTIONS_PROFESSIONS_NAME, L.OPTIONS_PROFESSIONS_TOOLTIP)
    AddCheckbox("GearCopy_INCLUDE_REPUTATIONS", "includeReputations", L.OPTIONS_REPUTATIONS_NAME, L.OPTIONS_REPUTATIONS_TOOLTIP)
    AddCheckbox("GearCopy_INCLUDE_CURRENCIES", "includeCurrenciesAndLockouts", L.OPTIONS_CURRENCIES_NAME, L.OPTIONS_CURRENCIES_TOOLTIP)
    AddCheckbox("GearCopy_INCLUDE_TOOLTIPS", "includeTooltipDetails", L.OPTIONS_TOOLTIPS_NAME, L.OPTIONS_TOOLTIPS_TOOLTIP)
    AddCheckbox("GearCopy_INCLUDE_ITEM_IDS", "includeItemIDs", L.OPTIONS_ITEM_IDS_NAME, L.OPTIONS_ITEM_IDS_TOOLTIP)
    AddCheckbox("GearCopy_INCLUDE_EMPTY_SLOTS", "includeEmptySlots", L.OPTIONS_EMPTY_SLOTS_NAME, L.OPTIONS_EMPTY_SLOTS_TOOLTIP)
    AddCheckbox("GearCopy_INCLUDE_COSMETICS", "includeCosmeticSlots", L.OPTIONS_COSMETICS_NAME, L.OPTIONS_COSMETICS_TOOLTIP)
    AddCheckbox("GearCopy_AUTOCLOSE_ON_COPY", "autoCloseOnCopy", L.OPTIONS_AUTOCLOSE_NAME, L.OPTIONS_AUTOCLOSE_TOOLTIP)
    AddCheckbox("GearCopy_MINIMAP_SHOW", "minimapShow", L.OPTIONS_MINIMAP_NAME, L.OPTIONS_MINIMAP_TOOLTIP)

    Settings.RegisterAddOnCategory(category)
end

function Options:SyncScope(scope)
    if self.settings and self.settings.exportScope and self.settings.exportScope.SetValue then
        if self.settings.exportScope:GetValue() ~= scope then
            self.settings.exportScope:SetValue(scope)
        end
    end
end

function Options:SyncFormat(fmt)
    if self.settings and self.settings.format and self.settings.format.SetValue then
        if self.settings.format:GetValue() ~= fmt then
            self.settings.format:SetValue(fmt)
        end
    end
end

function Options:SyncMinimapShow(shown)
    if self.settings and self.settings.minimapShow and self.settings.minimapShow.SetValue then
        if self.settings.minimapShow:GetValue() ~= shown then
            self.settings.minimapShow:SetValue(shown)
        end
    end
end

function Options:Open()
    if InCombatLockdown and InCombatLockdown() then
        ns.Print(L.OPTIONS_CANNOT_OPEN_IN_COMBAT)
        return
    end
    if self.category and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(self.category:GetID())
    else
        ns.Print(L.OPTIONS_UNAVAILABLE)
    end
end
