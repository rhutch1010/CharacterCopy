local _, ns = ...
local L = ns.L

local GearCollector = {}
ns.GearCollector = GearCollector

-- Ordered equipment slots for clean AI consumption.
local EQUIPMENT_SLOTS = {
    { id = 1,  key = "head",     labelKey = "SLOT_HEAD",     cosmetic = false },
    { id = 2,  key = "neck",     labelKey = "SLOT_NECK",     cosmetic = false },
    { id = 3,  key = "shoulder", labelKey = "SLOT_SHOULDER", cosmetic = false },
    { id = 15, key = "back",     labelKey = "SLOT_BACK",     cosmetic = false },
    { id = 5,  key = "chest",    labelKey = "SLOT_CHEST",    cosmetic = false },
    { id = 9,  key = "wrist",    labelKey = "SLOT_WRIST",    cosmetic = false },
    { id = 10, key = "hands",    labelKey = "SLOT_HANDS",    cosmetic = false },
    { id = 6,  key = "waist",    labelKey = "SLOT_WAIST",    cosmetic = false },
    { id = 7,  key = "legs",     labelKey = "SLOT_LEGS",     cosmetic = false },
    { id = 8,  key = "feet",     labelKey = "SLOT_FEET",     cosmetic = false },
    { id = 11, key = "finger1",  labelKey = "SLOT_FINGER1",  cosmetic = false },
    { id = 12, key = "finger2",  labelKey = "SLOT_FINGER2",  cosmetic = false },
    { id = 13, key = "trinket1", labelKey = "SLOT_TRINKET1", cosmetic = false },
    { id = 14, key = "trinket2", labelKey = "SLOT_TRINKET2", cosmetic = false },
    { id = 16, key = "mainhand", labelKey = "SLOT_MAINHAND", cosmetic = false },
    { id = 17, key = "offhand",  labelKey = "SLOT_OFFHAND",  cosmetic = false },
    { id = 18, key = "ranged",   labelKey = "SLOT_RANGED",   cosmetic = false, optionalRanged = true },
    { id = 4,  key = "shirt",    labelKey = "SLOT_SHIRT",    cosmetic = true  },
    { id = 19, key = "tabard",   labelKey = "SLOT_TABARD",   cosmetic = true  },
}

local QUALITY_KEYS = {
    [0] = "QUALITY_0",
    [1] = "QUALITY_1",
    [2] = "QUALITY_2",
    [3] = "QUALITY_3",
    [4] = "QUALITY_4",
    [5] = "QUALITY_5",
    [6] = "QUALITY_6",
    [7] = "QUALITY_7",
}

local scanTooltip
local function GetScanTooltip()
    if not scanTooltip then
        scanTooltip = CreateFrame("GameTooltip", "GearCopyScanTooltip", nil, "GameTooltipTemplate")
        scanTooltip:SetOwner(WorldFrame, "ANCHOR_NONE")
    end
    return scanTooltip
end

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

local function RoundNumber(val, decimals)
    if not val then
        return nil
    end
    local mult = 10 ^ (decimals or 0)
    return math.floor(val * mult + 0.5) / mult
end

local function IsGreenColor(color)
    if not ns.IsReadableTable(color) then
        return false
    end
    local r = SafeNumber(color.r)
    local g = SafeNumber(color.g)
    local b = SafeNumber(color.b)
    if not (r and g and b) then
        return false
    end
    return g >= 0.80 and r <= 0.25 and b <= 0.25
end

local function IsGreyColor(color)
    if not ns.IsReadableTable(color) then
        return false
    end
    local r = SafeNumber(color.r)
    local g = SafeNumber(color.g)
    local b = SafeNumber(color.b)
    if not (r and g and b) then
        return false
    end
    return r >= 0.40 and r <= 0.65 and g >= 0.40 and g <= 0.65 and b >= 0.40 and b <= 0.65
end

