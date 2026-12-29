local _, ns = ...
local L = ns.L

local Formatters = {}
ns.Formatters = Formatters

local function FormatStatGroup(entries)
    if not entries or #entries == 0 then
        return nil
    end
    local parts = {}
    for i = 1, #entries do
        local e = entries[i]
        parts[#parts + 1] = string.format("%s %s%s%s",
            e.label,
            e.prefix or "",
            tostring(e.value),
            e.suffix or "")
    end
    return table.concat(parts, " | ")
end

local function FormatItemMetaTags(item, includeItemIDs)
    local tags = {}
    if item.itemLevel and item.itemLevel > 0 then
        tags[#tags + 1] = string.format(L.EXPORT_ILVL_FMT, item.itemLevel)
    end
    if item.qualityLabel and item.qualityLabel ~= L.QUALITY_UNKNOWN then
        tags[#tags + 1] = item.qualityLabel
    end
    if item.subType and item.subType ~= "" and item.subType ~= "Miscellaneous" then
        tags[#tags + 1] = item.subType
    end
    if includeItemIDs and item.itemID then
        tags[#tags + 1] = string.format(L.EXPORT_ITEM_ID_FMT, item.itemID)
    end
    return tags
end

local function FormatCharacterHeadline(char)
    local parts = {}
    if char.level then
        parts[#parts + 1] = string.format(L.EXPORT_LEVEL_FMT, char.level)
    end
    if char.race then
        parts[#parts + 1] = char.race
    end
    if char.className then
        parts[#parts + 1] = char.className
    end
    local line = table.concat(parts, " ")
    if char.spec then
        line = line .. " (" .. char.spec .. ")"
    end
    return line
end

local function FormatLocationLine(ctx)
    if not ctx then
        return nil
    end
    local loc = ctx.zone or ctx.mapName
    if ctx.subZone and ctx.subZone ~= "" and ctx.subZone ~= loc then
        loc = loc and (loc .. " — " .. ctx.subZone) or ctx.subZone
    end
    if loc and ctx.mapID then
        loc = string.format("%s (Map %d)", loc, ctx.mapID)
    end
    return loc
end

local function FormatTalentEntry(t)
    if t.maxRanks and t.maxRanks > 1 then
        return string.format("%s (%d/%d)", t.name, t.rank, t.maxRanks)
    else
        return string.format("%s (%d/1)", t.name, t.rank)
    end
end

local function FormatWrappedIDList(ids, perLine, prefix)
    local out = {}
    local step = perLine or 20
    local pre = prefix or ""
    for startIdx = 1, #ids, step do
        local endIdx = math.min(#ids, startIdx + step - 1)
        local chunk = {}
        for j = startIdx, endIdx do
            chunk[#chunk + 1] = tostring(ids[j])
        end
        local suffix = (endIdx < #ids) and "," or ""
        out[#out + 1] = pre .. table.concat(chunk, ", ") .. suffix
    end
    return out
end

local function FormatQuestTags(q)
    local tags = {}
    if q.suggestedGroup and q.suggestedGroup > 0 then
        tags[#tags + 1] = string.format(L.EXPORT_QUEST_GROUP_FMT, q.suggestedGroup)
    end
    if q.isCampaign then
        tags[#tags + 1] = L.EXPORT_QUEST_TAG_CAMPAIGN
    end
    if q.isImportant then
        tags[#tags + 1] = L.EXPORT_QUEST_TAG_IMPORTANT
    end
    if q.isStory or q.isLocalStory then
        tags[#tags + 1] = L.EXPORT_QUEST_TAG_STORY
    end
    if q.isDaily then
        tags[#tags + 1] = L.EXPORT_QUEST_TAG_DAILY
    end
    if q.isWeekly then
        tags[#tags + 1] = L.EXPORT_QUEST_TAG_WEEKLY
    end
    if q.readyForTurnIn then
        tags[#tags + 1] = L.EXPORT_QUEST_READY
    elseif q.isComplete then
        tags[#tags + 1] = L.EXPORT_QUEST_COMPLETE
    elseif q.isFailed then
        tags[#tags + 1] = L.EXPORT_QUEST_FAILED
    end
    return tags
end

--------------------------------------------------------------------------------
-- 1. Structured Markdown (Default)
--------------------------------------------------------------------------------
function Formatters.FormatMarkdown(data, opts)
    opts = opts or ns.db or ns.DEFAULTS
    local isFull = (data.scope ~= "gear")
    local includeSummary = opts.includeCharacterSummary ~= false
    local includeTooltips = opts.includeTooltipDetails ~= false
    local includeItemIDs = opts.includeItemIDs == true
    local ctx = data.progression and data.progression.context or nil

    local lines = {}
    lines[#lines + 1] = "# " .. (isFull and L.EXPORT_TITLE_FULL or L.EXPORT_TITLE)
    lines[#lines + 1] = ""

    -- Character Overview & Location
    if includeSummary and data.character then
        local char = data.character
        lines[#lines + 1] = "## " .. L.EXPORT_SECTION_CHARACTER
        local fullName = char.name or "Unknown"
        if char.realm and char.realm ~= "" then
            fullName = fullName .. " — " .. char.realm
        end
        lines[#lines + 1] = "- **" .. L.EXPORT_LABEL_NAME .. ":** " .. fullName
        local headline = FormatCharacterHeadline(char)
        if headline ~= "" then
            lines[#lines + 1] = "- **" .. L.EXPORT_LABEL_CLASS .. ":** " .. headline
        end
        if char.faction then
            lines[#lines + 1] = "- **" .. L.EXPORT_LABEL_FACTION .. ":** " .. char.faction
        end
        if isFull and ctx and ctx.guildName then
            local gText = ctx.guildRank and string.format("<%s> (%s)", ctx.guildName, ctx.guildRank) or ("<" .. ctx.guildName .. ">")
            lines[#lines + 1] = "- **" .. L.EXPORT_LABEL_GUILD .. ":** " .. gText
        end
        if char.avgItemLevel then
            lines[#lines + 1] = "- **" .. L.EXPORT_LABEL_AVG_ILVL .. ":** " .. tostring(char.avgItemLevel)
        end
        if isFull and ctx then
            local locStr = FormatLocationLine(ctx)
            if locStr then
                lines[#lines + 1] = "- **" .. L.EXPORT_LABEL_LOCATION .. ":** " .. locStr
            end
            if ctx.hearthstone then
                lines[#lines + 1] = "- **" .. L.EXPORT_LABEL_HEARTHSTONE .. ":** " .. ctx.hearthstone
            end
            if ctx.xp and ctx.xpMax and ctx.xpMax > 0 then
                local xpStr = string.format("%d / %d (%.1f%%)", ctx.xp, ctx.xpMax, ctx.xpPercent or 0)
                if ctx.restedXP and ctx.restedXP > 0 then
                    xpStr = xpStr .. string.format(" | Rested: %d", ctx.restedXP)
                end
                lines[#lines + 1] = "- **" .. L.EXPORT_LABEL_XP .. ":** " .. xpStr
            end
            if ctx.moneyFormatted then
                lines[#lines + 1] = "- **" .. L.EXPORT_LABEL_GOLD .. ":** " .. ctx.moneyFormatted
            end
        end
        lines[#lines + 1] = ""

        -- Character Stats
        if data.stats then
            local statLines = {}
            local attrStr = FormatStatGroup(data.stats.attributes)
            if attrStr then
                statLines[#statLines + 1] = "- **" .. L.EXPORT_LABEL_ATTRIBUTES .. ":** " .. attrStr
            end
            local offStr = FormatStatGroup(data.stats.offense)
            if offStr then
                statLines[#statLines + 1] = "- **" .. L.EXPORT_LABEL_OFFENSE .. ":** " .. offStr
            end
            local spellStr = FormatStatGroup(data.stats.spell)
            if spellStr then
                statLines[#statLines + 1] = "- **" .. L.EXPORT_LABEL_SPELL .. ":** " .. spellStr
            end
            local defStr = FormatStatGroup(data.stats.defense)
            if defStr then
                statLines[#statLines + 1] = "- **" .. L.EXPORT_LABEL_DEFENSE .. ":** " .. defStr
            end
            local resStr = FormatStatGroup(data.stats.resistances)
            if resStr then
                statLines[#statLines + 1] = "- **" .. L.EXPORT_LABEL_RESISTANCES .. ":** " .. resStr
            end

            if #statLines > 0 or data.stats.restricted then
                lines[#lines + 1] = "## " .. L.EXPORT_SECTION_STATS
                for i = 1, #statLines do
                    lines[#lines + 1] = statLines[i]
                end
                if data.stats.restricted then
                    lines[#lines + 1] = "- *" .. L.EXPORT_STATS_RESTRICTED .. "*"
                end
                lines[#lines + 1] = ""
            end
        end
    end

    -- Class Skill / Talent Tree & Forever Legacy Trees (Full Mode)
    if isFull and data.talents then
        local ct = data.talents.classTalents
        if ct then
            lines[#lines + 1] = "## " .. L.EXPORT_SECTION_TALENTS
            if ct.groups and #ct.groups > 0 then
                local distParts = {}
                for i = 1, #ct.groups do
                    local g = ct.groups[i]
                    distParts[#distParts + 1] = string.format("%s (%d)", g.name, g.spent or 0)
                end
                lines[#lines + 1] = string.format("- **%s:** %s — %d spent",
                    L.EXPORT_TALENT_DISTRIBUTION, table.concat(distParts, " / "), ct.totalSpent or 0)
            end
            if (ct.unspent and ct.unspent > 0) or ct.hasUnspentFlag then
                local unspentText = (ct.unspent and ct.unspent > 0) and tostring(ct.unspent) or L.EXPORT_TALENT_UNSPENT_FLAG
                lines[#lines + 1] = "- **" .. L.EXPORT_TALENT_UNSPENT .. ":** " .. unspentText
            end
            local anyTalentsPrinted = false
            if ct.groups then
                for i = 1, #ct.groups do
                    local g = ct.groups[i]
                    if g.talents and #g.talents > 0 then
                        anyTalentsPrinted = true
                        local items = {}
                        for j = 1, #g.talents do
                            items[#items + 1] = FormatTalentEntry(g.talents[j])
                        end
                        lines[#lines + 1] = string.format("- **%s (%d):** %s", g.name, g.spent or 0, table.concat(items, ", "))
                    end
                end
            end
            if not anyTalentsPrinted then
                lines[#lines + 1] = "- " .. L.EXPORT_TALENT_NONE
            end
            if ct.importString and ct.importString ~= "" then
                lines[#lines + 1] = "- **" .. L.EXPORT_TALENT_IMPORT .. ":** `" .. ct.importString .. "`"
            end
            lines[#lines + 1] = ""
        end

        local leg = data.talents.legacy
        if leg and leg.available then
            lines[#lines + 1] = "## " .. L.EXPORT_SECTION_LEGACY
            if leg.renownLevel then
                local rText = "Level " .. tostring(leg.renownLevel)
                if leg.renownRepEarned and leg.renownRepThreshold and leg.renownRepThreshold > 0 then
                    rText = rText .. string.format(" (%d/%d)", leg.renownRepEarned, leg.renownRepThreshold)
                end
                lines[#lines + 1] = "- **" .. L.EXPORT_LEGACY_RENOWN .. ":** " .. rText
            end
            if (leg.totalSpent and leg.totalSpent > 0) or (leg.unspentPoints and leg.unspentPoints > 0) then
                lines[#lines + 1] = string.format("- **%s:** %d spent | %d unspent",
                    L.EXPORT_LEGACY_POINTS, leg.totalSpent or 0, leg.unspentPoints or 0)
            end
            local anyPerks = false
            if leg.trees then
                for i = 1, #leg.trees do
                    local tr = leg.trees[i]
                    if tr.perks and #tr.perks > 0 then
                        anyPerks = true
                        local perkList = {}
                        for j = 1, #tr.perks do
                            perkList[#perkList + 1] = FormatTalentEntry(tr.perks[j])
                        end
                        lines[#lines + 1] = string.format("- **%s (%d):** %s", tr.name, tr.spent or 0, table.concat(perkList, ", "))
                    end
                end
            end
            if not anyPerks then
                lines[#lines + 1] = "- " .. L.EXPORT_LEGACY_NONE
            end
            lines[#lines + 1] = ""
        end
    end

    -- Equipped Gear
    lines[#lines + 1] = "## " .. L.EXPORT_SECTION_GEAR
    if #data.equipment == 0 then
        lines[#lines + 1] = "- " .. L.EXPORT_NO_GEAR
    else
        for i = 1, #data.equipment do
            local item = data.equipment[i]
            if item.empty then
                lines[#lines + 1] = "- **" .. item.slotLabel .. ":** " .. L.EXPORT_LABEL_EMPTY
            else
                local tags = FormatItemMetaTags(item, includeItemIDs)
                local tagStr = (#tags > 0) and (" (" .. table.concat(tags, ", ") .. ")") or ""
                lines[#lines + 1] = "- **" .. item.slotLabel .. ":** " .. item.name .. tagStr

                if includeTooltips then
                    if item.details and #item.details > 0 then
                        lines[#lines + 1] = "  - " .. table.concat(item.details, " | ")
                    end
                    if item.enchants and #item.enchants > 0 then
                        for j = 1, #item.enchants do
                            lines[#lines + 1] = "  - " .. item.enchants[j]
                        end
                    end
                    if item.gems and #item.gems > 0 then
                        lines[#lines + 1] = "  - " .. L.EXPORT_LABEL_GEMS .. ": " .. table.concat(item.gems, ", ")
                    end
                    if item.effects and #item.effects > 0 then
                        for j = 1, #item.effects do
                            lines[#lines + 1] = "  - " .. item.effects[j]
                        end
                    end
                    if item.setName then
                        lines[#lines + 1] = "  - *" .. string.format(L.EXPORT_LABEL_SET_TAG, item.setName, item.setEquipped or 0, item.setTotal or 0) .. "*"
                    end
                end
            end
        end
    end

    if includeTooltips and data.sets and #data.sets > 0 then
        lines[#lines + 1] = ""
        lines[#lines + 1] = "## " .. L.EXPORT_SECTION_SETS
        for i = 1, #data.sets do
            local s = data.sets[i]
            lines[#lines + 1] = string.format("- **%s (%d/%d)**", s.name, s.equipped or 0, s.total or 0)
            for j = 1, #s.bonuses do
                local b = s.bonuses[j]
                local stateLabel = b.active and L.EXPORT_SET_ACTIVE or L.EXPORT_SET_INACTIVE
                lines[#lines + 1] = string.format("  - [%s] %s", stateLabel, b.text)
            end
        end
    end

    -- Professions & Skills (Full Mode)
    if isFull and data.progression and data.progression.skills and data.progression.skills.categories and #data.progression.skills.categories > 0 then
        lines[#lines + 1] = ""
        lines[#lines + 1] = "## " .. L.EXPORT_SECTION_SKILLS
        for i = 1, #data.progression.skills.categories do
            local cat = data.progression.skills.categories[i]
            local parts = {}
            for j = 1, #cat.skills do
                local sk = cat.skills[j]
                local rankStr = (sk.maxRank and sk.maxRank > 0)
                    and string.format("%d/%d", sk.rank, sk.maxRank)
                    or tostring(sk.rank)
                if sk.modifier and sk.modifier > 0 then
                    rankStr = rankStr .. string.format(" (+%d)", sk.modifier)
                end
                parts[#parts + 1] = string.format("%s (%s)", sk.name, rankStr)
            end
            lines[#lines + 1] = "- **" .. cat.name .. ":** " .. table.concat(parts, ", ")
        end
    end

    -- Reputations (Full Mode)
    if isFull and data.progression and data.progression.reputations and #data.progression.reputations > 0 then
        lines[#lines + 1] = ""
        lines[#lines + 1] = "## " .. L.EXPORT_SECTION_REPUTATIONS
        for i = 1, #data.progression.reputations do
            local rep = data.progression.reputations[i]
            if rep.atMax or not rep.max or rep.max <= 0 then
                lines[#lines + 1] = string.format("- **%s:** %s", rep.name, rep.standing)
            else
                lines[#lines + 1] = string.format("- **%s:** %s (%d/%d)", rep.name, rep.standing, rep.current or 0, rep.max)
            end
        end
    end

    -- Currencies & Instance Lockouts (Full Mode)
    if isFull and data.progression then
        if data.progression.currencies and #data.progression.currencies > 0 then
            lines[#lines + 1] = ""
            lines[#lines + 1] = "## " .. L.EXPORT_SECTION_CURRENCIES
            local cParts = {}
            for i = 1, #data.progression.currencies do
                local c = data.progression.currencies[i]
                if c.maxQuantity and c.maxQuantity > 0 then
                    cParts[#cParts + 1] = string.format("%s: %d/%d", c.name, c.quantity, c.maxQuantity)
                else
                    cParts[#cParts + 1] = string.format("%s: %d", c.name, c.quantity)
                end
            end
            lines[#lines + 1] = "- " .. table.concat(cParts, " | ")
        end

        if data.progression.lockouts and #data.progression.lockouts > 0 then
            lines[#lines + 1] = ""
            lines[#lines + 1] = "## " .. L.EXPORT_SECTION_LOCKOUTS
            for i = 1, #data.progression.lockouts do
                local lk = data.progression.lockouts[i]
                local diff = lk.difficulty and (" (" .. lk.difficulty .. ")") or ""
                local meta = {}
                if lk.numEncounters and lk.numEncounters > 0 then
                    meta[#meta + 1] = string.format(L.EXPORT_LOCKOUT_BOSSES_FMT, lk.encounterProgress or 0, lk.numEncounters)
                end
                if lk.resetFormatted then
                    meta[#meta + 1] = string.format(L.EXPORT_LOCKOUT_RESETS_FMT, lk.resetFormatted)
                end
                if lk.extended then
                    meta[#meta + 1] = L.EXPORT_LOCKOUT_EXTENDED
                end
                lines[#lines + 1] = string.format("- **%s%s:** %s", lk.name, diff, table.concat(meta, ", "))
            end
        end
    end

    -- Quests (Full Mode)
    if isFull and data.quests then
        -- Active Quest Log
        if data.quests.active ~= nil then
            lines[#lines + 1] = ""
            lines[#lines + 1] = string.format("## %s (%d)", L.EXPORT_SECTION_ACTIVE_QUESTS, #data.quests.active)
            if #data.quests.active == 0 then
                lines[#lines + 1] = "- " .. L.EXPORT_QUEST_NONE_ACTIVE
            else
                local lastHeader = nil
                for i = 1, #data.quests.active do
                    local q = data.quests.active[i]
                    if q.header ~= lastHeader then
                        lastHeader = q.header
                        lines[#lines + 1] = "### " .. lastHeader
                    end
                    local lvTag = q.level and string.format("[Lv %d] ", q.level) or ""
                    local tags = FormatQuestTags(q)
                    local tagStr = (#tags > 0) and (" [" .. table.concat(tags, ", ") .. "]") or ""
                    lines[#lines + 1] = string.format("- **%s%s** (ID: %d)%s", lvTag, q.title, q.questID, tagStr)
                    if q.objectives and #q.objectives > 0 then
                        for j = 1, #q.objectives do
                            local obj = q.objectives[j]
                            local mark = obj.finished and "[x]" or "[ ]"
                            lines[#lines + 1] = string.format("  - %s %s", mark, obj.text)
                        end
                    end
                end
            end
        end

        -- Available / Uncompleted Quests & Zone Storyline
        if data.quests.availableData then
            local av = data.quests.availableData
            lines[#lines + 1] = ""
            lines[#lines + 1] = "## " .. L.EXPORT_SECTION_AVAILABLE_QUESTS
            lines[#lines + 1] = "*" .. L.EXPORT_QUEST_AVAILABLE_NOTE .. "*"

            if av.zoneStory then
                local zs = av.zoneStory
                local zTitle = zs.title or av.currentMapName or "Zone"
                lines[#lines + 1] = string.format("- **%s (%s — %d/%d):**",
                    L.EXPORT_QUEST_ZONE_STORY, zTitle, zs.completedCount or 0, zs.totalCount or 0)
                for i = 1, #zs.chapters do
                    local ch = zs.chapters[i]
                    lines[#lines + 1] = string.format("  - [%s] %s", ch.completed and "x" or " ", ch.name)
                end
            end

            if av.available and #av.available > 0 then
                local lastZone = nil
                for i = 1, #av.available do
                    local q = av.available[i]
                    if q.zoneName ~= lastZone then
                        lastZone = q.zoneName
                        lines[#lines + 1] = "### " .. (lastZone or "Unknown Zone")
                    end
                    local qlPrefix = q.questLineName and (q.questLineName .. ": ") or ""
                    local tags = FormatQuestTags(q)
                    local tagStr = (#tags > 0) and (" [" .. table.concat(tags, ", ") .. "]") or ""
                    lines[#lines + 1] = string.format("- %s%s (ID: %d)%s", qlPrefix, q.questName, q.questID, tagStr)
                end
            else
                lines[#lines + 1] = "- " .. L.EXPORT_QUEST_AVAILABLE_NONE
            end

            if av.taskQuests and #av.taskQuests > 0 then
                lines[#lines + 1] = "### " .. L.EXPORT_QUEST_TASKS_LABEL
                for i = 1, #av.taskQuests do
                    local tq = av.taskQuests[i]
                    local dTag = tq.isDaily and (" [" .. L.EXPORT_QUEST_TAG_DAILY .. "]") or ""
                    lines[#lines + 1] = string.format("- %s (ID: %d)%s", tq.title, tq.questID, dTag)
                end
            end
        end

        -- All Completed Quests
        if data.quests.completed then
            local comp = data.quests.completed
            lines[#lines + 1] = ""
            lines[#lines + 1] = string.format("## %s (%d)", L.EXPORT_SECTION_COMPLETED_QUESTS, comp.count or 0)
            if not comp.ids or #comp.ids == 0 then
                lines[#lines + 1] = "- " .. L.EXPORT_QUEST_COMPLETED_NONE
            else
                lines[#lines + 1] = string.format(L.EXPORT_QUEST_COMPLETED_TOTAL_FMT, comp.count)
                local wrapped = FormatWrappedIDList(comp.ids, 20, "")
                for i = 1, #wrapped do
                    lines[#lines + 1] = wrapped[i]
                end
            end
        end
    end

    return table.concat(lines, "\n")
end

--------------------------------------------------------------------------------
-- 2. Compact Plain Text (Minimal tokens)
--------------------------------------------------------------------------------
function Formatters.FormatCompact(data, opts)
    opts = opts or ns.db or ns.DEFAULTS
    local isFull = (data.scope ~= "gear")
    local includeSummary = opts.includeCharacterSummary ~= false
    local includeTooltips = opts.includeTooltipDetails ~= false
    local includeItemIDs = opts.includeItemIDs == true
    local ctx = data.progression and data.progression.context or nil

    local lines = {}

    if includeSummary and data.character then
        local char = data.character
        local headerParts = {}
        local fullName = char.name or "Unknown"
        if char.realm and char.realm ~= "" then
            fullName = fullName .. "-" .. char.realm
        end
        headerParts[#headerParts + 1] = fullName
        local headline = FormatCharacterHeadline(char)
        if headline ~= "" then
            headerParts[#headerParts + 1] = headline
        end
        if char.avgItemLevel then
            headerParts[#headerParts + 1] = string.format("Avg %s", string.format(L.EXPORT_ILVL_FMT, math.floor(char.avgItemLevel + 0.5)))
        end
        lines[#lines + 1] = table.concat(headerParts, " | ")

        if isFull and ctx then
            local ctxParts = {}
            local locStr = FormatLocationLine(ctx)
            if locStr then
                ctxParts[#ctxParts + 1] = "Loc: " .. locStr
            end
            if ctx.hearthstone then
                ctxParts[#ctxParts + 1] = "Hearth: " .. ctx.hearthstone
            end
            if ctx.xp and ctx.xpMax and ctx.xpMax > 0 then
                ctxParts[#ctxParts + 1] = string.format("XP: %d/%d (%.1f%%)", ctx.xp, ctx.xpMax, ctx.xpPercent or 0)
            end
            if ctx.moneyFormatted then
                ctxParts[#ctxParts + 1] = "Money: " .. ctx.moneyFormatted
            end
            if #ctxParts > 0 then
                lines[#lines + 1] = table.concat(ctxParts, " | ")
            end
        end

        if data.stats then
            local compactStats = {}
            local groups = { data.stats.attributes, data.stats.offense, data.stats.spell, data.stats.defense, data.stats.resistances }
            for g = 1, #groups do
                local grp = groups[g]
                if grp then
                    for j = 1, #grp do
                        local e = grp[j]
                        compactStats[#compactStats + 1] = string.format("%s %s%s%s", e.label, e.prefix or "", tostring(e.value), e.suffix or "")
                    end
                end
            end
            if #compactStats > 0 then
                lines[#lines + 1] = "Stats: " .. table.concat(compactStats, ", ")
            end
        end
        lines[#lines + 1] = ""
    end

    -- Talents & Legacy (Compact)
    if isFull and data.talents then
        local ct = data.talents.classTalents
        if ct then
            lines[#lines + 1] = "[" .. L.EXPORT_SECTION_TALENTS .. "]"
            if ct.groups and #ct.groups > 0 then
                local dist = {}
                for i = 1, #ct.groups do
                    dist[#dist + 1] = string.format("%s %d", ct.groups[i].name, ct.groups[i].spent or 0)
                end
                local unspentSuffix = (ct.unspent and ct.unspent > 0) and string.format(" (Unspent: %d)", ct.unspent) or ""
                lines[#lines + 1] = "Split: " .. table.concat(dist, " / ") .. unspentSuffix
                for i = 1, #ct.groups do
                    local g = ct.groups[i]
                    if g.talents and #g.talents > 0 then
                        local list = {}
                        for j = 1, #g.talents do
                            list[#list + 1] = FormatTalentEntry(g.talents[j])
                        end
                        lines[#lines + 1] = g.name .. ": " .. table.concat(list, ", ")
                    end
                end
            else
                lines[#lines + 1] = L.EXPORT_TALENT_NONE
            end
            lines[#lines + 1] = ""
        end

        local leg = data.talents.legacy
        if leg and leg.available then
            lines[#lines + 1] = "[" .. L.EXPORT_SECTION_LEGACY .. "]"
            local header = {}
            if leg.renownLevel then
                header[#header + 1] = "Renown " .. tostring(leg.renownLevel)
            end
            header[#header + 1] = string.format("Points: %d spent / %d unspent", leg.totalSpent or 0, leg.unspentPoints or 0)
            lines[#lines + 1] = table.concat(header, " | ")
            if leg.trees then
                for i = 1, #leg.trees do
                    local tr = leg.trees[i]
                    if tr.perks and #tr.perks > 0 then
                        local plist = {}
                        for j = 1, #tr.perks do
                            plist[#plist + 1] = FormatTalentEntry(tr.perks[j])
                        end
                        lines[#lines + 1] = tr.name .. ": " .. table.concat(plist, ", ")
                    end
                end
            end
            lines[#lines + 1] = ""
        end
    end

    -- Equipped Gear
    lines[#lines + 1] = "[" .. L.EXPORT_SECTION_GEAR .. "]"
    if #data.equipment == 0 then
        lines[#lines + 1] = L.EXPORT_NO_GEAR
    else
        for i = 1, #data.equipment do
            local item = data.equipment[i]
            if item.empty then
                lines[#lines + 1] = item.slotLabel .. ": " .. L.EXPORT_LABEL_EMPTY
            else
                local tags = FormatItemMetaTags(item, includeItemIDs)
                local tagStr = (#tags > 0) and (" (" .. table.concat(tags, ", ") .. ")") or ""
                local extra = {}
                if includeTooltips then
                    for j = 1, #(item.details or {}) do
                        extra[#extra + 1] = item.details[j]
                    end
                    for j = 1, #(item.enchants or {}) do
                        extra[#extra + 1] = item.enchants[j]
                    end
                    if item.gems and #item.gems > 0 then
                        extra[#extra + 1] = L.EXPORT_LABEL_GEMS .. ": " .. table.concat(item.gems, ", ")
                    end
                    for j = 1, #(item.effects or {}) do
                        extra[#extra + 1] = item.effects[j]
                    end
                    if item.setName then
                        extra[#extra + 1] = string.format("[%s %d/%d]", item.setName, item.setEquipped or 0, item.setTotal or 0)
                    end
                end
                local suffix = (#extra > 0) and (" — " .. table.concat(extra, "; ")) or ""
                lines[#lines + 1] = item.slotLabel .. ": " .. item.name .. tagStr .. suffix
            end
        end
    end

    if includeTooltips and data.sets and #data.sets > 0 then
        lines[#lines + 1] = ""
        lines[#lines + 1] = "[" .. L.EXPORT_SECTION_SETS .. "]"
        for i = 1, #data.sets do
            local s = data.sets[i]
            local bonusParts = {}
            for j = 1, #s.bonuses do
                local b = s.bonuses[j]
                if b.active then
                    bonusParts[#bonusParts + 1] = b.text
                end
            end
            if #bonusParts > 0 then
                lines[#lines + 1] = string.format("%s (%d/%d): %s", s.name, s.equipped or 0, s.total or 0, table.concat(bonusParts, " | "))
            end
        end
    end

    -- Professions, Reputations, Currencies, Lockouts (Compact)
    if isFull and data.progression then
        if data.progression.skills and data.progression.skills.categories and #data.progression.skills.categories > 0 then
            lines[#lines + 1] = ""
            lines[#lines + 1] = "[" .. L.EXPORT_SECTION_SKILLS .. "]"
            for i = 1, #data.progression.skills.categories do
                local cat = data.progression.skills.categories[i]
                local parts = {}
                for j = 1, #cat.skills do
                    local sk = cat.skills[j]
                    parts[#parts + 1] = string.format("%s %d/%d", sk.name, sk.rank, sk.maxRank)
                end
                lines[#lines + 1] = cat.name .. ": " .. table.concat(parts, ", ")
            end
        end

        if data.progression.reputations and #data.progression.reputations > 0 then
            lines[#lines + 1] = ""
            lines[#lines + 1] = "[" .. L.EXPORT_SECTION_REPUTATIONS .. "]"
            local rParts = {}
            for i = 1, #data.progression.reputations do
                local rep = data.progression.reputations[i]
                if rep.atMax or not rep.max or rep.max <= 0 then
                    rParts[#rParts + 1] = string.format("%s (%s)", rep.name, rep.standing)
                else
                    rParts[#rParts + 1] = string.format("%s (%s %d/%d)", rep.name, rep.standing, rep.current or 0, rep.max)
                end
            end
            lines[#lines + 1] = table.concat(rParts, " | ")
        end

        if data.progression.currencies and #data.progression.currencies > 0 then
            lines[#lines + 1] = ""
            lines[#lines + 1] = "[" .. L.EXPORT_SECTION_CURRENCIES .. "]"
            local cParts = {}
            for i = 1, #data.progression.currencies do
                local c = data.progression.currencies[i]
                cParts[#cParts + 1] = string.format("%s: %d", c.name, c.quantity)
            end
            lines[#lines + 1] = table.concat(cParts, ", ")
        end

        if data.progression.lockouts and #data.progression.lockouts > 0 then
            lines[#lines + 1] = ""
            lines[#lines + 1] = "[" .. L.EXPORT_SECTION_LOCKOUTS .. "]"
            for i = 1, #data.progression.lockouts do
                local lk = data.progression.lockouts[i]
                lines[#lines + 1] = string.format("%s (%s): %d/%d (%s)",
                    lk.name, lk.difficulty or "", lk.encounterProgress or 0, lk.numEncounters or 0, lk.resetFormatted or "")
            end
        end
    end

    -- Quests (Compact)
    if isFull and data.quests then
        if data.quests.active ~= nil then
            lines[#lines + 1] = ""
            lines[#lines + 1] = string.format("[%s: %d]", L.EXPORT_SECTION_ACTIVE_QUESTS, #data.quests.active)
            if #data.quests.active == 0 then
                lines[#lines + 1] = L.EXPORT_QUEST_NONE_ACTIVE
            else
                for i = 1, #data.quests.active do
                    local q = data.quests.active[i]
                    local tags = FormatQuestTags(q)
                    local tagStr = (#tags > 0) and (" [" .. table.concat(tags, ",") .. "]") or ""
                    local objParts = {}
                    for j = 1, #(q.objectives or {}) do
                        local obj = q.objectives[j]
                        objParts[#objParts + 1] = (obj.finished and "[Done] " or "") .. obj.text
                    end
                    local objStr = (#objParts > 0) and (" — " .. table.concat(objParts, "; ")) or ""
                    lines[#lines + 1] = string.format("[%s] Lv%s %s (ID:%d)%s%s",
                        q.header, tostring(q.level or "?"), q.title, q.questID, tagStr, objStr)
                end
            end
        end

        if data.quests.availableData then
            local av = data.quests.availableData
            lines[#lines + 1] = ""
            lines[#lines + 1] = "[" .. L.EXPORT_SECTION_AVAILABLE_QUESTS .. "]"
            if av.zoneStory then
                local chParts = {}
                for i = 1, #av.zoneStory.chapters do
                    local ch = av.zoneStory.chapters[i]
                    chParts[#chParts + 1] = (ch.completed and "[x] " or "[ ] ") .. ch.name
                end
                lines[#lines + 1] = string.format("Zone Story (%d/%d): %s",
                    av.zoneStory.completedCount or 0, av.zoneStory.totalCount or 0, table.concat(chParts, ", "))
            end
            if av.available and #av.available > 0 then
                for i = 1, #av.available do
                    local q = av.available[i]
                    lines[#lines + 1] = string.format("[%s] %s (ID:%d)", q.zoneName or "?", q.questName, q.questID)
                end
            else
                lines[#lines + 1] = L.EXPORT_QUEST_AVAILABLE_NONE
            end
        end

        if data.quests.completed then
            local comp = data.quests.completed
            lines[#lines + 1] = ""
            lines[#lines + 1] = string.format("[%s: %d]", L.EXPORT_SECTION_COMPLETED_QUESTS, comp.count or 0)
            if comp.ids and #comp.ids > 0 then
                local wrapped = FormatWrappedIDList(comp.ids, 25, "")
                for i = 1, #wrapped do
                    lines[#lines + 1] = wrapped[i]
                end
            end
        end
    end

    return table.concat(lines, "\n")
end

--------------------------------------------------------------------------------
-- 3. JSON Serializer (Clean, dependency-free, Lua 5.1 safe)
--------------------------------------------------------------------------------
local JSON_ESCAPE = {
    ["\\"] = "\\\\",
    ["\""] = "\\\"",
    ["\b"] = "\\b",
    ["\f"] = "\\f",
    ["\n"] = "\\n",
    ["\r"] = "\\r",
    ["\t"] = "\\t",
}

local function EscapeJSONString(str)
    local escaped = tostring(str):gsub('[\\"\b\f\n\r\t]', JSON_ESCAPE)
    escaped = escaped:gsub("[%z\1-\31]", function(c)
        return string.format("\\u%04x", string.byte(c))
    end)
    return '"' .. escaped .. '"'
end

local function IsArray(tbl)
    local count = 0
    for k in pairs(tbl) do
        if type(k) ~= "number" or k < 1 or math.floor(k) ~= k then
            return false
        end
        count = count + 1
    end
    return count == #tbl
end

local function IsNumericArray(tbl)
    if #tbl == 0 then
        return false
    end
    for i = 1, #tbl do
        if type(tbl[i]) ~= "number" then
            return false
        end
    end
    return true
end

local function EncodeJSON(value, indent, keyOrder)
    local t = type(value)
    if value == nil then
        return "null"
    elseif t == "boolean" then
        return value and "true" or "false"
    elseif t == "number" then
        if value ~= value or value == math.huge or value == -math.huge then
            return "null"
        end
        return tostring(value)
    elseif t == "string" then
        return EscapeJSONString(value)
    elseif t == "table" then
        local pad = string.rep("  ", indent)
        local childPad = string.rep("  ", indent + 1)
        if IsArray(value) then
            if #value == 0 then
                return "[]"
            end
            -- Compactly wrap pure numeric arrays (e.g. completedQuestIDs) for fast EditBox rendering
            if IsNumericArray(value) then
                local lines = FormatWrappedIDList(value, 25, childPad)
                return "[\n" .. table.concat(lines, "\n") .. "\n" .. pad .. "]"
            end
            local items = {}
            for i = 1, #value do
                items[#items + 1] = childPad .. EncodeJSON(value[i], indent + 1)
            end
            return "[\n" .. table.concat(items, ",\n") .. "\n" .. pad .. "]"
        else
            local keys = {}
            local seen = {}
            if keyOrder then
                for i = 1, #keyOrder do
                    local k = keyOrder[i]
                    if value[k] ~= nil then
                        keys[#keys + 1] = k
                        seen[k] = true
                    end
                end
            end
            local rest = {}
            for k in pairs(value) do
                if not seen[k] then
                    rest[#rest + 1] = tostring(k)
                end
            end
            table.sort(rest)
            for i = 1, #rest do
                keys[#keys + 1] = rest[i]
            end
            if #keys == 0 then
                return "{}"
            end
            local pairsOut = {}
            for i = 1, #keys do
                local k = keys[i]
                pairsOut[#pairsOut + 1] = childPad .. EscapeJSONString(k) .. ": " .. EncodeJSON(value[k], indent + 1)
            end
            return "{\n" .. table.concat(pairsOut, ",\n") .. "\n" .. pad .. "}"
        end
    end
    return "null"
end

local function StatsGroupToMap(entries)
    local out = {}
    if not entries then
        return out
    end
    for i = 1, #entries do
        local e = entries[i]
        out[e.key] = e.value
    end
    return out
end

function Formatters.FormatJSON(data, opts)
    opts = opts or ns.db or ns.DEFAULTS
    local isFull = (data.scope ~= "gear")
    local includeSummary = opts.includeCharacterSummary ~= false
    local includeTooltips = opts.includeTooltipDetails ~= false
    local includeItemIDs = opts.includeItemIDs == true
    local ctx = data.progression and data.progression.context or nil

    local root = {
        addon = "GearCopy",
        game = "WoW Forever",
        version = ns.VERSION,
        scope = isFull and "full" or "gear",
    }

    if includeSummary and data.character then
        local charObj = {
            name = data.character.name,
            realm = data.character.realm,
            level = data.character.level,
            race = data.character.race,
            class = data.character.className,
            spec = data.character.spec,
            role = data.character.role,
            faction = data.character.faction,
            averageItemLevel = data.character.avgItemLevel,
        }
        if isFull and ctx then
            charObj.guild = ctx.guildName
            charObj.zone = ctx.zone
            charObj.subZone = ctx.subZone
            charObj.mapID = ctx.mapID
            charObj.hearthstone = ctx.hearthstone
            charObj.xp = ctx.xp
            charObj.xpMax = ctx.xpMax
            charObj.restedXP = ctx.restedXP
            charObj.money = ctx.moneyFormatted
        end
        root.character = charObj

        if data.stats then
            root.stats = {
                attributes = StatsGroupToMap(data.stats.attributes),
                offense = StatsGroupToMap(data.stats.offense),
                spell = StatsGroupToMap(data.stats.spell),
                defense = StatsGroupToMap(data.stats.defense),
                resistances = StatsGroupToMap(data.stats.resistances),
                restrictedInCombat = data.stats.restricted or false,
            }
        end
    end

    if isFull and data.talents then
        local ct = data.talents.classTalents
        if ct then
            local groupsOut = {}
            for i = 1, #(ct.groups or {}) do
                local g = ct.groups[i]
                local tList = {}
                for j = 1, #(g.talents or {}) do
                    local t = g.talents[j]
                    tList[#tList + 1] = {
                        name = t.name,
                        rank = t.rank,
                        maxRanks = t.maxRanks,
                        spellID = t.spellID,
                    }
                end
                groupsOut[#groupsOut + 1] = {
                    name = g.name,
                    spent = g.spent,
                    talents = tList,
                }
            end
            root.talents = {
                totalSpent = ct.totalSpent,
                unspent = ct.unspent,
                hasUnspentPoints = (ct.unspent and ct.unspent > 0) or ct.hasUnspentFlag or false,
                importString = ct.importString,
                branches = groupsOut,
            }
        end

        local leg = data.talents.legacy
        if leg and leg.available then
            local treesOut = {}
            for i = 1, #(leg.trees or {}) do
                local tr = leg.trees[i]
                local pList = {}
                for j = 1, #(tr.perks or {}) do
                    local p = tr.perks[j]
                    pList[#pList + 1] = {
                        name = p.name,
                        rank = p.rank,
                        maxRanks = p.maxRanks,
                    }
                end
                treesOut[#treesOut + 1] = {
                    name = tr.name,
                    treeID = tr.treeID,
                    spent = tr.spent,
                    perks = pList,
                }
            end
            root.legacy = {
                renownLevel = leg.renownLevel,
                renownReputationEarned = leg.renownRepEarned,
                renownLevelThreshold = leg.renownRepThreshold,
                pointsSpent = leg.totalSpent,
                pointsUnspent = leg.unspentPoints,
                trees = treesOut,
            }
        end
    end

    local eqOut = {}
    for i = 1, #data.equipment do
        local item = data.equipment[i]
        if item.empty then
            eqOut[#eqOut + 1] = {
                slot = item.slotLabel,
                slotKey = item.slotKey,
                empty = true,
            }
        else
            local rec = {
                slot = item.slotLabel,
                slotKey = item.slotKey,
                name = item.name,
                itemLevel = item.itemLevel,
                quality = item.qualityLabel,
                subType = item.subType,
            }
            if includeItemIDs then
                rec.itemID = item.itemID
            end
            if includeTooltips then
                if item.details and #item.details > 0 then
                    rec.stats = item.details
                end
                if item.enchants and #item.enchants > 0 then
                    rec.enchants = item.enchants
                end
                if item.gems and #item.gems > 0 then
                    rec.gems = item.gems
                end
                if item.effects and #item.effects > 0 then
                    rec.effects = item.effects
                end
                if item.setName then
                    rec.set = item.setName
                end
            end
            eqOut[#eqOut + 1] = rec
        end
    end
    root.equipment = eqOut

    if includeTooltips and data.sets and #data.sets > 0 then
        local setsOut = {}
        for i = 1, #data.sets do
            local s = data.sets[i]
            local bonusesOut = {}
            for j = 1, #s.bonuses do
                bonusesOut[#bonusesOut + 1] = {
                    active = s.bonuses[j].active,
                    text = s.bonuses[j].text,
                }
            end
            setsOut[#setsOut + 1] = {
                name = s.name,
                equipped = s.equipped,
                total = s.total,
                bonuses = bonusesOut,
            }
        end
        root.sets = setsOut
    end

    if isFull and data.progression then
        if data.progression.skills and data.progression.skills.categories and #data.progression.skills.categories > 0 then
            root.skills = data.progression.skills.categories
        end
        if data.progression.reputations and #data.progression.reputations > 0 then
            root.reputations = data.progression.reputations
        end
        if data.progression.currencies and #data.progression.currencies > 0 then
            root.currencies = data.progression.currencies
        end
        if data.progression.lockouts and #data.progression.lockouts > 0 then
            root.lockouts = data.progression.lockouts
        end
    end

    if isFull and data.quests then
        local qObj = {}
        if data.quests.active ~= nil then
            qObj.active = data.quests.active
        end
        if data.quests.availableData then
            qObj.availableOnMaps = {
                currentMapID = data.quests.availableData.currentMapID,
                currentMapName = data.quests.availableData.currentMapName,
                scannedZonesCount = data.quests.availableData.scannedZonesCount,
                zoneStory = data.quests.availableData.zoneStory,
                availableQuests = data.quests.availableData.available,
                taskQuests = data.quests.availableData.taskQuests,
            }
        end
        if data.quests.completed then
            qObj.completedCount = data.quests.completed.count
            qObj.completedQuestIDs = data.quests.completed.ids
        end
        root.quests = qObj
    end

    return EncodeJSON(root, 0, {
        "addon", "game", "version", "scope",
        "character", "stats", "talents", "legacy",
        "equipment", "sets", "skills", "reputations",
        "currencies", "lockouts", "quests",
    })
end

function Formatters.Format(data, formatName, opts)
    local fmt = formatName or (opts and opts.format) or (ns.db and ns.db.format) or "markdown"
    if fmt == "compact" then
        return Formatters.FormatCompact(data, opts)
    elseif fmt == "json" then
        return Formatters.FormatJSON(data, opts)
    else
        return Formatters.FormatMarkdown(data, opts)
    end
end
