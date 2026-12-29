local _, ns = ...
local L = ns.L

local TalentCollector = {}
ns.TalentCollector = TalentCollector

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

local function ResolveSpellName(spellID)
    if not spellID or spellID <= 0 then
        return nil
    end
    if C_Spell and C_Spell.GetSpellName then
        local name = C_Spell.GetSpellName(spellID)
        local clean = ns.CleanWoWText(name)
        if clean ~= "" then
            return clean
        end
    end
    if C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(spellID)
        if ns.IsReadableTable(info) then
            local clean = ns.CleanWoWText(info.name)
            if clean ~= "" then
                return clean
            end
        end
    end
    if GetSpellInfo then
        local name = GetSpellInfo(spellID)
        local clean = ns.CleanWoWText(name)
        if clean ~= "" then
            return clean
        end
    end
    return nil
end

local function ResolveActiveCombatConfigID()
    if C_ClassTalents and C_ClassTalents.GetActiveConfigID then
        local id = SafeNumber(C_ClassTalents.GetActiveConfigID())
        if id and id > 0 then
            return id, "C_ClassTalents.GetActiveConfigID"
        end
    end

    if C_SpecializationInfo and C_SpecializationInfo.GetCombatConfigIDForSpecGroup then
        local specGroup = 1
        if C_SpecializationInfo.GetActiveSpecGroup then
            specGroup = SafeNumber(C_SpecializationInfo.GetActiveSpecGroup()) or 1
        end
        local id = SafeNumber(C_SpecializationInfo.GetCombatConfigIDForSpecGroup(specGroup))
        if id and id > 0 then
            return id, "C_SpecializationInfo.GetCombatConfigIDForSpecGroup"
        end
    end

    if C_Traits and C_Traits.GetConfigsByType and Enum and Enum.TraitConfigType then
        local configTypes = {
            Enum.TraitConfigType.CamelotCombat,
            Enum.TraitConfigType.Combat,
        }
        for _, cfgType in ipairs(configTypes) do
            if cfgType then
                local configs = C_Traits.GetConfigsByType(cfgType)
                if ns.IsReadableTable(configs) and #configs > 0 then
                    local id = SafeNumber(configs[1])
                    if id and id > 0 then
                        return id, "C_Traits.GetConfigsByType"
                    end
                end
            end
        end
    end

    return nil, "none"
end

