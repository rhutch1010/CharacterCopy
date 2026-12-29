local _, ns = ...
local L = ns.L

local ProgressionCollector = {}
ns.ProgressionCollector = ProgressionCollector

local STANDING_KEYS = {
    [1] = "REP_STANDING_1",
    [2] = "REP_STANDING_2",
    [3] = "REP_STANDING_3",
    [4] = "REP_STANDING_4",
    [5] = "REP_STANDING_5",
    [6] = "REP_STANDING_6",
    [7] = "REP_STANDING_7",
    [8] = "REP_STANDING_8",
}

local function SafeNumber(val)
    if ns.IsReadableValue(val) and type(val) == "number" then
        return val
    end
    return nil
end

local function SafeString(val)
    if ns.IsReadableValue(val) and type(val) == "string" and val ~= "" then
        return val
    end
    return nil
end

local function FormatMoney(copper)
    if not copper or copper < 0 then
        return nil
    end
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local cop = copper % 100
    if gold > 0 then
        return string.format("%dg %ds %dc", gold, silver, cop)
    elseif silver > 0 then
        return string.format("%ds %dc", silver, cop)
    else
        return string.format("%dc", cop)
    end
end

local function FormatDurationShort(seconds)
    if not seconds or seconds <= 0 then
        return nil
    end
    local days = math.floor(seconds / 86400)
    local hours = math.floor((seconds % 86400) / 3600)
    local mins = math.floor((seconds % 3600) / 60)
    if days > 0 then
        return string.format("%dd %dh", days, hours)
    elseif hours > 0 then
        return string.format("%dh %dm", hours, mins)
    else
        return string.format("%dm", math.max(1, mins))
    end
end

function ProgressionCollector:CollectCharacterContext()
    local ctx = {}

    if GetZoneText then
        ctx.zone = SafeString(ns.CleanWoWText(GetZoneText()))
    end
    if GetSubZoneText then
        local sub = SafeString(ns.CleanWoWText(GetSubZoneText()))
        if sub and sub ~= ctx.zone then
            ctx.subZone = sub
        end
    end
    if C_Map and C_Map.GetBestMapForUnit then
        local mapID = SafeNumber(C_Map.GetBestMapForUnit("player"))
        if mapID and mapID > 0 then
            ctx.mapID = mapID
            if C_Map.GetMapInfo then
                local info = C_Map.GetMapInfo(mapID)
                if ns.IsReadableTable(info) then
                    ctx.mapName = SafeString(ns.CleanWoWText(info.name))
                end
            end
        end
    end

    if GetBindLocation then
        ctx.hearthstone = SafeString(ns.CleanWoWText(GetBindLocation()))
    end

    if GetGuildInfo then
        local gName, gRank = GetGuildInfo("player")
        ctx.guildName = SafeString(ns.CleanWoWText(gName))
        ctx.guildRank = SafeString(ns.CleanWoWText(gRank))
    end

    if UnitXP and UnitXPMax then
        local xp = SafeNumber(UnitXP("player"))
        local xpMax = SafeNumber(UnitXPMax("player"))
        if xp and xpMax and xpMax > 0 then
            ctx.xp = xp
            ctx.xpMax = xpMax
            ctx.xpPercent = math.floor((xp / xpMax) * 1000 + 0.5) / 10
            if GetXPExhaustion then
                local rested = SafeNumber(GetXPExhaustion())
                if rested and rested > 0 then
                    ctx.restedXP = rested
                end
            end
        end
    end

    if GetMoney then
        local copper = SafeNumber(GetMoney())
        if copper then
            ctx.moneyCopper = copper
            ctx.moneyFormatted = FormatMoney(copper)
        end
    end

    return ctx
end