local function ShouldSkipTooltipLine(text, itemName, slotLabel, itemSubType)
    if text == "" then
        return true
    end
    if itemName and text == itemName then
        return true
    end
    -- Skip non-gameplay boilerplate lines to keep AI context focused
    if text == "Soulbound"
        or text == "Binds when equipped"
        or text == "Binds when picked up"
        or text == "Binds to Warband until equipped"
        or text == "Warbound"
        or text == "Unique"
        or text == "Unique-Equipped"
        or text == "Transmogrified to:" then
        return true
    end
    if text:match("^Item Level %d+") then
        return true
    end
    if text:match("^Durability %d+%s*/%s*%d+") then
        return true
    end
    if text:match("^Sell Price:") then
        return true
    end
    if text:match("^Requires Level %d+") then
        return true
    end
    if text:match("^Classes:") then
        return true
    end
    if text:match("^Races:") then
        return true
    end
    if text:match("^<Made by ") or text:match("^<Shift ") or text:match("^<Right Click") or text:match("^<Left Click") then
        return true
    end
    if text:match("^Transmogrified to:") then
        return true
    end
    -- Skip redundant slot/subtype line like "Head | Plate" when it has no stats
    if slotLabel and itemSubType and (text == slotLabel or text == itemSubType or text == (slotLabel .. " | " .. itemSubType)) then
        return true
    end
    return false
end

local function ExtractRawTooltipLines(slotID)
    local rawLines = {}

    -- Preferred path: Forever C_TooltipInfo.GetInventoryItem
    if C_TooltipInfo and C_TooltipInfo.GetInventoryItem then
        local data = C_TooltipInfo.GetInventoryItem("player", slotID)
        if ns.IsReadableTable(data) then
            if TooltipUtil and TooltipUtil.SurfaceArgs then
                TooltipUtil.SurfaceArgs(data)
            end
            if ns.IsReadableTable(data.lines) then
                for i = 1, #data.lines do
                    local line = data.lines[i]
                    if ns.IsReadableTable(line) then
                        if TooltipUtil and TooltipUtil.SurfaceArgs then
                            TooltipUtil.SurfaceArgs(line)
                        end
                        local left = ns.CleanWoWText(line.leftText)
                        local right = ns.CleanWoWText(line.rightText)
                        local color = ns.IsReadableTable(line.leftColor) and {
                            r = SafeNumber(line.leftColor.r),
                            g = SafeNumber(line.leftColor.g),
                            b = SafeNumber(line.leftColor.b),
                        } or nil
                        if left ~= "" or right ~= "" then
                            rawLines[#rawLines + 1] = {
                                index = i,
                                left = left,
                                right = right,
                                color = color,
                            }
                        end
                    end
                end
            end
        end
    end

    -- Fallback path: Private hidden GameTooltip scanner (e.g., if C_TooltipInfo returned nothing)
    if #rawLines == 0 then
        local tip = GetScanTooltip()
        tip:ClearLines()
        local hasItem = tip:SetInventoryItem("player", slotID)
        if hasItem then
            local numLines = tip:NumLines() or 0
            local tipName = tip:GetName()
            for i = 1, numLines do
                local leftFS = _G[tipName .. "TextLeft" .. i]
                local rightFS = _G[tipName .. "TextRight" .. i]
                local left = leftFS and ns.CleanWoWText(leftFS:GetText()) or ""
                local right = rightFS and ns.CleanWoWText(rightFS:GetText()) or ""
                local color = nil
                if leftFS and leftFS.GetTextColor then
                    local r, g, b = leftFS:GetTextColor()
                    color = { r = SafeNumber(r), g = SafeNumber(g), b = SafeNumber(b) }
                end
                if left ~= "" or right ~= "" then
                    rawLines[#rawLines + 1] = {
                        index = i,
                        left = left,
                        right = right,
                        color = color,
                    }
                end
            end
        end
        tip:ClearLines()
    end

    return rawLines
end

