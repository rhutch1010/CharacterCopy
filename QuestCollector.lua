local _, ns = ...
local L = ns.L

local QuestCollector = {}
ns.QuestCollector = QuestCollector

local MAX_SCAN_ZONES = 35
local MAX_AVAILABLE_QUESTS = 120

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

function QuestCollector:RequestCurrentZoneQuestLines()
    if not (C_Map and C_Map.GetBestMapForUnit and C_QuestLine and C_QuestLine.RequestQuestLinesForMap) then
        return
    end
    local mapID = SafeNumber(C_Map.GetBestMapForUnit("player"))
    if mapID and mapID > 0 then
        C_QuestLine.RequestQuestLinesForMap(mapID)
    end
end

function QuestCollector:Init()
    if self.initialized then
        return
    end
    self.initialized = true

    local evt = CreateFrame("Frame")
    evt:RegisterEvent("PLAYER_ENTERING_WORLD")
    evt:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    evt:SetScript("OnEvent", function()
        self:RequestCurrentZoneQuestLines()
    end)
    self:RequestCurrentZoneQuestLines()
end

local function CollectActiveQuests()
    local active = {}
    local activeIDSet = {}
    local readyCount = 0

    if not (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo) then
        return active, activeIDSet, readyCount
    end

    local numEntries = SafeNumber(C_QuestLog.GetNumQuestLogEntries()) or 0
    local currentHeader = L.EXPORT_QUEST_GENERAL_HEADER

    local dailyFreq = Enum and Enum.QuestFrequency and Enum.QuestFrequency.Daily
    local weeklyFreq = Enum and Enum.QuestFrequency and Enum.QuestFrequency.Weekly

    for i = 1, numEntries do
        local info = C_QuestLog.GetInfo(i)
        if ns.IsReadableTable(info) then
            local title = ns.CleanWoWText(info.title)
            if info.isHeader then
                if title ~= "" then
                    currentHeader = title
                end
            elseif not info.isHidden and not info.isInternalOnly then
                local qid = SafeNumber(info.questID)
                if qid and qid > 0 then
                    activeIDSet[qid] = true
                    local isComplete = (C_QuestLog.IsComplete and C_QuestLog.IsComplete(qid)) == true
                    local readyForTurnIn = (C_QuestLog.ReadyForTurnIn and C_QuestLog.ReadyForTurnIn(qid)) == true
                    local isFailed = (C_QuestLog.IsFailed and C_QuestLog.IsFailed(qid)) == true
                    if isComplete or readyForTurnIn then
                        readyCount = readyCount + 1
                    end

                    local objectives = {}
                    if C_QuestLog.GetQuestObjectives then
                        local rawObj = C_QuestLog.GetQuestObjectives(qid)
                        if ns.IsReadableTable(rawObj) then
                            for j = 1, #rawObj do
                                local obj = rawObj[j]
                                if ns.IsReadableTable(obj) then
                                    local objText = ns.CleanWoWText(obj.text)
                                    if objText ~= "" then
                                        objectives[#objectives + 1] = {
                                            text = objText,
                                            finished = obj.finished == true,
                                            numFulfilled = SafeNumber(obj.numFulfilled),
                                            numRequired = SafeNumber(obj.numRequired),
                                        }
                                    end
                                end
                            end
                        end
                    end

                    local freq = SafeNumber(info.frequency)
                    active[#active + 1] = {
                        questID = qid,
                        title = (title ~= "") and title or ("Quest #" .. tostring(qid)),
                        header = currentHeader,
                        level = SafeNumber(info.level),
                        suggestedGroup = SafeNumber(info.suggestedGroup) or 0,
                        isComplete = isComplete,
                        readyForTurnIn = readyForTurnIn,
                        isFailed = isFailed,
                        isStory = info.isStory == true,
                        isDaily = (dailyFreq ~= nil and freq == dailyFreq),
                        isWeekly = (weeklyFreq ~= nil and freq == weeklyFreq),
                        objectives = objectives,
                    }
                end
            end
        end
    end

    return active, activeIDSet, readyCount
end

