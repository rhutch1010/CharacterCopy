local addonName, ns = ...
local L = ns.L

ns.ADDON_NAME = addonName
ns.VERSION = "2.0.0"
ns.SCHEMA_VERSION = 2

ns.VALID_FORMATS = {
    markdown = true,
    compact = true,
    json = true,
}

ns.VALID_SCOPES = {
    full = true,
    gear = true,
}

ns.DEFAULTS = {
    schemaVersion = ns.SCHEMA_VERSION,
    format = "markdown",
    exportScope = "full",
    includeCharacterSummary = true,
    includeTooltipDetails = true,
    includeItemIDs = false,
    includeEmptySlots = false,
    includeCosmeticSlots = false,
    includeTalents = true,
    includeActiveQuests = true,
    includeAvailableQuests = true,
    includeCompletedQuests = true,
    includeProfessions = true,
    includeReputations = true,
    includeCurrenciesAndLockouts = true,
    autoCloseOnCopy = false,
    minimapShow = true,
    minimapAngle = 220,
}

local BOOLEAN_KEYS = {
    "includeCharacterSummary",
    "includeTooltipDetails",
    "includeItemIDs",
    "includeEmptySlots",
    "includeCosmeticSlots",
    "includeTalents",
    "includeActiveQuests",
    "includeAvailableQuests",
    "includeCompletedQuests",
    "includeProfessions",
    "includeReputations",
    "includeCurrenciesAndLockouts",
    "autoCloseOnCopy",
    "minimapShow",
}

-- Secret-value access guards for WoW Forever (1.60.1).
-- Never compare, format, or serialize opaque/secret values.
function ns.IsReadableValue(value)
    if value == nil then
        return false
    end
    if canaccessvalue and not canaccessvalue(value) then
        return false
    end
    if issecretvalue and issecretvalue(value) then
        return false
    end
    return true
end

function ns.IsReadableTable(tbl)
    if type(tbl) ~= "table" then
        return false
    end
    if canaccesstable and not canaccesstable(tbl) then
        return false
    end
    if issecretvalue and issecretvalue(tbl) then
        return false
    end
    return true
end

function ns.CleanWoWText(text)
    if not ns.IsReadableValue(text) or type(text) ~= "string" then
        return ""
    end
    local s = text
    -- Strip texture and atlas inline escapes
    s = s:gsub("|T.-|t", "")
    s = s:gsub("|A.-|a", "")
    -- Unwrap hyperlinks |H...|h[Text]|h -> [Text]
    s = s:gsub("|H.-|h(.-)|h", "%1")
    -- Strip color codes |cAARRGGBB and |cnNAME: ... |r
    s = s:gsub("|c%x%x%x%x%x%x%x%x", "")
    s = s:gsub("|cn[^:]+:", "")
    s = s:gsub("|r", "")
    -- Collapse repeated spaces and trim
    s = s:gsub("%s+", " ")
    s = s:match("^%s*(.-)%s*$") or ""
    return s
end

function ns.Print(msg)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage("|cff4fd1c5[GearCopy]|r " .. tostring(msg))
    else
        print("[GearCopy] " .. tostring(msg))
    end
end

local function InitDatabase()
    if type(GearCopyDB) ~= "table" then
        GearCopyDB = {}
    end

    local db = GearCopyDB
    local version = type(db.schemaVersion) == "number" and db.schemaVersion or 0

    if version < ns.SCHEMA_VERSION then
        for k, v in pairs(ns.DEFAULTS) do
            if db[k] == nil then
                db[k] = v
            end
        end
    end

    -- Validate stored types/ranges without overwriting intentional false values
    if type(db.format) ~= "string" or not ns.VALID_FORMATS[db.format] then
        db.format = ns.DEFAULTS.format
    end
    if type(db.exportScope) ~= "string" or not ns.VALID_SCOPES[db.exportScope] then
        db.exportScope = ns.DEFAULTS.exportScope
    end
    for i = 1, #BOOLEAN_KEYS do
        local key = BOOLEAN_KEYS[i]
        if type(db[key]) ~= "boolean" then
            db[key] = ns.DEFAULTS[key]
        end
    end
    if type(db.minimapAngle) ~= "number" then
        db.minimapAngle = ns.DEFAULTS.minimapAngle
    end

    db.schemaVersion = ns.SCHEMA_VERSION
    ns.db = db