function ProgressionCollector:CollectSkills()
    local categories = {}
    local catByName = {}
    local totalSkills = 0

    local function AddSkill(catName, rec)
        local c = catByName[catName]
        if not c then
            c = { name = catName, skills = {} }
            catByName[catName] = c
            categories[#categories + 1] = c
        end
        c.skills[#c.skills + 1] = rec
        totalSkills = totalSkills + 1
    end

    if C_SkillInfo and C_SkillInfo.GetNumSkillLines and C_SkillInfo.GetSkillLineInfo then
        local num = SafeNumber(C_SkillInfo.GetNumSkillLines()) or 0
        local currentCategory = L.EXPORT_SKILL_GENERAL
        for i = 1, num do
            local info = C_SkillInfo.GetSkillLineInfo(i)
            if ns.IsReadableTable(info) then
                local name = ns.CleanWoWText(info.name)
                if info.isHeader then
                    if name ~= "" then
                        currentCategory = name
                    end
                elseif name ~= "" then
                    local rank = SafeNumber(info.rank) or 0
                    local maxRank = SafeNumber(info.maxRank) or 0
                    local modifier = SafeNumber(info.modifier) or 0
                    if maxRank > 0 or rank > 0 then
                        AddSkill(currentCategory, {
                            skillID = SafeNumber(info.skillID),
                            name = name,
                            rank = rank,
                            maxRank = maxRank,
                            modifier = modifier,
                        })
                    end
                end
            end
        end
    elseif GetNumSkillLines and GetSkillLineInfo then
        local num = SafeNumber(GetNumSkillLines()) or 0
        local currentCategory = L.EXPORT_SKILL_GENERAL
        for i = 1, num do
            local name, isHeader, _, rank, _, modifier, maxRank = GetSkillLineInfo(i)
            local cleanName = ns.CleanWoWText(name)
            if isHeader then
                if cleanName ~= "" then
                    currentCategory = cleanName
                end
            elseif cleanName ~= "" then
                local r = SafeNumber(rank) or 0
                local m = SafeNumber(maxRank) or 0
                local mod = SafeNumber(modifier) or 0
                if m > 0 or r > 0 then
                    AddSkill(currentCategory, {
                        name = cleanName,
                        rank = r,
                        maxRank = m,
                        modifier = mod,
                    })
                end
            end
        end
    end

    return {
        categories = categories,
        totalCount = totalSkills,
    }
end

function ProgressionCollector:CollectReputations()
    local factions = {}
    local currentCategory = nil

    if C_Reputation and C_Reputation.GetNumFactions and C_Reputation.GetFactionDataByIndex then
        local num = SafeNumber(C_Reputation.GetNumFactions()) or 0
        for i = 1, num do
            local data = C_Reputation.GetFactionDataByIndex(i)
            if ns.IsReadableTable(data) then
                local name = ns.CleanWoWText(data.name)
                if data.isHeader and not data.isHeaderWithRep then
                    if name ~= "" then
                        currentCategory = name
                    end
                elseif name ~= "" then
                    local reaction = SafeNumber(data.reaction) or 4
                    local standingKey = STANDING_KEYS[reaction]
                    local standingLabel = standingKey and L[standingKey] or L.QUALITY_UNKNOWN
                    local curStanding = SafeNumber(data.currentStanding) or 0
                    local minThresh = SafeNumber(data.currentReactionThreshold) or 0
                    local maxThresh = SafeNumber(data.nextReactionThreshold) or 0
                    local progress = curStanding - minThresh
                    local span = maxThresh - minThresh

                    factions[#factions + 1] = {
                        factionID = SafeNumber(data.factionID),
                        name = name,
                        category = currentCategory,
                        reaction = reaction,
                        standing = standingLabel,
                        current = progress,
                        max = span,
                        atMax = (reaction >= 8 and span <= 0),
                    }
                end
            end
        end
    elseif GetNumFactions and GetFactionInfo then
        local num = SafeNumber(GetNumFactions()) or 0
        for i = 1, num do
            local name, _, standingID, barMin, barMax, barValue, _, _, isHeader, _, hasRep, _, _, factionID = GetFactionInfo(i)
            local cleanName = ns.CleanWoWText(name)
            if isHeader and not hasRep then
                if cleanName ~= "" then
                    currentCategory = cleanName
                end
            elseif cleanName ~= "" then
                local reaction = SafeNumber(standingID) or 4
                local standingKey = STANDING_KEYS[reaction]
                local standingLabel = standingKey and L[standingKey] or L.QUALITY_UNKNOWN
                local minThresh = SafeNumber(barMin) or 0
                local maxThresh = SafeNumber(barMax) or 0
                local curStanding = SafeNumber(barValue) or 0
                local progress = curStanding - minThresh
                local span = maxThresh - minThresh

                factions[#factions + 1] = {
                    factionID = SafeNumber(factionID),
                    name = cleanName,
                    category = currentCategory,
                    reaction = reaction,
                    standing = standingLabel,
                    current = progress,
                    max = span,
                    atMax = (reaction >= 8 and span <= 0),
                }
            end
        end
    end

    return factions
end

function ProgressionCollector:CollectCurrencies()
    local currencies = {}
    if not (C_CurrencyInfo and C_CurrencyInfo.GetCurrencyListSize and C_CurrencyInfo.GetCurrencyListInfo) then
        return currencies
    end

    local size = SafeNumber(C_CurrencyInfo.GetCurrencyListSize()) or 0
    for i = 1, size do
        local info = C_CurrencyInfo.GetCurrencyListInfo(i)
        if ns.IsReadableTable(info) and not info.isHeader then
            local qty = SafeNumber(info.quantity) or 0
            local name = ns.CleanWoWText(info.name)
            if name ~= "" and qty > 0 then
                currencies[#currencies + 1] = {
                    currencyID = SafeNumber(info.currencyID),
                    name = name,
                    quantity = qty,
                    maxQuantity = SafeNumber(info.maxQuantity) or 0,
                    isAccountWide = info.isAccountWide == true,
                }
            end
        end
    end

    return currencies
end

function ProgressionCollector:CollectInstanceLockouts()
    local lockouts = {}
    if not (GetNumSavedInstances and GetSavedInstanceInfo) then
        return lockouts
    end

    local num = SafeNumber(GetNumSavedInstances()) or 0
    for i = 1, num do
        local name, _, reset, _, locked, extended, _, _, _, difficultyName, numEncounters, encounterProgress = GetSavedInstanceInfo(i)
        if locked or extended then
            local cleanName = ns.CleanWoWText(name)
            if cleanName ~= "" then
                lockouts[#lockouts + 1] = {
                    name = cleanName,
                    difficulty = SafeString(ns.CleanWoWText(difficultyName)),
                    encounterProgress = SafeNumber(encounterProgress) or 0,
                    numEncounters = SafeNumber(numEncounters) or 0,
                    resetSeconds = SafeNumber(reset) or 0,
                    resetFormatted = FormatDurationShort(SafeNumber(reset)),
                    extended = extended == true,
                }
            end
        end
    end

    return lockouts
end

function ProgressionCollector:Collect(opts)
    opts = opts or ns.db or ns.DEFAULTS
    local result = {
        context = self:CollectCharacterContext(),
    }
    if opts.includeProfessions ~= false then
        result.skills = self:CollectSkills()
    end
    if opts.includeReputations ~= false then
        result.reputations = self:CollectReputations()
    end
    if opts.includeCurrenciesAndLockouts ~= false then
        result.currencies = self:CollectCurrencies()
        result.lockouts = self:CollectInstanceLockouts()
    end
    return result
end

function ProgressionCollector:GetDiagSummary()
    local skillCount = (C_SkillInfo and C_SkillInfo.GetNumSkillLines) and (SafeNumber(C_SkillInfo.GetNumSkillLines()) or 0) or 0
    local repCount = (C_Reputation and C_Reputation.GetNumFactions) and (SafeNumber(C_Reputation.GetNumFactions()) or 0) or 0
    local curCount = (C_CurrencyInfo and C_CurrencyInfo.GetCurrencyListSize) and (SafeNumber(C_CurrencyInfo.GetCurrencyListSize()) or 0) or 0
    local lockCount = GetNumSavedInstances and (SafeNumber(GetNumSavedInstances()) or 0) or 0
    return string.format("skillLines=%d, factions=%d, currencies=%d, savedInstances=%d",
        skillCount, repCount, curCount, lockCount)
end