local function CollectZoneStoryline(mapID)
    if not (mapID and mapID > 0 and C_QuestLog and C_QuestLog.GetZoneStoryInfo) then
        return nil
    end
    local achievementID = SafeNumber(C_QuestLog.GetZoneStoryInfo(mapID))
    if not (achievementID and achievementID > 0) then
        return nil
    end
    if not (GetAchievementNumCriteria and GetAchievementCriteriaInfo) then
        return nil
    end

    local numCriteria = SafeNumber(GetAchievementNumCriteria(achievementID)) or 0
    if numCriteria <= 0 then
        return nil
    end

    local storyTitle = nil
    if GetAchievementInfo then
        local _, name = GetAchievementInfo(achievementID)
        storyTitle = SafeString(ns.CleanWoWText(name))
    end

    local chapters = {}
    local completedChapters = 0
    for i = 1, numCriteria do
        local criteriaText, _, completed = GetAchievementCriteriaInfo(achievementID, i)
        local clean = ns.CleanWoWText(criteriaText)
        if clean ~= "" then
            local done = completed == true
            if done then
                completedChapters = completedChapters + 1
            end
            chapters[#chapters + 1] = {
                name = clean,
                completed = done,
            }
        end
    end

    if #chapters == 0 then
        return nil
    end

    return {
        achievementID = achievementID,
        title = storyTitle,
        completedCount = completedChapters,
        totalCount = #chapters,
        chapters = chapters,
    }
end

local function CollectAvailableQuests(activeIDSet)
    local result = {
        currentMapID = nil,
        currentMapName = nil,
        scannedZonesCount = 0,
        zoneStory = nil,
        available = {},
        taskQuests = {},
    }

    if not (C_Map and C_Map.GetBestMapForUnit) then
        return result
    end

    local currentMapID = SafeNumber(C_Map.GetBestMapForUnit("player"))
    if not (currentMapID and currentMapID > 0) then
        return result
    end

    result.currentMapID = currentMapID
    local currentMapInfo = C_Map.GetMapInfo and C_Map.GetMapInfo(currentMapID) or nil
    if ns.IsReadableTable(currentMapInfo) then
        result.currentMapName = SafeString(ns.CleanWoWText(currentMapInfo.name))
    end

    -- Prime current zone quest lines
    if C_QuestLine and C_QuestLine.RequestQuestLinesForMap then
        C_QuestLine.RequestQuestLinesForMap(currentMapID)
    end

    -- Zone storyline chapters (completed vs uncompleted)
    result.zoneStory = CollectZoneStoryline(currentMapID)

    -- Build ordered list of maps to inspect (current zone first, then continent sibling zones)
    local mapsToScan = {}
    local seenMapIDs = {}
    local function AddMap(id, name)
        if id and id > 0 and not seenMapIDs[id] and #mapsToScan < MAX_SCAN_ZONES then
            seenMapIDs[id] = true
            mapsToScan[#mapsToScan + 1] = {
                mapID = id,
                name = name or ("Map #" .. tostring(id)),
            }
        end
    end

    AddMap(currentMapID, result.currentMapName)

    if ns.IsReadableTable(currentMapInfo) and SafeNumber(currentMapInfo.parentMapID) and C_Map.GetMapChildrenInfo then
        local zoneType = Enum and Enum.UIMapType and Enum.UIMapType.Zone
        local children = C_Map.GetMapChildrenInfo(currentMapInfo.parentMapID, zoneType, true)
        if ns.IsReadableTable(children) then
            for i = 1, #children do
                local child = children[i]
                if ns.IsReadableTable(child) and SafeNumber(child.mapID) then
                    AddMap(child.mapID, SafeString(ns.CleanWoWText(child.name)))
                end
            end
        end
    end

    result.scannedZonesCount = #mapsToScan
    local seenQuestIDs = {}

    if C_QuestLine and C_QuestLine.GetAvailableQuestLines then
        for m = 1, #mapsToScan do
            if #result.available >= MAX_AVAILABLE_QUESTS then
                break
            end
            local mapRec = mapsToScan[m]
            local questLines = C_QuestLine.GetAvailableQuestLines(mapRec.mapID)
            if ns.IsReadableTable(questLines) then
                for i = 1, #questLines do
                    if #result.available >= MAX_AVAILABLE_QUESTS then
                        break
                    end
                    local ql = questLines[i]
                    if ns.IsReadableTable(ql) and not ql.isHidden and not ql.inProgress then
                        local qid = SafeNumber(ql.questID)
                        if qid and qid > 0 and not seenQuestIDs[qid] and not activeIDSet[qid] then
                            local alreadyDone = (C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(qid)) == true
                            local onQuest = (C_QuestLog and C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(qid)) == true
                            if not alreadyDone and not onQuest then
                                seenQuestIDs[qid] = true
                                local qName = ns.CleanWoWText(ql.questName)
                                local qlName = ns.CleanWoWText(ql.questLineName)
                                if qName == "" and C_QuestLog and C_QuestLog.GetTitleForQuestID then
                                    qName = ns.CleanWoWText(C_QuestLog.GetTitleForQuestID(qid))
                                end
                                if qName == "" then
                                    qName = "Quest #" .. tostring(qid)
                                end
                                result.available[#result.available + 1] = {
                                    questID = qid,
                                    questName = qName,
                                    questLineName = (qlName ~= "" and qlName ~= qName) and qlName or nil,
                                    zoneName = mapRec.name,
                                    mapID = mapRec.mapID,
                                    isCurrentZone = (mapRec.mapID == currentMapID),
                                    isCampaign = ql.isCampaign == true,
                                    isImportant = ql.isImportant == true,
                                    isLocalStory = ql.isLocalStory == true,
                                    isDaily = ql.isDaily == true,
                                }
                            end
                        end
                    end
                end
            end
        end
    end

    -- Active map tasks / bonus objectives / world quests on current zone map
    if C_TaskQuest and C_TaskQuest.GetQuestsOnMap then
        local tasks = C_TaskQuest.GetQuestsOnMap(currentMapID)
        if ns.IsReadableTable(tasks) then
            for i = 1, #tasks do
                local t = tasks[i]
                if ns.IsReadableTable(t) then
                    local qid = SafeNumber(t.questID)
                    if qid and qid > 0 and not seenQuestIDs[qid] and not activeIDSet[qid] then
                        local alreadyDone = (C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(qid)) == true
                        if not alreadyDone then
                            seenQuestIDs[qid] = true
                            local title = nil
                            if C_TaskQuest.GetQuestInfoByQuestID then
                                local tTitle = C_TaskQuest.GetQuestInfoByQuestID(qid)
                                title = SafeString(ns.CleanWoWText(tTitle))
                            end
                            if not title and C_QuestLog and C_QuestLog.GetTitleForQuestID then
                                title = SafeString(ns.CleanWoWText(C_QuestLog.GetTitleForQuestID(qid)))
                            end
                            result.taskQuests[#result.taskQuests + 1] = {
                                questID = qid,
                                title = title or ("Task Quest #" .. tostring(qid)),
                                isDaily = t.isDaily == true,
                                zoneName = result.currentMapName,
                            }
                        end
                    end
                end
            end
        end
    end

    return result