local function CollectTraitTreeNodes(configID, treeID, useDisplayGroups)
    local groupsByID = {}
    local groupsList = {}
    local fallbackGroup = nil

    if useDisplayGroups and C_Traits.GetGroupDisplayInfoByTreeID then
        local displayGroups = C_Traits.GetGroupDisplayInfoByTreeID(treeID)
        if ns.IsReadableTable(displayGroups) then
            for i = 1, #displayGroups do
                local dg = displayGroups[i]
                if ns.IsReadableTable(dg) and SafeNumber(dg.groupID) then
                    local rec = {
                        groupID = dg.groupID,
                        name = ns.CleanWoWText(dg.displayName),
                        orderIndex = SafeNumber(dg.orderIndex) or i,
                        spent = 0,
                        talents = {},
                    }
                    if rec.name == "" then
                        rec.name = string.format(L.EXPORT_TALENT_TREE_FALLBACK, i)
                    end
                    groupsByID[dg.groupID] = rec
                    groupsList[#groupsList + 1] = rec
                end
            end
            table.sort(groupsList, function(a, b)
                if a.orderIndex ~= b.orderIndex then
                    return a.orderIndex < b.orderIndex
                end
                return a.groupID < b.groupID
            end)
        end
    end

    local function GetFallbackGroup()
        if not fallbackGroup then
            fallbackGroup = {
                groupID = 0,
                name = L.EXPORT_TALENT_GENERAL_GROUP,
                orderIndex = 9999,
                spent = 0,
                talents = {},
            }
            groupsList[#groupsList + 1] = fallbackGroup
        end
        return fallbackGroup
    end

    local currencySpent = 0
    local currencyUnspent = 0
    if C_Traits.GetTreeCurrencyInfo then
        local currencies = C_Traits.GetTreeCurrencyInfo(configID, treeID, true)
        if ns.IsReadableTable(currencies) then
            for i = 1, #currencies do
                local c = currencies[i]
                if ns.IsReadableTable(c) then
                    currencySpent = currencySpent + (SafeNumber(c.spent) or 0)
                    currencyUnspent = currencyUnspent + (SafeNumber(c.quantity) or 0)
                end
            end
        end
    end

    local totalSpent = 0
    local totalChosenCount = 0
    local nodeIDs = C_Traits.GetTreeNodes and C_Traits.GetTreeNodes(treeID) or nil
    if ns.IsReadableTable(nodeIDs) then
        for i = 1, #nodeIDs do
            local nodeID = SafeNumber(nodeIDs[i])
            if nodeID then
                local nodeInfo = C_Traits.GetNodeInfo and C_Traits.GetNodeInfo(configID, nodeID) or nil
                if ns.IsReadableTable(nodeInfo) then
                    local rank = SafeNumber(nodeInfo.activeRank)
                        or SafeNumber(nodeInfo.currentRank)
                        or SafeNumber(nodeInfo.ranksPurchased)
                        or 0
                    if rank > 0 then
                        local maxRanks = SafeNumber(nodeInfo.maxRanks) or rank
                        local entryID = nil
                        if ns.IsReadableTable(nodeInfo.activeEntry) then
                            entryID = SafeNumber(nodeInfo.activeEntry.entryID)
                        end
                        if not entryID and ns.IsReadableTable(nodeInfo.entryIDs) then
                            entryID = SafeNumber(nodeInfo.entryIDs[1])
                        end

                        local talentName = nil
                        local spellID = nil
                        if entryID and C_Traits.GetEntryInfo then
                            local entryInfo = C_Traits.GetEntryInfo(configID, entryID)
                            if ns.IsReadableTable(entryInfo) and SafeNumber(entryInfo.definitionID) and C_Traits.GetDefinitionInfo then
                                local def = C_Traits.GetDefinitionInfo(entryInfo.definitionID)
                                if ns.IsReadableTable(def) then
                                    local overrideName = ns.CleanWoWText(def.overrideName)
                                    if overrideName ~= "" then
                                        talentName = overrideName
                                    end
                                    spellID = SafeNumber(def.overriddenSpellID) or SafeNumber(def.spellID)
                                    if not talentName and spellID then
                                        talentName = ResolveSpellName(spellID)
                                    end
                                end
                            end
                        end

                        if not talentName or talentName == "" then
                            talentName = "Talent #" .. tostring(nodeID)
                        end

                        local targetGroup = nil
                        if useDisplayGroups and ns.IsReadableTable(nodeInfo.groupIDs) then
                            for gIdx = 1, #nodeInfo.groupIDs do
                                local gid = SafeNumber(nodeInfo.groupIDs[gIdx])
                                if gid and groupsByID[gid] then
                                    targetGroup = groupsByID[gid]
                                    break
                                end
                            end
                        end
                        if not targetGroup then
                            targetGroup = GetFallbackGroup()
                        end

                        targetGroup.spent = targetGroup.spent + rank
                        targetGroup.talents[#targetGroup.talents + 1] = {
                            name = talentName,
                            rank = rank,
                            maxRanks = maxRanks,
                            spellID = spellID,
                            nodeID = nodeID,
                            posX = SafeNumber(nodeInfo.posX) or 0,
                            posY = SafeNumber(nodeInfo.posY) or 0,
                        }
                        totalSpent = totalSpent + rank
                        totalChosenCount = totalChosenCount + 1
                    end
                end
            end
        end
    end

    for i = 1, #groupsList do
        table.sort(groupsList[i].talents, function(a, b)
            if a.posY ~= b.posY then
                return a.posY < b.posY
            end
            if a.posX ~= b.posX then
                return a.posX < b.posX
            end
            return a.name < b.name
        end)
    end

    return {
        groups = groupsList,
        totalSpent = (totalSpent > 0) and totalSpent or currencySpent,
        chosenCount = totalChosenCount,
        unspent = currencyUnspent,
    }
end

local function CollectClassicTalentTabs()
    if not (GetNumTalentTabs and GetTalentTabInfo and GetNumTalents and GetTalentInfo) then
        return nil
    end
    local numTabs = SafeNumber(GetNumTalentTabs()) or 0
    if numTabs <= 0 then
        return nil
    end

    local groups = {}
    local totalSpent = 0
    local chosenCount = 0

    for tab = 1, numTabs do
        local tabName, _, pointsSpent = GetTalentTabInfo(tab)
        local cleanTab = ns.CleanWoWText(tabName)
        if cleanTab == "" then
            cleanTab = string.format(L.EXPORT_TALENT_TREE_FALLBACK, tab)
        end
        local group = {
            groupID = tab,
            name = cleanTab,
            orderIndex = tab,
            spent = SafeNumber(pointsSpent) or 0,
            talents = {},
        }

        local numTalents = SafeNumber(GetNumTalents(tab)) or 0
        local countedInTab = 0
        for idx = 1, numTalents do
            local name, _, tier, column, currRank, maxRank = GetTalentInfo(tab, idx)
            local r = SafeNumber(currRank) or 0
            if r > 0 then
                local cleanName = ns.CleanWoWText(name)
                if cleanName == "" then
                    cleanName = "Talent #" .. tostring(idx)
                end
                group.talents[#group.talents + 1] = {
                    name = cleanName,
                    rank = r,
                    maxRanks = SafeNumber(maxRank) or r,
                    posY = SafeNumber(tier) or 0,
                    posX = SafeNumber(column) or 0,
                }
                countedInTab = countedInTab + r
                chosenCount = chosenCount + 1
            end
        end

        if group.spent == 0 and countedInTab > 0 then
            group.spent = countedInTab
        end
        totalSpent = totalSpent + group.spent

        table.sort(group.talents, function(a, b)
            if a.posY ~= b.posY then
                return a.posY < b.posY
            end
            if a.posX ~= b.posX then
                return a.posX < b.posX
            end
            return a.name < b.name
        end)

        groups[#groups + 1] = group
    end

    local unspent = 0
    if UnitCharacterPoints then
        unspent = SafeNumber(UnitCharacterPoints("player")) or 0
    end

    return {
        source = "TalentTab",
        groups = groups,
        totalSpent = totalSpent,
        chosenCount = chosenCount,
        unspent = unspent,
        hasUnspentFlag = unspent > 0,
    }
end

local function CollectClassTalents()
    local result = {
        source = "none",
        configID = nil,
        configName = nil,
        groups = {},
        totalSpent = 0,
        chosenCount = 0,
        unspent = 0,
        hasUnspentFlag = false,
        importString = nil,
    }

    if C_Traits and C_Traits.GetConfigInfo then
        local configID, sourceName = ResolveActiveCombatConfigID()
        if configID then
            local configInfo = C_Traits.GetConfigInfo(configID)
            if ns.IsReadableTable(configInfo) and ns.IsReadableTable(configInfo.treeIDs) and #configInfo.treeIDs > 0 then
                result.source = sourceName
                result.configID = configID
                result.configName = SafeString(configInfo.name)

                for i = 1, #configInfo.treeIDs do
                    local treeID = SafeNumber(configInfo.treeIDs[i])
                    if treeID then
                        local treeData = CollectTraitTreeNodes(configID, treeID, true)
                        for g = 1, #treeData.groups do
                            result.groups[#result.groups + 1] = treeData.groups[g]
                        end
                        result.totalSpent = result.totalSpent + (treeData.totalSpent or 0)
                        result.chosenCount = result.chosenCount + (treeData.chosenCount or 0)
                        result.unspent = result.unspent + (treeData.unspent or 0)
                    end
                end

                if C_Traits.GenerateImportString then
                    local ok, importStr = pcall(C_Traits.GenerateImportString, configID)
                    if ok and SafeString(importStr) then
                        result.importString = importStr
                    end
                end
            end
        end
    end

    if C_ClassTalents and C_ClassTalents.HasUnspentTalentPoints then
        local ok, hasUnspent = pcall(C_ClassTalents.HasUnspentTalentPoints)
        if ok and hasUnspent == true then
            result.hasUnspentFlag = true
        end
    end

    -- Fallback to Classic TalentTab APIs if Forever active character uses TalentTab mode
    if result.totalSpent == 0 and #result.groups == 0 then
        local classicResult = CollectClassicTalentTabs()
        if classicResult then
            return classicResult
        end
    end

    return result
end

local function CollectLegacyProgress()
    local consts = (Constants and Constants.LegacyConsts) or {}
    local legacyFactionID = consts.LEGACY_REWARD_TRACK_FACTION_ID or 2802
    local legacyTrees = {
        { id = consts.LEGACY_TREE_PROGRESSION_ID or 1189, key = "progression", label = L.EXPORT_LEGACY_TREE_PROGRESSION },
        { id = consts.LEGACY_TREE_ADVENTURE_ID or 1188,   key = "adventure",   label = L.EXPORT_LEGACY_TREE_ADVENTURE },
        { id = consts.LEGACY_TREE_PROFESSIONS_ID or 1187, key = "professions", label = L.EXPORT_LEGACY_TREE_PROFESSIONS },
    }

    local legacy = {
        available = false,
        renownLevel = nil,
        renownName = nil,
        renownRepEarned = nil,
        renownRepThreshold = nil,
        totalSpent = 0,
        unspentPoints = 0,
        trees = {},
    }

    if C_MajorFactions then
        if C_MajorFactions.GetCurrentRenownLevel then
            local lvl = SafeNumber(C_MajorFactions.GetCurrentRenownLevel(legacyFactionID))
            if lvl and lvl > 0 then
                legacy.renownLevel = lvl
                legacy.available = true
            end
        end
        if C_MajorFactions.GetMajorFactionData then
            local mf = C_MajorFactions.GetMajorFactionData(legacyFactionID)
            if ns.IsReadableTable(mf) then
                legacy.renownName = SafeString(mf.name)
                if SafeNumber(mf.renownLevel) then
                    legacy.renownLevel = mf.renownLevel
                    legacy.available = true
                end
                legacy.renownRepEarned = SafeNumber(mf.renownReputationEarned)
                legacy.renownRepThreshold = SafeNumber(mf.renownLevelThreshold)
            end
        end
    end

    if C_Traits and C_Traits.GetConfigIDByTreeID then
        local recordedUnspent = false
        for i = 1, #legacyTrees do
            local def = legacyTrees[i]
            local cfgID = SafeNumber(C_Traits.GetConfigIDByTreeID(def.id))
            if cfgID and cfgID > 0 then
                legacy.available = true
                local treeData = CollectTraitTreeNodes(cfgID, def.id, false)
                local perks = {}
                for g = 1, #treeData.groups do
                    local grp = treeData.groups[g]
                    for t = 1, #grp.talents do
                        perks[#perks + 1] = grp.talents[t]
                    end
                end
                legacy.trees[#legacy.trees + 1] = {
                    treeID = def.id,
                    key = def.key,
                    name = def.label,
                    spent = treeData.totalSpent or 0,
                    perks = perks,
                }
                legacy.totalSpent = legacy.totalSpent + (treeData.totalSpent or 0)
                -- All three Legacy trees share the same Legacy Points currency (4225); record unspent once
                if not recordedUnspent and (treeData.unspent or 0) > 0 then
                    legacy.unspentPoints = treeData.unspent
                    recordedUnspent = true
                end
            end
        end
    end

    return legacy
end

function TalentCollector:Collect()
    local classTalents = CollectClassTalents()
    local legacy = CollectLegacyProgress()
    return {
        classTalents = classTalents,
        legacy = legacy,
    }
end

function TalentCollector:GetDiagSummary()
    local configID, source = ResolveActiveCombatConfigID()
    local consts = (Constants and Constants.LegacyConsts) or {}
    local legacyCfg = (C_Traits and C_Traits.GetConfigIDByTreeID)
        and C_Traits.GetConfigIDByTreeID(consts.LEGACY_TREE_PROGRESSION_ID or 1189)
        or nil
    return string.format("talentConfig=%s (%s), legacyConfig=%s",
        tostring(configID or "none"),
        tostring(source or "none"),
        tostring(legacyCfg or "none"))
end