local function ParseTooltipIntoItem(rawLines, item, setsByName, setsOrder)
    local details = {}
    local enchants = {}
    local effects = {}
    local inSetBlock = false
    local currentSetName = nil

    for idx = 1, #rawLines do
        local entry = rawLines[idx]
        local left = entry.left
        local right = entry.right
        local combined = left
        if right ~= "" then
            if combined ~= "" then
                combined = combined .. " | " .. right
            else
                combined = right
            end
        end

        -- Skip line 1 (title line)
        if entry.index > 1 and combined ~= "" then
            -- Detect Set Header: e.g. "Battlegear of Might (5/8)"
            local setName, equippedStr, totalStr = left:match("^(.-)%s*%((%d+)%s*/%s*(%d+)%)$")
            if setName and setName ~= "" and not left:match("^Durability") and not left:match("^%(") then
                inSetBlock = true
                currentSetName = setName
                local eqNum = tonumber(equippedStr) or 0
                local totNum = tonumber(totalStr) or 0
                item.setName = setName
                item.setEquipped = eqNum
                item.setTotal = totNum

                if not setsByName[setName] then
                    setsByName[setName] = {
                        name = setName,
                        equipped = eqNum,
                        total = totNum,
                        bonuses = {},
                        seenBonuses = {},
                    }
                    setsOrder[#setsOrder + 1] = setName
                end
            elseif inSetBlock and currentSetName then
                -- Detect set bonus line: "(2) Set: ..." or "Set: ..."
                if left:match("^%(%d+%)%s*Set:") or left:match("^Set:") then
                    local setRec = setsByName[currentSetName]
                    if setRec and not setRec.seenBonuses[left] then
                        setRec.seenBonuses[left] = true
                        setRec.bonuses[#setRec.bonuses + 1] = {
                            text = left,
                            active = IsGreenColor(entry.color) or (not IsGreyColor(entry.color)),
                        }
                    end
                elseif left:match("^Sell Price:") or left:match("^Durability") or left:match("^<") then
                    inSetBlock = false
                    currentSetName = nil
                end
                -- Individual set item names inside the set block are intentionally omitted per-item
            else
                if not ShouldSkipTooltipLine(combined, item.name, item.slotLabel, item.subType) then
                    -- Classify Equip / Use / Chance on hit lines
                    if left:match("^Equip:") or left:match("^Use:") or left:match("^Chance on hit:") then
                        effects[#effects + 1] = combined
                    elseif IsGreenColor(entry.color)
                        and not left:match("^%+")
                        and not left:match("^Socket Bonus:")
                        and not left:match("^Requires ") then
                        enchants[#enchants + 1] = combined
                    else
                        -- Also capture green "+15 Agility" style enchants (usually appear after stats/before durability)
                        if IsGreenColor(entry.color) and left:match("^Enchanted:") then
                            enchants[#enchants + 1] = combined
                        else
                            details[#details + 1] = combined
                        end
                    end
                end
            end
        end
    end

    item.details = details
    item.enchants = enchants
    item.effects = effects
end

local function CollectEquippedGems(itemLink)
    local gems = {}
    if not itemLink or not (C_Item and C_Item.GetItemGem) then
        return gems
    end
    for i = 1, 4 do
        local gemName = C_Item.GetItemGem(itemLink, i)
        local cleanName = ns.CleanWoWText(gemName)
        if cleanName ~= "" then
            gems[#gems + 1] = cleanName
        end
    end
    return gems
end

local function ResolveItemLevel(slotID, itemLink, baseItemLevel)
    if C_Item and C_Item.GetDetailedItemLevelInfo and itemLink then
        local actualIlvl = C_Item.GetDetailedItemLevelInfo(itemLink)
        local num = SafeNumber(actualIlvl)
        if num and num > 0 then
            return num
        end
    end
    if ItemLocation and ItemLocation.CreateFromEquipmentSlot and C_Item and C_Item.GetCurrentItemLevel then
        local loc = ItemLocation:CreateFromEquipmentSlot(slotID)
        if loc and loc:IsValid() then
            local curr = C_Item.GetCurrentItemLevel(loc)
            local num = SafeNumber(curr)
            if num and num > 0 then
                return num
            end
        end
    end
    return SafeNumber(baseItemLevel)
end

local function CollectCharacterInfo()
    local char = {}

    if UnitName then
        local name = UnitName("player")
        char.name = SafeString(name) or "Unknown"
    else
        char.name = "Unknown"
    end

    if GetRealmName then
        char.realm = SafeString(GetRealmName())
    end

    if UnitLevel then
        char.level = SafeNumber(UnitLevel("player"))
    end

    if UnitRace then
        local raceName = UnitRace("player")
        char.race = SafeString(raceName)
    end

    if UnitClass then
        local className, classFile = UnitClass("player")
        char.className = SafeString(className)
        char.classFile = SafeString(classFile)
    end

    if UnitFactionGroup then
        local _, localizedFaction = UnitFactionGroup("player")
        char.faction = SafeString(localizedFaction)
    end

    -- Specialization (Forever exposes C_SpecializationInfo; handle uninitialized/classic safely)
    if C_SpecializationInfo and C_SpecializationInfo.GetSpecialization and C_SpecializationInfo.GetSpecializationInfo then
        local initialized = true
        if C_SpecializationInfo.IsInitialized then
            initialized = C_SpecializationInfo.IsInitialized()
        end
        if initialized then
            local specIdx = SafeNumber(C_SpecializationInfo.GetSpecialization())
            if specIdx and specIdx > 0 then
                local _, specName, _, _, role = C_SpecializationInfo.GetSpecializationInfo(specIdx)
                char.spec = SafeString(specName)
                char.role = SafeString(role)
            end
        end
    end

    if GetAverageItemLevel then
        local overall, equipped = GetAverageItemLevel()
        local eqNum = SafeNumber(equipped) or SafeNumber(overall)
        if eqNum and eqNum > 0 then
            char.avgItemLevel = RoundNumber(eqNum, 1)
        end
    end

    if GetBuildInfo then
        local ver, build, _, iface = GetBuildInfo()
        char.clientVersion = SafeString(ver)
        char.clientBuild = SafeString(build)
        char.interfaceVersion = SafeNumber(iface)
    end

    return char
end

local function CollectCharacterStats()
    local stats = {
        attributes = {},
        offense = {},
        spell = {},
        defense = {},
        resistances = {},
        restricted = false,
    }

    local function CheckSecret(...)
        for i = 1, select("#", ...) do
            local v = select(i, ...)
            if v ~= nil and not ns.IsReadableValue(v) then
                stats.restricted = true
                return false
            end
        end
        return true
    end

    -- Primary attributes (1=Str, 2=Agi, 3=Sta, 4=Int, 5=Spirit)
    if UnitStat then
        local attrLabels = {
            { idx = 1, key = "strength",  label = L.STAT_STRENGTH  },
            { idx = 2, key = "agility",   label = L.STAT_AGILITY   },
            { idx = 3, key = "stamina",   label = L.STAT_STAMINA   },
            { idx = 4, key = "intellect", label = L.STAT_INTELLECT },
            { idx = 5, key = "spirit",    label = L.STAT_SPIRIT    },
        }
        for _, info in ipairs(attrLabels) do
            local base, effective = UnitStat("player", info.idx)
            if CheckSecret(base, effective) then
                local val = SafeNumber(effective) or SafeNumber(base)
                if val and val > 0 then
                    stats.attributes[#stats.attributes + 1] = {
                        key = info.key,
                        label = info.label,
                        value = math.floor(val + 0.5),
                    }
                end
            end
        end
    end

    -- Offense: Attack Power, Crit, Haste, Hit, Expertise
    if UnitAttackPower then
        local base, pos, neg = UnitAttackPower("player")
        if CheckSecret(base, pos, neg) then
            local total = (SafeNumber(base) or 0) + (SafeNumber(pos) or 0) + (SafeNumber(neg) or 0)
            if total > 0 then
                stats.offense[#stats.offense + 1] = { key = "meleeAP", label = L.STAT_MELEE_AP, value = math.floor(total + 0.5) }
            end
        end
    end

    if UnitRangedAttackPower then
        local base, pos, neg = UnitRangedAttackPower("player")
        if CheckSecret(base, pos, neg) then
            local total = (SafeNumber(base) or 0) + (SafeNumber(pos) or 0) + (SafeNumber(neg) or 0)
            if total > 0 then
                stats.offense[#stats.offense + 1] = { key = "rangedAP", label = L.STAT_RANGED_AP, value = math.floor(total + 0.5) }
            end
        end
    end

    if GetCritChance then
        local crit = GetCritChance()
        if CheckSecret(crit) then
            local val = SafeNumber(crit)
            if val and val > 0 then
                stats.offense[#stats.offense + 1] = { key = "meleeCrit", label = L.STAT_MELEE_CRIT, value = RoundNumber(val, 2), suffix = "%" }
            end
        end
    end

    if GetRangedCritChance then
        local rCrit = GetRangedCritChance()
        if CheckSecret(rCrit) then
            local val = SafeNumber(rCrit)
            if val and val > 0 then
                stats.offense[#stats.offense + 1] = { key = "rangedCrit", label = L.STAT_RANGED_CRIT, value = RoundNumber(val, 2), suffix = "%" }
            end
        end
    end

    if GetHitModifier then
        local hit = GetHitModifier()
        if CheckSecret(hit) then
            local val = SafeNumber(hit)
            if val and val > 0 then
                stats.offense[#stats.offense + 1] = { key = "meleeHit", label = L.STAT_MELEE_HIT, value = RoundNumber(val, 2), prefix = "+", suffix = "%" }
            end
        end
    end

    if GetHaste then
        local haste = GetHaste()
        if CheckSecret(haste) then
            local val = SafeNumber(haste)
            if val and val > 0 then
                stats.offense[#stats.offense + 1] = { key = "haste", label = L.STAT_HASTE, value = RoundNumber(val, 2), suffix = "%" }
            end
        end
    end

    if GetExpertise then
        local mhExp = GetExpertise()
        if CheckSecret(mhExp) then
            local val = SafeNumber(mhExp)
            if val and val > 0 then
                stats.offense[#stats.offense + 1] = { key = "expertise", label = L.STAT_EXPERTISE, value = math.floor(val + 0.5) }
            end
        end
    end

    -- Spell & Healing
    if GetSpellBonusDamage then
        local maxSP = 0
        for school = 2, 7 do
            local sp = GetSpellBonusDamage(school)
            if CheckSecret(sp) then
                local val = SafeNumber(sp)
                if val and val > maxSP then
                    maxSP = val
                end
            end
        end
        if maxSP > 0 then
            stats.spell[#stats.spell + 1] = { key = "spellPower", label = L.STAT_SPELL_POWER, value = math.floor(maxSP + 0.5) }
        end
    end

    if GetSpellBonusHealing then
        local heal = GetSpellBonusHealing()
        if CheckSecret(heal) then
            local val = SafeNumber(heal)
            if val and val > 0 then
                stats.spell[#stats.spell + 1] = { key = "healingPower", label = L.STAT_HEALING_POWER, value = math.floor(val + 0.5) }
            end
        end
    end

    if GetSpellCritChance then
        local sc = GetSpellCritChance()
        if CheckSecret(sc) then
            local val = SafeNumber(sc)
            if val and val > 0 then
                stats.spell[#stats.spell + 1] = { key = "spellCrit", label = L.STAT_SPELL_CRIT, value = RoundNumber(val, 2), suffix = "%" }
            end
        end
    end

    if GetSpellHitModifier then
        local sHit = GetSpellHitModifier()
        if CheckSecret(sHit) then
            local val = SafeNumber(sHit)
            if val and val > 0 then
                stats.spell[#stats.spell + 1] = { key = "spellHit", label = L.STAT_SPELL_HIT, value = RoundNumber(val, 2), prefix = "+", suffix = "%" }
            end
        end
    end

    -- Defense: Armor, Defense Skill, Dodge, Parry, Block
    if UnitArmor then
        local base, effective = UnitArmor("player")
        if CheckSecret(base, effective) then
            local val = SafeNumber(effective) or SafeNumber(base)
            if val and val > 0 then
                stats.defense[#stats.defense + 1] = { key = "armor", label = L.STAT_ARMOR, value = math.floor(val + 0.5) }
            end
        end
    end

    if UnitDefenseSkill then
        local base, mod = UnitDefenseSkill("player")
        if CheckSecret(base, mod) then
            local total = (SafeNumber(base) or 0) + (SafeNumber(mod) or 0)
            if total > 0 then
                stats.defense[#stats.defense + 1] = { key = "defense", label = L.STAT_DEFENSE, value = math.floor(total + 0.5) }
            end
        end
    end

    if GetDodgeChance then
        local dodge = GetDodgeChance()
        if CheckSecret(dodge) then
            local val = SafeNumber(dodge)
            if val and val > 0 then
                stats.defense[#stats.defense + 1] = { key = "dodge", label = L.STAT_DODGE, value = RoundNumber(val, 2), suffix = "%" }
            end
        end
    end

    if GetParryChance then
        local parry = GetParryChance()
        if CheckSecret(parry) then
            local val = SafeNumber(parry)
            if val and val > 0 then
                stats.defense[#stats.defense + 1] = { key = "parry", label = L.STAT_PARRY, value = RoundNumber(val, 2), suffix = "%" }
            end
        end
    end

    if GetBlockChance then
        local block = GetBlockChance()
        if CheckSecret(block) then
            local val = SafeNumber(block)
            if val and val > 0 then
                stats.defense[#stats.defense + 1] = { key = "block", label = L.STAT_BLOCK, value = RoundNumber(val, 2), suffix = "%" }
            end
        end
    end

    -- Non-zero resistances (2=Fire, 3=Nature, 4=Frost, 5=Shadow, 6=Arcane)
    if UnitResistance then
        local resList = {
            { idx = 2, key = "fire",   label = L.STAT_RES_FIRE   },
            { idx = 3, key = "nature", label = L.STAT_RES_NATURE },
            { idx = 4, key = "frost",  label = L.STAT_RES_FROST  },
            { idx = 5, key = "shadow", label = L.STAT_RES_SHADOW },
            { idx = 6, key = "arcane", label = L.STAT_RES_ARCANE },
        }
        for _, res in ipairs(resList) do
            local _, effective = UnitResistance("player", res.idx)
            if CheckSecret(effective) then
                local val = SafeNumber(effective)
                if val and val > 0 then
                    stats.resistances[#stats.resistances + 1] = {
                        key = res.key,
                        label = res.label,
                        value = math.floor(val + 0.5),
                    }
                end
            end
        end
    end

    return stats
end

function GearCollector:Collect(opts)
    opts = opts or ns.db or ns.DEFAULTS

    local includeSummary = opts.includeCharacterSummary ~= false
    local includeTooltips = opts.includeTooltipDetails ~= false
    local includeEmpty = opts.includeEmptySlots == true
    local includeCosmetics = opts.includeCosmeticSlots == true

    local character = CollectCharacterInfo()
    local stats = includeSummary and CollectCharacterStats() or nil

    local equipment = {}
    local setsByName = {}
    local setsOrder = {}
    local equippedCount = 0
    local ilvlSum = 0
    local ilvlCount = 0
    local hasUncachedItems = false

    local rangedShown = true
    if C_PaperDollInfo and C_PaperDollInfo.IsRangedSlotShown then
        rangedShown = C_PaperDollInfo.IsRangedSlotShown()
    end

    for _, slotDef in ipairs(EQUIPMENT_SLOTS) do
        if not slotDef.cosmetic or includeCosmetics then
            local itemLink = GetInventoryItemLink and GetInventoryItemLink("player", slotDef.id) or nil
            local itemID = GetInventoryItemID and GetInventoryItemID("player", slotDef.id) or nil
            local hasItem = (itemLink ~= nil) or (itemID ~= nil)

            -- Skip empty ranged slot when hidden for this class
            local shouldInclude = hasItem or (includeEmpty and (not slotDef.optionalRanged or rangedShown))

            if shouldInclude then
                local slotLabel = L[slotDef.labelKey]
                if not hasItem then
                    equipment[#equipment + 1] = {
                        slotID = slotDef.id,
                        slotKey = slotDef.key,
                        slotLabel = slotLabel,
                        empty = true,
                    }
                else
                    equippedCount = equippedCount + 1
                    local itemName, _, quality, baseIlvl, _, itemType, itemSubType
                    if C_Item and C_Item.GetItemInfo then
                        itemName, _, quality, baseIlvl, _, itemType, itemSubType = C_Item.GetItemInfo(itemLink or itemID)
                    elseif GetItemInfo then
                        itemName, _, quality, baseIlvl, _, itemType, itemSubType = GetItemInfo(itemLink or itemID)
                    end

                    local cleanName = ns.CleanWoWText(itemName)
                    if cleanName == "" and type(itemLink) == "string" then
                        cleanName = itemLink:match("%[(.-)%]") or ""
                    end
                    if cleanName == "" then
                        hasUncachedItems = true
                        cleanName = itemID and ("Item #" .. tostring(itemID)) or "Unknown Item"
                        if C_Item and C_Item.RequestLoadItemDataByID and itemID then
                            C_Item.RequestLoadItemDataByID(itemID)
                        end
                    end

                    local ilvl = ResolveItemLevel(slotDef.id, itemLink, baseIlvl)
                    if ilvl and ilvl > 0 and not slotDef.cosmetic then
                        ilvlSum = ilvlSum + ilvl
                        ilvlCount = ilvlCount + 1
                    end

                    local qualityNum = SafeNumber(quality)
                    local qualityLabel = (qualityNum and QUALITY_KEYS[qualityNum]) and L[QUALITY_KEYS[qualityNum]] or L.QUALITY_UNKNOWN

                    local item = {
                        slotID = slotDef.id,
                        slotKey = slotDef.key,
                        slotLabel = slotLabel,
                        empty = false,
                        itemID = SafeNumber(itemID),
                        name = cleanName,
                        quality = qualityNum,
                        qualityLabel = qualityLabel,
                        itemLevel = ilvl,
                        itemType = SafeString(itemType),
                        subType = SafeString(itemSubType),
                        gems = CollectEquippedGems(itemLink),
                        enchants = {},
                        details = {},
                        effects = {},
                    }

                    if includeTooltips then
                        local rawLines = ExtractRawTooltipLines(slotDef.id)
                        ParseTooltipIntoItem(rawLines, item, setsByName, setsOrder)
                    end

                    equipment[#equipment + 1] = item
                end
            end
        end
    end

    -- Fallback average item level calculation when GetAverageItemLevel wasn't available
    if not character.avgItemLevel and ilvlCount > 0 then
        character.avgItemLevel = RoundNumber(ilvlSum / ilvlCount, 1)
    end

    local sets = {}
    for _, setName in ipairs(setsOrder) do
        local s = setsByName[setName]
        sets[#sets + 1] = {
            name = s.name,
            equipped = s.equipped,
            total = s.total,
            bonuses = s.bonuses,
        }
    end

    return {
        character = character,
        stats = stats,
        equipment = equipment,
        sets = sets,
        equippedCount = equippedCount,
        hasUncachedItems = hasUncachedItems,
    }
end