end

function ns.CollectExportData(opts, scopeOverride)
    opts = opts or ns.db or ns.DEFAULTS
    local scope = (scopeOverride and ns.VALID_SCOPES[scopeOverride])
        and scopeOverride
        or (opts.exportScope and ns.VALID_SCOPES[opts.exportScope] and opts.exportScope)
        or "full"

    local data = ns.GearCollector:Collect(opts)
    data.scope = scope

    if scope == "full" then
        if ns.ProgressionCollector and ns.ProgressionCollector.Collect then
            data.progression = ns.ProgressionCollector:Collect(opts)
        end
        if opts.includeTalents ~= false and ns.TalentCollector and ns.TalentCollector.Collect then
            data.talents = ns.TalentCollector:Collect()
        end
        local wantAnyQuest = (opts.includeActiveQuests ~= false)
            or (opts.includeAvailableQuests ~= false)
            or (opts.includeCompletedQuests ~= false)
        if wantAnyQuest and ns.QuestCollector and ns.QuestCollector.Collect then
            data.quests = ns.QuestCollector:Collect(opts)
        end
    end

    return data
end

function ns.ApplySettingChange(key)
    if key == "minimapShow" or key == "minimapAngle" or key == "all" then
        if ns.MinimapButton and ns.MinimapButton.Refresh then
            ns.MinimapButton:Refresh()
        end
    end
    if ns.CopyFrame and ns.CopyFrame.IsShown and ns.CopyFrame:IsShown() then
        ns.CopyFrame:RefreshExport()
    end
end

function ns.OpenExportWindow(formatOverride, scopeOverride)
    local fmt = (formatOverride and ns.VALID_FORMATS[formatOverride]) and formatOverride or (ns.db and ns.db.format or "markdown")
    local scope = (scopeOverride and ns.VALID_SCOPES[scopeOverride]) and scopeOverride or (ns.db and ns.db.exportScope or "full")
    ns.CopyFrame:ShowWithFormat(fmt, scope)
end

function ns.OpenOptions()
    if InCombatLockdown and InCombatLockdown() then
        ns.Print(L.OPTIONS_CANNOT_OPEN_IN_COMBAT)
        return
    end
    if ns.Options and ns.Options.Open then
        ns.Options:Open()
    else
        ns.Print(L.OPTIONS_UNAVAILABLE)
    end
end

function ns.PrintDiagnostics()
    local buildVer, buildNum, buildDate, tocVer = "unknown", "unknown", "unknown", "unknown"
    if GetBuildInfo then
        local v, b, d, i = GetBuildInfo()
        buildVer = tostring(v or "unknown")
        buildNum = tostring(b or "unknown")
        buildDate = tostring(d or "unknown")
        tocVer = tostring(i or "unknown")
    end
    local gpEnabled = (C_GamePad and C_GamePad.IsEnabled and C_GamePad.IsEnabled()) and "true" or "false"
    local gpDevice = (C_GamePad and C_GamePad.GetActiveDeviceID and C_GamePad.GetActiveDeviceID()) or "none"
    local hasTooltipInfo = (C_TooltipInfo and C_TooltipInfo.GetInventoryItem) and "yes" or "no"
    local hasSmartNav = (type(SmartNavigation_MarkFrameFocusable) == "function") and "yes" or "no"
    local projectID = tostring(WOW_PROJECT_ID or "unknown")

    ns.Print(string.format("Version: %s | Client: %s (%s, %s) | Interface: %s | ProjectID: %s",
        ns.VERSION, buildVer, buildNum, buildDate, tocVer, projectID))
    ns.Print(string.format("C_TooltipInfo: %s | SmartNavigation: %s | GamePad enabled: %s (device: %s)",
        hasTooltipInfo, hasSmartNav, gpEnabled, tostring(gpDevice)))
    if ns.TalentCollector and ns.TalentCollector.GetDiagSummary then
        ns.Print("Talents: " .. ns.TalentCollector:GetDiagSummary())
    end
    if ns.QuestCollector and ns.QuestCollector.GetDiagSummary then
        ns.Print("Quests: " .. ns.QuestCollector:GetDiagSummary())
    end
    if ns.ProgressionCollector and ns.ProgressionCollector.GetDiagSummary then
        ns.Print("Progression: " .. ns.ProgressionCollector:GetDiagSummary())
    end
    if ns.CopyFrame and ns.CopyFrame.GetControllerDiag then
        ns.Print("Controller state: " .. ns.CopyFrame:GetControllerDiag())
    end