end

local function CollectCompletedQuests()
    local ids = {}
    if C_QuestLog and C_QuestLog.GetAllCompletedQuestIDs then
        local raw = C_QuestLog.GetAllCompletedQuestIDs()
        if ns.IsReadableTable(raw) then
            for i = 1, #raw do
                local qid = SafeNumber(raw[i])
                if qid and qid > 0 then
                    ids[#ids + 1] = qid
                end
            end
            table.sort(ids)
        end
    end
    return {
        count = #ids,
        ids = ids,
    }
end

function QuestCollector:Collect(opts)
    opts = opts or ns.db or ns.DEFAULTS
    local wantActive = opts.includeActiveQuests ~= false
    local wantAvailable = opts.includeAvailableQuests ~= false
    local wantCompleted = opts.includeCompletedQuests ~= false

    local active, activeIDSet, readyCount = {}, {}, 0
    if wantActive or wantAvailable then
        active, activeIDSet, readyCount = CollectActiveQuests()
    end

    local availableData = wantAvailable and CollectAvailableQuests(activeIDSet) or nil
    local completedData = wantCompleted and CollectCompletedQuests() or nil

    return {
        active = wantActive and active or nil,
        activeCount = #active,
        readyForTurnInCount = readyCount,
        availableData = availableData,
        completed = completedData,
    }
end

function QuestCollector:GetDiagSummary()
    local activeCount = 0
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries then
        activeCount = SafeNumber(C_QuestLog.GetNumQuestLogEntries()) or 0
    end
    local completedCount = 0
    if C_QuestLog and C_QuestLog.GetAllCompletedQuestIDs then
        local raw = C_QuestLog.GetAllCompletedQuestIDs()
        if ns.IsReadableTable(raw) then
            completedCount = #raw
        end
    end
    local mapID = (C_Map and C_Map.GetBestMapForUnit) and C_Map.GetBestMapForUnit("player") or nil
    return string.format("questLogEntries=%d, completedQuests=%d, mapID=%s",
        activeCount, completedCount, tostring(mapID or "none"))
end