end

local function PrintSlashHelp()
    ns.Print(L.CHAT_HELP_HEADER)
    ns.Print(L.CHAT_HELP_OPEN)
    ns.Print(L.CHAT_HELP_SCOPE)
    ns.Print(L.CHAT_HELP_FORMAT)
    ns.Print(L.CHAT_HELP_OPTIONS)
    ns.Print(L.CHAT_HELP_MINIMAP)
    ns.Print(L.CHAT_HELP_DIAG)
end

SLASH_GEARCOPY1 = "/gearcopy"
SLASH_GEARCOPY2 = "/gc"
SlashCmdList.GEARCOPY = function(msg)
    local cmd = (msg or ""):lower():match("^%s*(.-)%s*$")
    if cmd == "" then
        ns.OpenExportWindow()
    elseif ns.VALID_SCOPES[cmd] then
        ns.OpenExportWindow(nil, cmd)
    elseif ns.VALID_FORMATS[cmd] then
        ns.OpenExportWindow(cmd, nil)
    elseif cmd == "options" or cmd == "config" or cmd == "settings" then
        ns.OpenOptions()
    elseif cmd == "minimap" then
        if ns.db then
            ns.db.minimapShow = not ns.db.minimapShow
            if ns.Options and ns.Options.SyncMinimapShow then
                ns.Options:SyncMinimapShow(ns.db.minimapShow)
            end
            ns.ApplySettingChange("minimapShow")
            ns.Print(ns.db.minimapShow and L.CHAT_MINIMAP_SHOWN or L.CHAT_MINIMAP_HIDDEN)
        end
    elseif cmd == "diag" or cmd == "debug" then
        ns.PrintDiagnostics()
    else
        PrintSlashHelp()
    end
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:RegisterEvent("PLAYER_ENTERING_WORLD")
loader:SetScript("OnEvent", function(self, event, arg1, arg2)
    if event == "ADDON_LOADED" then
        if arg1 ~= addonName then
            return
        end
        self:UnregisterEvent("ADDON_LOADED")
        InitDatabase()

        if ns.QuestCollector and ns.QuestCollector.Init then
            ns.QuestCollector:Init()
        end
        if ns.Options and ns.Options.Init then
            ns.Options:Init()
        end
        if ns.MinimapButton and ns.MinimapButton.Init then
            ns.MinimapButton:Init()
        end
        if ns.CopyFrame and ns.CopyFrame.Init then
            ns.CopyFrame:Init()
        end
    elseif event == "PLAYER_ENTERING_WORLD" then
        local isInitialLogin, isReloadingUi = arg1, arg2
        if isInitialLogin or isReloadingUi then
            if ns.MinimapButton and ns.MinimapButton.Refresh then
                ns.MinimapButton:Refresh()
            end
            if ns.QuestCollector and ns.QuestCollector.RequestCurrentZoneQuestLines then
                ns.QuestCollector:RequestCurrentZoneQuestLines()
            end
        end
    end
end)
