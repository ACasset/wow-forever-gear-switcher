local addonName = ...
local events = CreateFrame("Frame")
local db
local window
local statusText = "Ready"
local lastTarget
local targetWasEquipped
local elapsedTime = 0
local pendingAuto
local pendingCast
local automaticAttempt
local retryElapsed = 0
local suggestionPopup
local pendingSuggestion
local dismissed
local equippedBy
local evaluate
local getSetNames
local createWindow
local refreshWindow
local refreshSetOrder
local refreshBiomes
local refreshTargets
local refreshStatus
local minimapButton
local floatingButton
local menuAnchor
local setMenu
local showSetMenu
local itemCache = {}
local quickSetButtons = {}
local directions = {
    { key = "UPLEFT", label = "Upper left", point = "TOPLEFT", x = -1, y = 1 },
    { key = "UP", label = "Up", point = "TOP", x = 0, y = 1 },
    { key = "UPRIGHT", label = "Upper right", point = "TOPRIGHT", x = 1, y = 1 },
    { key = "LEFT", label = "Left", point = "LEFT", x = -1, y = 0 },
    { key = "RIGHT", label = "Right", point = "RIGHT", x = 1, y = 0 },
    { key = "DOWNLEFT", label = "Lower left", point = "BOTTOMLEFT", x = -1, y = -1 },
    { key = "DOWN", label = "Down", point = "BOTTOM", x = 0, y = -1 },
    { key = "DOWNRIGHT", label = "Lower right", point = "BOTTOMRIGHT", x = 1, y = -1 },
}
local directionByKey = {}
for _, direction in ipairs(directions) do directionByKey[direction.key] = direction end
local displayLabels = { ICONS = "Icons only", NAMES = "Names only", BOTH = "Icons and names" }
local suggestionLabels = { POPUP = "Popup", GLOW = "Floating button glow", SWITCH = "Switch icon" }
local modeLabels = { [true] = "Override: suggest", [false] = "Override: auto-equip", ignore = "Override: ignore" }
local gearTexture = "Interface/PaperDollInfoFrame/UI-GearManager-Button"
local schemaVersion = 7
local layoutLabels = { LEGACY = "Previous layout", ROW = "Row", COLUMN = "Column" }
local minimapOffset = 8
local switchGap = 3
local retryInterval = 2
local minButtonSize, maxButtonSize = 24, 96
local panelColor = { 0.075, 0.095, 0.13 }
local accentColor = { 0.25, 0.55, 0.7 }

local rules = {
    { key = "swimming", label = "Swimming", shared = true },
    { key = "mounted", label = "Mounted", shared = true },
    { key = "zone", label = "Zones", enabledKey = "zoneEnabled", choice = "Zone sets" },
    { key = "biome", label = "Biomes", enabledKey = "biomeEnabled", choice = "Biome sets" },
    { key = "target", label = "Target", enabledKey = "targetEnabled", choice = "Target sets" },
}
local fallbackRule = { key = "fallback", label = "Default gear" }
local ruleByKey = { [fallbackRule.key] = fallbackRule }
for _, rule in ipairs(rules) do
    ruleByKey[rule.key] = rule
end
local specLabels = { "Primary spec", "Secondary spec" }

local zoneData = ForeverGearSwitcherZoneData
local biomeEntries, locationGroups = {}, {}
local categoryOrder = {}
local terrainKeys = {}
for _, biome in ipairs(zoneData.biomes) do
    terrainKeys[biome.key] = true
end

local function rebuildBiomeEntries()
    biomeEntries, locationGroups = {}, {}
    categoryOrder = {}
    for _, group in ipairs({ db.customBiomes, zoneData.locationGroups }) do
        for _, entry in ipairs(group) do
            locationGroups[#locationGroups + 1] = entry
            biomeEntries[#biomeEntries + 1] = entry
        end
    end
    for _, biome in ipairs(zoneData.biomes) do
        biomeEntries[#biomeEntries + 1] = biome
    end
end

local function setStatus(message)
    statusText = message
    if window and refreshStatus then refreshStatus() end
end

local function highlight(text)
    return "|cffffffff" .. text .. "|r"
end

local function validSetName(value)
    if type(value) == "string" and value ~= "" then
        return value
    end
end

local function assignmentOrder(field, defaults, available)
    local order, seen = {}, {}
    local function add(key)
        if available[key] and not seen[key] then
            order[#order + 1], seen[key] = key, true
        end
    end
    local saved = db[field]
    for _, key in ipairs(type(saved) == "table" and saved or {}) do add(key) end
    for _, key in ipairs(defaults) do add(key) end
    db[field] = order
    return order
end

local function orderedCategories(groups)
    local field = groups and "zoneOrder" or "biomeOrder"
    if categoryOrder[field] then return categoryOrder[field] end
    local defaults, available = {}, {}
    for _, entry in ipairs(groups and locationGroups or zoneData.biomes) do
        defaults[#defaults + 1], available[entry.key] = entry.key, entry
    end
    local entries = {}
    for _, key in ipairs(assignmentOrder(field, defaults, available)) do
        entries[#entries + 1] = available[key]
    end
    categoryOrder[field] = entries
    return entries
end

local function getActiveTalentGroup()
    -- WoW Forever doesn't load the deprecated global aliases, so prefer the namespaced API.
    if C_SpecializationInfo and type(C_SpecializationInfo.GetActiveSpecGroup) == "function" then
        return C_SpecializationInfo.GetActiveSpecGroup()
    end
    if type(GetActiveTalentGroup) == "function" then
        return GetActiveTalentGroup()
    end
    if type(GetActiveSpecGroup) == "function" then
        return GetActiveSpecGroup()
    end
end

local function activeSpec()
    return getActiveTalentGroup() == 2 and 2 or 1
end

local function hasSecondarySpec()
    local count
    if C_SpecializationInfo and type(C_SpecializationInfo.GetNumSpecGroups) == "function" then
        count = C_SpecializationInfo.GetNumSpecGroups()
    elseif type(GetNumSpecGroups) == "function" then
        count = GetNumSpecGroups()
    elseif type(GetNumTalentGroups) == "function" then
        count = GetNumTalentGroups()
    end
    -- Keep secondary settings visible while the client can't report learned talent groups.
    if type(count) ~= "number" or count < 1 then
        return true
    end
    return count > 1 or getActiveTalentGroup() == 2
end

local function ruleSet(key, spec)
    local cells = db.ruleSets[key]
    return cells and cells[ruleByKey[key].shared and 1 or spec]
end

local function setRuleSet(key, spec, name)
    db.ruleSets[key] = db.ruleSets[key] or {}
    db.ruleSets[key][ruleByKey[key].shared and 1 or spec] = name
end

local function ruleLabel(key, spec)
    local label = ruleByKey[key].label
    if key == fallbackRule.key and spec and hasSecondarySpec() then
        label = label .. " (" .. specLabels[spec] .. ")"
    end
    return label
end

local function ruleEnabled(key, spec)
    local field = ruleByKey[key].enabledKey
    return db.suggestChangesByRule[key] ~= "ignore" and (not field or db[field][spec])
end

local function getBiomes(zone)
    return db.biomeOverrides[zone] or zoneData.biomeZones[zone]
end

local function editableBiomes(zone)
    if not db.biomeOverrides[zone] then
        local copy = {}
        for key, enabled in pairs(zoneData.biomeZones[zone] or {}) do
            copy[key] = enabled
        end
        db.biomeOverrides[zone] = copy
    end
    return db.biomeOverrides[zone]
end

local function sameBiomes(left, right)
    for key, enabled in pairs(left) do
        if right[key] ~= enabled then return false end
    end
    for key, enabled in pairs(right) do
        if left[key] ~= enabled then return false end
    end
    return true
end

-- Drop overrides that no longer differ from the catalogue, so unknown subzones fall back to their zone.
local function cleanBiomeOverride(zone)
    local override = db.biomeOverrides[zone]
    if override and sameBiomes(override, zoneData.biomeZones[zone] or {}) then
        db.biomeOverrides[zone] = nil
    end
end

local function isZoneInBiome(zone, key)
    local biomes = getBiomes(zone)
    return biomes ~= nil and biomes[key] == true
end

local function setZoneInBiome(zone, key, enabled)
    editableBiomes(zone)[key] = enabled and true or nil
    cleanBiomeOverride(zone)
    itemCache.biome = nil
end

local function biomeHasOverrides(key)
    for zone, override in pairs(db.biomeOverrides) do
        local default = zoneData.biomeZones[zone]
        if (override[key] == true) ~= (default ~= nil and default[key] == true) then
            return true
        end
    end
    return false
end

local function restoreBiome(key)
    for zone, override in pairs(db.biomeOverrides) do
        local default = zoneData.biomeZones[zone]
        override[key] = default and default[key] or nil
        cleanBiomeOverride(zone)
    end
    itemCache.biome = nil
end

local function migrateZones()
    db.biomeOverrides = type(db.biomeOverrides) == "table" and db.biomeOverrides or {}
    for biome, field in pairs({ forest = "forestZones", wasteland = "wastelandZones" }) do
        if type(db[field]) == "string" then
            for entry in db[field]:gmatch("[^,]+") do
                local zone = entry:match("^%s*(.-)%s*$")
                if zone ~= "" then
                    editableBiomes(zone)[biome] = true
                end
            end
        end
        db[field] = nil
    end
end

-- 1.3.0 turned the Primary spec and Secondary spec rules into rule columns. Rules placed below a
-- configured spec rule could never match in that spec, so their cells start empty or disabled.
local function migrateRuleColumns()
    local modes = type(db.suggestChangesByRule) == "table" and db.suggestChangesByRule or {}
    local legacyKeys = { swimming = true, mounted = true, zone = true, primarySpec = true, secondarySpec = true }
    local order, seen = {}, {}
    for _, key in ipairs(type(db.ruleOrder) == "table" and db.ruleOrder or {}) do
        if legacyKeys[key] and not seen[key] then
            order[#order + 1] = key
            seen[key] = true
        end
    end
    for _, key in ipairs({ "swimming", "mounted", "zone", "primarySpec", "secondarySpec" }) do
        if not seen[key] then
            order[#order + 1] = key
        end
    end
    local fallback = { validSetName(db.primarySpec), validSetName(db.secondarySpec) }
    local ruleSets = { swimming = {}, mounted = {}, fallback = fallback }
    local zoneEnabled = {}
    for spec, specKey in ipairs({ "primarySpec", "secondarySpec" }) do
        local blocked = false
        for _, key in ipairs(order) do
            if key == specKey then
                blocked = fallback[spec] ~= nil
            elseif key == "zone" then
                zoneEnabled[spec] = not blocked
            elseif ruleSets[key] then
                ruleSets[key][spec] = not blocked and validSetName(db[key]) or nil
            end
        end
    end
    local fallbackMode = modes.primarySpec
    if type(fallbackMode) ~= "boolean" then
        fallbackMode = modes.secondarySpec
    end
    modes.fallback = fallbackMode
    modes.primarySpec, modes.secondarySpec = nil, nil
    -- 1.2.0 removed the Default rule; the spec rules covered every state it could reach.
    modes.default = nil
    db.default = nil
    local ruleOrder = {}
    for _, key in ipairs(order) do
        if ruleByKey[key] and key ~= fallbackRule.key then
            ruleOrder[#ruleOrder + 1] = key
        end
    end
    db.suggestChangesByRule = modes
    db.ruleOrder = ruleOrder
    db.ruleSets = ruleSets
    db.zoneEnabled = zoneEnabled
    db.biomeSets = { custom = validSetName(db.zone) }
    db.swimming, db.mounted, db.zone, db.primarySpec, db.secondarySpec = nil, nil, nil, nil, nil
end

local function migrateSharedRulesAndLocations()
    for _, key in ipairs({ "swimming", "mounted" }) do
        local cells = type(db.ruleSets) == "table" and db.ruleSets[key]
        if type(cells) == "table" then
            cells[1] = validSetName(cells[1]) or validSetName(cells[2])
            cells[2] = nil
        end
    end
    if type(db.showMinimapButton) ~= "boolean" then
        db.showMinimapButton = db.floatingButton ~= true
    end
    -- Older overrides copied all memberships; add the new built-in groups to those copies.
    for zone, override in pairs(db.biomeOverrides) do
        for _, group in ipairs(zoneData.locationGroups) do
            if (zoneData.biomeZones[zone] or {})[group.key] then
                override[group.key] = true
            end
        end
    end
    local selected = type(db.selectedZones) == "table" and db.selectedZones or {}
    if validSetName(db.zoneName) then selected[db.zoneName] = true end
    for zone, enabled in pairs(selected) do
        if enabled and validSetName(zone) then editableBiomes(zone).custom = true end
    end
    if next(selected) or (type(db.biomeSets) == "table" and validSetName(db.biomeSets.custom)) then
        db.customBiomes[#db.customBiomes + 1] = { key = "custom", label = "Imported locations" }
    end
    db.selectedZones, db.zoneName = nil, nil
end

local function migrateSplitRulesAndMenus(upgrading)
    if type(db.ruleOrder) == "table" then
        for index, key in ipairs(db.ruleOrder) do
            if key == "zone" then
                table.insert(db.ruleOrder, index + 1, "biome")
                break
            end
        end
    end
    if type(db.zoneEnabled) == "table" then
        db.biomeEnabled = { db.zoneEnabled[1], db.zoneEnabled[2] }
    end
    if type(db.suggestChangesByRule) == "table" then
        db.suggestChangesByRule.biome = db.suggestChangesByRule.zone
    end
    -- Don't start swapping gear on target changes for existing characters without their opt-in.
    if upgrading then db.targetEnabled = { false, false } end
    for _, key in ipairs({ "minimapMenu", "floatingMenu" }) do
        db[key] = { direction = db.buttonDirection, display = db.buttonDisplay, keepOpen = db.keepSetListOpen }
    end
    db.buttonDirection, db.buttonDisplay, db.keepSetListOpen = nil, nil, nil
end

local function sanitizeMenu(settings)
    settings = type(settings) == "table" and settings or {}
    local direction = directionByKey[settings.direction] and settings.direction or "DOWN"
    return {
        direction = direction,
        anchor = directionByKey[settings.anchor] and settings.anchor or direction,
        layout = layoutLabels[settings.layout] and settings.layout or "ROW",
        display = displayLabels[settings.display] and settings.display or "ICONS",
        keepOpen = settings.keepOpen == true,
    }
end

local function sanitizeRules()
    local ruleSets = type(db.ruleSets) == "table" and db.ruleSets or {}
    db.ruleSets = {}
    for _, key in ipairs({ "swimming", "mounted", fallbackRule.key }) do
        local cells = type(ruleSets[key]) == "table" and ruleSets[key] or {}
        db.ruleSets[key] = { validSetName(cells[1]), not ruleByKey[key].shared and validSetName(cells[2]) or nil }
    end
    for _, rule in ipairs(rules) do
        local field = rule.enabledKey
        if field then
            local enabled = type(db[field]) == "table" and db[field] or {}
            db[field] = { enabled[1] ~= false, enabled[2] ~= false }
        end
    end
    local biomeSets = type(db.biomeSets) == "table" and db.biomeSets or {}
    db.biomeSets = {}
    for _, biome in ipairs(biomeEntries) do
        local cells = biomeSets[biome.key]
        if type(cells) == "table" then
            local first, second = validSetName(cells[1]), validSetName(cells[2])
            if first or second then db.biomeSets[biome.key] = { first, second } end
        end
    end
    local targetSets = type(db.targetSets) == "table" and db.targetSets or {}
    db.targetSets = {}
    for creature, cells in pairs(targetSets) do
        if validSetName(creature) and type(cells) == "table" then
            local first, second = validSetName(cells[1]), validSetName(cells[2])
            if first or second then db.targetSets[creature] = { first, second } end
        end
    end
    local modes = type(db.suggestChangesByRule) == "table" and db.suggestChangesByRule or {}
    db.suggestChangesByRule = {}
    for key in pairs(ruleByKey) do
        if modeLabels[modes[key]] then
            db.suggestChangesByRule[key] = modes[key]
        end
    end
    local entryModes = type(db.entryModes) == "table" and db.entryModes or {}
    db.entryModes = {}
    for _, key in ipairs({ "biome", "zone", "target" }) do
        local entries = {}
        if type(entryModes[key]) == "table" then
            for entry, mode in pairs(entryModes[key]) do
                if validSetName(entry) and modeLabels[mode] then entries[entry] = mode end
            end
        end
        db.entryModes[key] = entries
    end
    local order, seen = {}, {}
    for _, key in ipairs(type(db.ruleOrder) == "table" and db.ruleOrder or {}) do
        if ruleByKey[key] and key ~= fallbackRule.key and not seen[key] then
            order[#order + 1] = key
            seen[key] = true
        end
    end
    for _, rule in ipairs(rules) do
        if not seen[rule.key] then
            order[#order + 1] = rule.key
        end
    end
    db.ruleOrder = order
end

-- A subzone only replaces its zone's biomes when it has biome data of its own.
local function currentArea(zone)
    local subzone = GetSubZoneText()
    if validSetName(subzone) and subzone ~= zone then
        for _, locations in ipairs({ db.biomeOverrides, zoneData.biomeZones }) do
            for key in pairs(locations[subzone] or {}) do
                if terrainKeys[key] then return subzone end
            end
        end
    end
    return zone
end

local function groupLocation(zone, key)
    local subzone = GetSubZoneText()
    if validSetName(subzone) and isZoneInBiome(subzone, key) then
        return subzone
    end
    return isZoneInBiome(zone, key) and zone or nil
end

local function rememberLocations(zone, subzone)
    if validSetName(zone) then db.knownLocations[zone] = "Zone" end
    if validSetName(subzone) and subzone ~= zone and db.knownLocations[subzone] ~= "Zone" then
        db.knownLocations[subzone] = "Subzone"
        if validSetName(zone) then db.locationParents[subzone] = zone end
    end
end

local function currentCreature()
    if type(UnitCreatureType) ~= "function" then return end
    local name, id = UnitCreatureType("target")
    return zoneData.targetTypes[id] or validSetName(name)
end

-- Classifications can overlap with a creature type; a rare elite also counts as Elite and Rare.
local targetClasses = { "World boss", "Rare elite", "Elite", "Rare" }
local classificationEntries = {
    worldboss = { "World boss" },
    rareelite = { "Rare elite", "Elite", "Rare" },
    elite = { "Elite" },
    rare = { "Rare" },
}

local function currentTargetEntries()
    local entries, matched = {}, {}
    local creature = currentCreature()
    if creature then entries[#entries + 1], matched[creature] = creature, true end
    if type(UnitClassification) == "function" then
        for _, entry in ipairs(classificationEntries[UnitClassification("target")] or {}) do
            if not matched[entry] then entries[#entries + 1], matched[entry] = entry, true end
        end
    end
    return entries, matched, creature
end

local function orderedTargetEntries(extra)
    local names, available, classes = {}, {}, {}
    for _, name in ipairs(targetClasses) do classes[name] = true end
    local function add(name)
        if validSetName(name) and not available[name] and not classes[name] then
            names[#names + 1], available[name] = name, true
        end
    end
    for _, name in ipairs(zoneData.targetTypes) do add(name) end
    -- Clients without type IDs can return additional or localized names.
    for name in pairs(db.targetSets) do add(name) end
    for name in pairs(db.entryModes.target) do add(name) end
    for _, name in ipairs(type(db.targetOrder) == "table" and db.targetOrder or {}) do add(name) end
    for _, name in ipairs(extra or {}) do add(name) end
    table.sort(names)
    -- New classifications start after creature types, so saved precedence is unchanged.
    for _, name in ipairs(targetClasses) do names[#names + 1], available[name] = name, true end
    return assignmentOrder("targetOrder", names, available), available
end

local function findItemMatch(key, context)
    local biomes = key == "biome" and getBiomes(context)
    local items = key == "target" and zoneData.targetItems[context]
    if biomes and not next(biomes) then
        biomes = nil
    end
    if not biomes and not items then return end

    local categories = biomes and orderedCategories(false)
    for _, name in ipairs(getSetNames()) do
        local id = C_EquipmentSet.GetEquipmentSetID(name)
        if id then
            local itemIDs = {}
            for _, itemID in pairs(C_EquipmentSet.GetItemIDs(id) or {}) do
                itemIDs[#itemIDs + 1] = itemID
            end
            table.sort(itemIDs)
            if biomes then
                for _, biome in ipairs(categories) do
                    if biomes[biome.key] and db.entryModes.biome[biome.key] ~= "ignore" then
                        for _, itemID in ipairs(itemIDs) do
                            local matchedBiomes = zoneData.biomeItems[itemID]
                            if matchedBiomes and matchedBiomes[biome.key] then
                                return { name = name, context = context, item = matchedBiomes[biome.key],
                                    biome = biome.label, entry = biome.key }
                            end
                        end
                    end
                end
            else
                for _, itemID in ipairs(itemIDs) do
                    local itemName = items and items[itemID]
                    if itemName then
                        return { name = name, context = context, item = itemName }
                    end
                end
            end
        end
    end
end

local function itemMatch(key, context)
    if not itemCache[key] or itemCache[key].context ~= context then
        itemCache[key] = { context = context, match = findItemMatch(key, context) }
    end
    return itemCache[key].match
end

-- Location groups use the whole zone as well as the subzone; terrain biomes use the current area.
local function assignment(sets, key, spec)
    return sets[key] and sets[key][spec]
end

local function setAssignment(sets, key, spec, name)
    local cells = sets[key] or {}
    cells[spec] = name
    sets[key] = (cells[1] or cells[2]) and cells or nil
end

local function getZoneMatch(zone, spec)
    for _, group in ipairs(orderedCategories(true)) do
        local name = assignment(db.biomeSets, group.key, spec)
        local location = name and db.entryModes.zone[group.key] ~= "ignore" and groupLocation(zone, group.key)
        if location then return { name = name, context = location, biome = group.label, entry = group.key } end
    end
end

local function getBiomeMatch(area, spec)
    local biomes = getBiomes(area)
    if biomes then
        for _, biome in ipairs(orderedCategories(false)) do
            local name = biomes[biome.key] and assignment(db.biomeSets, biome.key, spec)
            if name and db.entryModes.biome[biome.key] ~= "ignore" then
                return { name = name, context = area, biome = biome.label, entry = biome.key }
            end
        end
    end
    return itemMatch("biome", area)
end

local function matchRule(key, spec)
    if key == "zone" then
        return getZoneMatch(GetRealZoneText(), spec)
    elseif key == "biome" then
        return getBiomeMatch(currentArea(GetRealZoneText()), spec)
    elseif key == "target" then
        local current, matched, creature = currentTargetEntries()
        if not next(current) then return end
        for _, entry in ipairs(orderedTargetEntries(current)) do
            local name = matched[entry] and db.entryModes.target[entry] ~= "ignore"
                and assignment(db.targetSets, entry, spec)
            if name then return { name = name, context = entry, entry = entry } end
        end
        if not creature or db.entryModes.target[creature] == "ignore" then return end
        local match = itemMatch("target", creature)
        if match then match.entry = creature end
        return match
    end
    local name = ruleSet(key, spec)
    if name and (key == fallbackRule.key or (key == "swimming" and IsSwimming())
        or (key == "mounted" and IsMounted())) then
        return { name = name }
    end
end

local function getTarget()
    if not db.enabled then
        return nil, "Automatic switching is off."
    end
    local spec = activeSpec()
    local skipped
    local suppressed = dismissed and dismissed.zone == GetRealZoneText() and dismissed.byRule
    for index = 1, #db.ruleOrder + 1 do
        local key = db.ruleOrder[index] or fallbackRule.key
        local match = ruleEnabled(key, spec) and matchRule(key, spec)
        if match then
            if not (suppressed and suppressed[key] and suppressed[key][match.name]) then
                match.rule = key
                match.spec = not ruleByKey[key].shared and spec or nil
                return match
            end
            skipped = skipped or match.name
        end
    end
    if skipped then
        return nil, skipped .. " dismissed while in " .. dismissed.zone .. "."
    end
    return nil, "No matching set. Your current gear is unchanged."
end

local function matchLocation(match)
    return match.biome and (match.context .. " (" .. match.biome .. ")") or match.context
end

local function describeRule(match)
    if not match.context then
        return ruleLabel(match.rule, match.spec)
    end
    local detail = matchLocation(match)
    if match.item then
        detail = match.item .. " for " .. detail
    end
    return ruleByKey[match.rule].label .. ": " .. detail
end

local function suggestionPrompt(match)
    local name = match.name
    if match.item then
        return name .. " contains " .. match.item .. ", recommended for " .. matchLocation(match) .. "."
    elseif match.rule == "mounted" then
        return "Equip " .. name .. " while mounted?"
    elseif match.rule == "swimming" then
        return "Equip " .. name .. " while swimming?"
    elseif match.rule == "target" then
        return "Your target matches " .. match.context .. ". Equip " .. name .. "?"
    elseif match.context then
        return "Equip " .. name .. " in " .. matchLocation(match) .. "?"
    elseif hasSecondarySpec() then
        return "Equip " .. name .. " as default gear for your " .. specLabels[match.spec]:lower() .. "?"
    end
    return "Equip " .. name .. " as your default gear?"
end

local function equippedSetName(preferred)
    local first
    for _, name in ipairs(getSetNames()) do
        local id = C_EquipmentSet.GetEquipmentSetID(name)
        local _, _, _, isEquipped = C_EquipmentSet.GetEquipmentSetInfo(id)
        if isEquipped then
            if name == preferred then
                return name
            end
            first = first or name
        end
    end
    return first
end

local function equippedRule(name, match)
    if match and match.name == name then
        return describeRule(match)
    end
    if equippedBy and equippedBy.name == name then
        return equippedBy.label
    end
    local spec = activeSpec()
    for index = 1, #db.ruleOrder + 1 do
        local key = db.ruleOrder[index] or fallbackRule.key
        if ruleEnabled(key, spec) then
            if key == "zone" or key == "biome" then
                for _, biome in ipairs(orderedCategories(key == "zone")) do
                    if db.entryModes[key][biome.key] ~= "ignore" and assignment(db.biomeSets, biome.key, spec) == name then
                        return ruleByKey[key].label .. ": " .. biome.label
                    end
                end
            elseif key == "target" then
                for creature in pairs(db.targetSets) do
                    if db.entryModes.target[creature] ~= "ignore" and assignment(db.targetSets, creature, spec) == name then
                        return "Target: " .. creature
                    end
                end
            elseif ruleSet(key, spec) == name then
                return ruleLabel(key, spec)
            end
        end
    end
    return "not assigned to a rule"
end

local function statusLines(match, reason)
    local target = match and match.name
    local equipped = equippedSetName(target)
    local equippedLine = "Equipped: " .. (equipped and (highlight(equipped) .. " - " .. equippedRule(equipped, match))
        or "none of your saved sets")
    local suggestedLine
    if not match then
        suggestedLine = "Suggested: none - " .. reason
    elseif equipped == target then
        suggestedLine = "Suggested: " .. highlight(target) .. " - " .. describeRule(match) .. " (already equipped)"
    else
        suggestedLine = "Suggested: " .. highlight(target) .. " - " .. describeRule(match)
        if InCombatLockdown() then
            suggestedLine = suggestedLine .. " (after combat)"
        end
    end
    return equippedLine, suggestedLine
end

refreshStatus = function()
    if not window then return end
    local equippedLine, suggestedLine = statusLines(getTarget())
    window.equippedStatus:SetText(equippedLine)
    window.suggestedStatus:SetText(suggestedLine)
    window.status:SetText(statusText)
    local height = window.equippedStatus:GetStringHeight() + window.suggestedStatus:GetStringHeight()
        + window.status:GetStringHeight() + 16
    window.panel:ClearAllPoints()
    window.panel:SetPoint("TOPLEFT", 12, -44 - height)
    window.panel:SetPoint("BOTTOMRIGHT", -12, 46)
    window:SetHeight(540 + height)
end

local function layoutStraightFlyout(frame, anchor, direction, count, width, height, gap)
    local vertical = direction == "UP" or direction == "DOWN"
    local positive = direction == "UP" or direction == "RIGHT"
    local x, y = anchor:GetCenter()
    local scale = anchor:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local before = (vertical and y or x) * scale
    local after = (vertical and UIParent:GetHeight() or UIParent:GetWidth()) - before
    local step = vertical and height or width
    -- Grow away from the screen edge, wrapping long lists instead of clamping individual buttons.
    local radius = anchor:GetWidth() * scale / 2 + gap
    if (positive and after or before) < count * step + radius then
        positive = after > before
    end
    local span = math.max(1, math.min(count, math.floor(((positive and after or before) - radius) / step)))
    local lines = math.ceil(count / span)
    frame:SetSize((vertical and lines or span) * width, (vertical and span or lines) * height)
    frame:ClearAllPoints()
    if vertical then
        frame:SetPoint(positive and "BOTTOM" or "TOP", anchor, positive and "TOP" or "BOTTOM", 0, positive and gap or -gap)
    else
        frame:SetPoint(positive and "LEFT" or "RIGHT", anchor, positive and "RIGHT" or "LEFT", positive and gap or -gap, 0)
    end
    return function(index)
        local line, slot = math.floor((index - 1) / span), (index - 1) % span
        if (vertical and positive) or (not vertical and not positive) then
            slot = span - 1 - slot
        end
        return (vertical and line or slot) * width, -(vertical and slot or line) * height
    end
end

local function layoutFlyout(frame, button, count, width, height, gap)
    local settings = button.menuSettings
    local side, flow = directionByKey[settings.anchor], directionByKey[settings.direction]
    if settings.layout ~= "LEGACY" then
        local x, y = button:GetCenter()
        local scale = button:GetEffectiveScale() / UIParent:GetEffectiveScale()
        local cx, cy = x * scale, y * scale
        local halfW, halfH = button:GetWidth() * scale / 2, button:GetHeight() * scale / 2
        local sx = side.x ~= 0 and side.x or (cx <= UIParent:GetWidth() / 2 and 1 or -1)
        local sy = side.y ~= 0 and side.y or (cy <= UIParent:GetHeight() / 2 and 1 or -1)
        if side.x ~= 0 and (sx > 0 and UIParent:GetWidth() - cx - halfW or cx - halfW) < width + gap then sx = -sx end
        if side.y ~= 0 and (sy > 0 and UIParent:GetHeight() - cy - halfH or cy - halfH) < height + gap then sy = -sy end
        local function capacity(dx, dy)
            local ax, ay = side.x == 0 and 0 or dx, side.y == 0 and 0 or dy
            local left = ax * gap - (1 - ax) * width / 2
            local bottom = ay * gap - (1 - ay) * height / 2
            local startX = cx + ax * halfW + left
            local startY = cy + ay * halfH + bottom
            local columns = math.max(1, 1 + math.floor((dx > 0 and UIParent:GetWidth() - startX - width or startX) / width))
            local rows = math.max(1, 1 + math.floor((dy > 0 and UIParent:GetHeight() - startY - height or startY) / height))
            return columns, rows, left, bottom, ax, ay
        end
        local columns, rows, left, bottom, ax, ay = capacity(sx, sy)
        if columns * rows < count then
            for _, candidate in ipairs({ { -sx, sy }, { sx, -sy }, { -sx, -sy } }) do
                local c, r, l, b, xAnchor, yAnchor = capacity(candidate[1], candidate[2])
                if c * r > columns * rows then
                    sx, sy, columns, rows, left, bottom, ax, ay =
                        candidate[1], candidate[2], c, r, l, b, xAnchor, yAnchor
                end
                if columns * rows >= count then break end
            end
        end
        local span = math.min(count, settings.layout == "ROW" and columns or rows)
        local positions, minX, maxX, minY, maxY = {}, 0, 0, 0, 0
        for index = 1, count do
            local slot, lane = (index - 1) % span, math.floor((index - 1) / span)
            local dx = (settings.layout == "ROW" and slot or lane) * sx * width
            local dy = (settings.layout == "ROW" and lane or slot) * sy * height
            positions[index] = { dx, dy }
            minX, maxX = math.min(minX, dx), math.max(maxX, dx)
            minY, maxY = math.min(minY, dy), math.max(maxY, dy)
        end
        local point = (ay > 0 and "TOP" or ay < 0 and "BOTTOM" or "") ..
            (ax > 0 and "RIGHT" or ax < 0 and "LEFT" or "")
        frame:SetSize(maxX - minX + width, maxY - minY + height)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", button, point, left + minX, bottom + maxY + height)
        return function(index)
            return positions[index][1] - minX, positions[index][2] - maxY
        end
    end
    if side == flow and (side.x == 0 or side.y == 0) then
        return layoutStraightFlyout(frame, button, side.key, count, width, height, gap)
    end

    -- Place the first tile against the chosen point; the rest extend from that tile.
    local x, y = button:GetCenter()
    local scale = button:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local left = side.x * gap - (1 - side.x) * width / 2
    local bottom = side.y * gap - (1 - side.y) * height / 2
    local screenX = (x + side.x * button:GetWidth() / 2) * scale + left
    local screenY = (y + side.y * button:GetHeight() / 2) * scale + bottom
    local right = UIParent:GetWidth() - screenX - width
    local above = UIParent:GetHeight() - screenY - height
    local columns = 1 + math.floor((flow.x > 0 and right or screenX) / width)
    local rows = 1 + math.floor((flow.y > 0 and above or screenY) / height)
    local span = math.max(1, math.min(count, flow.x == 0 and count or columns, flow.y == 0 and count or rows))
    local wrapHorizontally = flow.y ~= 0 and (flow.x == 0 or columns >= rows)
    local wrapX = wrapHorizontally and (right >= screenX and 1 or -1) or 0
    local wrapY = not wrapHorizontally and (above >= screenY and 1 or -1) or 0

    local positions = {}
    local minX, maxX, minY, maxY = 0, 0, 0, 0
    for index = 1, count do
        local lane, slot = math.floor((index - 1) / span), (index - 1) % span
        local dx = (slot * flow.x + lane * wrapX) * width
        local dy = (slot * flow.y + lane * wrapY) * height
        positions[index] = { dx, dy }
        minX, maxX = math.min(minX, dx), math.max(maxX, dx)
        minY, maxY = math.min(minY, dy), math.max(maxY, dy)
    end
    frame:SetSize(maxX - minX + width, maxY - minY + height)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", button, side.point, left + minX, bottom + maxY + height)
    return function(index)
        local position = positions[index]
        return position[1] - minX, position[2] - maxY
    end
end

local function positionSwitch()
    layoutFlyout(floatingButton.switch, floatingButton, 1, 28, 28, switchGap)
end

local function setSuggestionVisual(method)
    if suggestionPopup and method ~= "POPUP" then suggestionPopup:Hide() end
    floatingButton.glow:SetShown(method == "GLOW")
    local switch = floatingButton.switch
    local visible = method == "SWITCH"
    if visible then positionSwitch() end
    if switch:IsShown() ~= visible then
        switch:SetShown(visible)
        if menuAnchor == floatingButton and setMenu:IsShown() then showSetMenu() end
    end
end

local function clearSuggestion()
    pendingSuggestion = nil
    setSuggestionVisual(nil)
end

local function equipSet(name, label, automatic)
    if InCombatLockdown() then
        setStatus("Cannot equip a set during combat.")
        return false
    end
    local id = C_EquipmentSet.GetEquipmentSetID(name)
    if not id then
        setStatus("Set not found: " .. name)
        return false
    end
    local attempt = automatic and { id = id }
    if attempt then automaticAttempt = attempt end
    local success = C_EquipmentSet.UseEquipmentSet(id)
    if attempt then automaticAttempt = nil end
    if success and not (attempt and attempt.failed) then
        equippedBy = { name = name, label = label }
        setStatus("Equipped: " .. name)
        return true
    end
    setStatus("Could not equip " .. name .. ". Check your bags."
        .. (automatic and " Retrying automatically." or ""))
    return false
end

local function isCasting()
    return (type(UnitCastingInfo) == "function" and UnitCastingInfo("player"))
        or (type(UnitChannelInfo) == "function" and UnitChannelInfo("player"))
end

local function acceptSuggestion(autoEquip)
    local suggestion = pendingSuggestion
    clearSuggestion()
    if not suggestion then return end
    local match = getTarget()
    if not match or match.name ~= suggestion.name or match.rule ~= suggestion.rule
        or match.context ~= suggestion.context or match.entry ~= suggestion.entry then
        lastTarget = nil
        setStatus("Suggestion expired because the current gear rule changed.")
        return
    end
    local equipped = equipSet(match.name, describeRule(match))
    if autoEquip and equipped then
        local modes = db.entryModes[match.rule]
        if modes and modes[match.entry] ~= nil then
            modes[match.entry] = false
        else
            db.suggestChangesByRule[match.rule] = false
        end
        refreshWindow()
    end
end

local function dismissSuggestion()
    local suggestion = pendingSuggestion
    clearSuggestion()
    if not suggestion then return end
    if suggestion.zone == GetRealZoneText() then
        if not dismissed or dismissed.zone ~= suggestion.zone then
            dismissed = { zone = suggestion.zone, byRule = {} }
        end
        local rule = suggestion.rule
        dismissed.byRule[rule] = dismissed.byRule[rule] or {}
        dismissed.byRule[rule][suggestion.name] = true
    end
    evaluate(true)
end

local function showSuggestion(match)
    local zone = GetRealZoneText()
    pendingSuggestion = { name = match.name, context = match.context, rule = match.rule, entry = match.entry, zone = zone }
    local method = floatingButton:IsShown() and db.suggestionMethod or "POPUP"
    if window and window:IsShown() then method = nil end
    setSuggestionVisual(method)
    if method ~= "POPUP" then return end
    if not suggestionPopup then
        local popup = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
        popup:SetSize(360, 150)
        popup:SetPoint("CENTER")
        popup:SetFrameStrata("HIGH")
        popup:SetBackdrop({
            bgFile = "Interface/Tooltips/UI-Tooltip-Background",
            edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 16,
            insets = { left = 4, right = 4, top = 4, bottom = 4 },
        })
        popup:SetBackdropColor(0, 0, 0, 0.95)
        popup:EnableMouse(true)
        popup.title = popup:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        popup.title:SetPoint("TOP", 0, -18)
        popup.message = popup:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        popup.message:SetPoint("TOP", 0, -46)
        popup.message:SetWidth(320)
        popup.message:SetJustifyH("CENTER")
        popup.hint = popup:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        popup.hint:SetPoint("BOTTOM", 0, 50)
        popup.hint:SetWidth(320)
        local dismiss = CreateFrame("Button", nil, popup, "UIPanelButtonTemplate")
        dismiss:SetSize(100, 26)
        dismiss:SetPoint("BOTTOMLEFT", 20, 18)
        dismiss:SetText("Dismiss")
        dismiss:SetScript("OnClick", dismissSuggestion)
        local autoEquip = CreateFrame("Button", nil, popup, "UIPanelButtonTemplate")
        autoEquip:SetSize(100, 26)
        autoEquip:SetPoint("BOTTOM", 0, 18)
        autoEquip:SetText("Auto-equip")
        autoEquip:SetScript("OnClick", function() acceptSuggestion(true) end)
        autoEquip:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText("Equip now and remember auto-equip for this match.")
            GameTooltip:AddLine("Change this override in settings.", 1, 1, 1)
            GameTooltip:Show()
        end)
        autoEquip:SetScript("OnLeave", function() GameTooltip:Hide() end)
        local equip = CreateFrame("Button", nil, popup, "UIPanelButtonTemplate")
        equip:SetSize(100, 26)
        equip:SetPoint("BOTTOMRIGHT", -20, 18)
        equip:SetText("Equip")
        equip:SetScript("OnClick", function() acceptSuggestion(false) end)
        suggestionPopup = popup
    end
    suggestionPopup.title:SetText("Suggested gear change")
    suggestionPopup.message:SetText(suggestionPrompt(match))
    suggestionPopup.hint:SetText("Dismiss skips it until you leave " .. zone .. ".")
    suggestionPopup:Show()
end

local function applyTarget(match, reason, force)
    local target = match and match.name
    local inCombat = InCombatLockdown()
    local id = target and not inCombat and C_EquipmentSet.GetEquipmentSetID(target)
    local targetKey = table.concat({
        tostring(target or ""),
        inCombat and "combat" or tostring(id or ""),
        tostring(match and match.rule or reason or ""),
        tostring(match and match.item or ""),
        tostring(match and match.biome or ""),
        tostring(match and match.context or ""),
        tostring(match and match.spec or ""),
        tostring(match and match.entry or ""),
    }, "\31")
    if pendingAuto ~= targetKey then
        pendingAuto = nil
        pendingCast = false
        retryElapsed = 0
    end
    if not force and targetKey == lastTarget
        and (not pendingSuggestion or pendingSuggestion.zone == GetRealZoneText()) then
        return
    end
    -- A swap can trigger more notifications before the client reports the set as equipped.
    lastTarget = targetKey
    targetWasEquipped = false
    if not target then
        pendingAuto = nil
        clearSuggestion()
        setStatus(reason)
        return
    end
    if inCombat then
        pendingAuto = nil
        clearSuggestion()
        setStatus("Waiting until combat ends: " .. target)
        return
    end
    if not id then
        pendingAuto = nil
        clearSuggestion()
        setStatus("Set not found: " .. target)
        return
    end
    local _, _, _, isEquipped = C_EquipmentSet.GetEquipmentSetInfo(id)
    if isEquipped then
        pendingAuto = nil
        targetWasEquipped = true
        clearSuggestion()
        setStatus("Active: " .. target)
        return
    end
    local modes = db.entryModes[match.rule]
    local suggestChanges = modes and modes[match.entry]
    if suggestChanges == nil then suggestChanges = db.suggestChangesByRule[match.rule] end
    if suggestChanges == nil then
        suggestChanges = db.suggestChanges
    end
    if not suggestChanges or db.autoEquipSets[target] == true then
        clearSuggestion()
        if isCasting() then
            pendingAuto = targetKey
            pendingCast = true
            retryElapsed = 0
            setStatus("Waiting until casting or channeling ends: " .. target)
        elseif equipSet(target, describeRule(match), true) then
            pendingAuto = nil
            pendingCast = false
        else
            pendingAuto = targetKey
            pendingCast = false
            retryElapsed = 0
        end
    else
        pendingAuto = nil
        showSuggestion(match)
        setStatus("")
    end
end

evaluate = function(force)
    if not db then
        return
    end
    if dismissed and dismissed.zone ~= GetRealZoneText() then
        dismissed = nil
    end
    rememberLocations(GetRealZoneText(), GetSubZoneText())
    local match, reason = getTarget()
    applyTarget(match, reason, force)
    if window and window:IsShown() then refreshStatus() end
end

getSetNames = function()
    local available, names, seen = {}, {}, {}
    for _, id in ipairs(C_EquipmentSet.GetEquipmentSetIDs() or {}) do
        local name = C_EquipmentSet.GetEquipmentSetInfo(id)
        if name then
            available[name] = true
        end
    end
    for _, name in ipairs(db.setOrder or {}) do
        if available[name] and not seen[name] then
            names[#names + 1] = name
            seen[name] = true
        end
    end
    local newNames = {}
    for name in pairs(available) do
        if not seen[name] then
            newNames[#newNames + 1] = name
        end
    end
    table.sort(newNames)
    for _, name in ipairs(newNames) do
        names[#names + 1] = name
    end
    db.setOrder = names
    return names
end

local function setIcon(name)
    local id = C_EquipmentSet.GetEquipmentSetID(name)
    if id then
        local _, icon = C_EquipmentSet.GetEquipmentSetInfo(id)
        if icon then
            return icon
        end
    end
    return "Interface/Icons/INV_Misc_QuestionMark"
end

local function closeSetMenu()
    if setMenu then
        setMenu:Hide()
    end
end

local function styleTab(tab, selected)
    local border = selected and accentColor or { 0.16, 0.3, 0.38 }
    tab:ClearAllPoints()
    -- The selected tab covers the panel's top edge so it opens into its page.
    tab:SetPoint("BOTTOMLEFT", tab.panel, "TOPLEFT", tab.x, selected and -1 or 0)
    tab:SetHeight(selected and 28 or 24)
    if selected then
        tab.background:SetColorTexture(panelColor[1], panelColor[2], panelColor[3], 1)
        tab.label:SetTextColor(1, 1, 1)
    else
        tab.background:SetColorTexture(0.035, 0.045, 0.065, 1)
        tab.label:SetTextColor(0.6, 0.66, 0.72)
    end
    for _, edge in ipairs(tab.edges) do
        edge:SetColorTexture(border[1], border[2], border[3], 1)
    end
    tab.accent:SetShown(selected)
    tab.selected = selected
end

local function selectTab(active)
    closeSetMenu()
    local group = active.tabGroup
    group.activePage = active
    for _, page in ipairs(group.pages) do
        styleTab(page.tab, page == active)
        page:SetShown(page == active)
    end
end

local function showSettings()
    if not window then
        window = createWindow()
    end
    -- Keep the pending suggestion so closing settings can recheck it against the current rules.
    setSuggestionVisual(nil)
    window.assignmentsTab.biomes.selectedBiome = nil
    window.assignmentsTab.zones.selectedBiome = nil
    selectTab(window.rulesTab)
    refreshWindow()
    window:Show()
end

showSetMenu = function(anchor)
    if anchor then menuAnchor = anchor end
    local gearButton = menuAnchor
    if not setMenu then
        setMenu = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
        setMenu:SetFrameStrata("DIALOG")
        setMenu:SetClampedToScreen(true)
        setMenu:SetBackdrop({ bgFile = "Interface/Buttons/WHITE8X8",
            edgeFile = "Interface/Buttons/WHITE8X8", edgeSize = 1 })
        setMenu:SetBackdropColor(0.055, 0.07, 0.1, 0.95)
        setMenu:SetBackdropBorderColor(accentColor[1], accentColor[2], accentColor[3], 1)
    end
    local names = getSetNames()
    local count = #names
    if count == 0 then
        closeSetMenu()
        setStatus("No equipment sets. Create one in the Equipment Manager.")
        return
    end
    local settings = gearButton.menuSettings
    local icons, labels = settings.display ~= "NAMES", settings.display ~= "ICONS"
    local width = labels and (icons and 156 or 132) or 26
    local height = icons and 26 or 22
    local switch = gearButton.switch
    local gap = switch and switch:IsShown() and switch:GetWidth() + 2 * switchGap or 0
    local cellPosition = layoutFlyout(setMenu, gearButton, count, width, height, gap)
    local fullWidth, fullHeight = setMenu:GetWidth(), setMenu:GetHeight()
    local viewWidth, viewHeight = math.min(fullWidth, UIParent:GetWidth()), math.min(fullHeight, UIParent:GetHeight())
    local scrolling = fullWidth > viewWidth or fullHeight > viewHeight
    local parent = setMenu
    if scrolling then
        if not setMenu.scroll then
            local scroll = CreateFrame("ScrollFrame", nil, setMenu)
            scroll:SetAllPoints(setMenu)
            scroll:EnableMouseWheel(true)
            local content = CreateFrame("Frame", nil, scroll)
            scroll:SetScrollChild(content)
            scroll.content = content
            scroll:SetScript("OnMouseWheel", function(self, delta)
                if IsShiftKeyDown() or self.maxY == 0 then
                    self:SetHorizontalScroll(math.max(0, math.min(self.maxX, self:GetHorizontalScroll() - delta * self.stepX)))
                else
                    self:SetVerticalScroll(math.max(0, math.min(self.maxY, self:GetVerticalScroll() - delta * self.stepY)))
                end
            end)
            setMenu.scroll = scroll
        end
        local scroll = setMenu.scroll
        scroll.content:SetSize(fullWidth, fullHeight)
        scroll.maxX, scroll.maxY = fullWidth - viewWidth, fullHeight - viewHeight
        scroll.stepX, scroll.stepY = width, height
        local firstX, firstY = cellPosition(1)
        scroll:SetHorizontalScroll(math.max(0, math.min(scroll.maxX, firstX)))
        scroll:SetVerticalScroll(math.max(0, math.min(scroll.maxY, -firstY)))
        scroll:Show()
        setMenu:SetSize(viewWidth, viewHeight)
        parent = scroll.content
    elseif setMenu.scroll then
        setMenu.scroll:Hide()
    end
    local function showButton(index, label, iconFileID, onClick)
        local menuButton = quickSetButtons[index]
        if not menuButton then
            menuButton = CreateFrame("Button", nil, parent)
            menuButton.background = menuButton:CreateTexture(nil, "BACKGROUND")
            menuButton.background:SetAllPoints()
            menuButton.background:SetColorTexture(0.055, 0.07, 0.1, 0.93)
            menuButton:SetHighlightTexture("Interface/Buttons/ButtonHilight-Square", "ADD")
            menuButton:GetHighlightTexture():SetAllPoints(menuButton)
            menuButton.icon = menuButton:CreateTexture(nil, "ARTWORK")
            menuButton.icon:SetSize(20, 20)
            menuButton.label = menuButton:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            menuButton.label:SetWordWrap(false)
            menuButton:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(self.itemName)
                if setMenu.scroll and setMenu.scroll:IsShown() then
                    GameTooltip:AddLine("Mouse wheel: scroll. Shift-mouse wheel: scroll sideways.", 1, 1, 1, true)
                end
                GameTooltip:Show()
            end)
            menuButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
            quickSetButtons[index] = menuButton
        end
        menuButton:SetParent(parent)
        local x, y = cellPosition(index)
        menuButton:SetSize(width - 2, height - 2)
        menuButton:ClearAllPoints()
        menuButton:SetPoint("TOPLEFT", 1 + x, -1 + y)
        menuButton.itemName = label
        menuButton.icon:ClearAllPoints()
        menuButton.icon:SetPoint(labels and "LEFT" or "CENTER", labels and 4 or 0, 0)
        menuButton.icon:SetTexture(iconFileID)
        menuButton.icon:SetShown(icons)
        menuButton.label:ClearAllPoints()
        menuButton.label:SetPoint("LEFT", icons and labels and 28 or 4, 0)
        menuButton.label:SetPoint("RIGHT", -4, 0)
        menuButton.label:SetText(labels and label or "")
        menuButton.label:SetShown(labels)
        menuButton:SetScript("OnClick", onClick)
        menuButton:Show()
    end

    for index, name in ipairs(names) do
        local setName = name
        showButton(index, setName, setIcon(name), function()
            if not settings.keepOpen then closeSetMenu() end
            if equipSet(setName, "chosen from the quick list")
                and pendingSuggestion and pendingSuggestion.name == setName then
                clearSuggestion()
            end
        end)
    end
    for i = count + 1, #quickSetButtons do
        quickSetButtons[i]:Hide()
    end
    setMenu:Show()
end

local function positionOnMap()
    local gearButton = minimapButton
    gearButton:ClearAllPoints()
    gearButton:SetPoint("CENTER", Minimap, "CENTER",
        math.cos(db.mapAngle) * (Minimap:GetWidth() / 2 + minimapOffset),
        math.sin(db.mapAngle) * (Minimap:GetHeight() / 2 + minimapOffset))
end

local function positionFloatingButton()
    local gearButton = floatingButton
    gearButton:ClearAllPoints()
    gearButton:SetPoint("CENTER", UIParent, "CENTER", db.buttonX, db.buttonY)
end

local function updateGearButton()
    positionOnMap()
    positionFloatingButton()
    floatingButton:SetSize(db.buttonSize, db.buttonSize)
    floatingButton.resize:SetShown(not db.buttonLocked)
    minimapButton:SetShown(db.showMinimapButton)
    floatingButton:SetShown(db.floatingButton)
end

local function dragAroundMap()
    local x, y = GetCursorPosition()
    local cx, cy = Minimap:GetCenter()
    local scale = Minimap:GetEffectiveScale()
    db.mapAngle = math.atan2(y / scale - cy, x / scale - cx)
    positionOnMap()
end

local function suggestionClick(_, mouseButton)
    GameTooltip:Hide()
    if mouseButton == "RightButton" then
        dismissSuggestion()
    else
        acceptSuggestion(IsShiftKeyDown())
    end
end

local function suggestionHints()
    GameTooltip:AddLine("Left-click: equip once. Right-click: dismiss.", 1, 1, 1)
    GameTooltip:AddLine("Shift-left-click: auto-equip for this rule.", 1, 1, 1)
end

local function createFloatingIndicators(button)
    local glow = CreateFrame("Frame", nil, button, "BackdropTemplate")
    button.glow = glow
    glow:SetPoint("TOPLEFT", -3, 3)
    glow:SetPoint("BOTTOMRIGHT", 3, -3)
    glow:SetBackdrop({ bgFile = "Interface/Buttons/WHITE8X8", edgeFile = "Interface/Buttons/WHITE8X8", edgeSize = 3 })
    glow:SetBackdropColor(1, 0.7, 0.1, 0.25)
    glow:SetBackdropBorderColor(1, 0.85, 0.1, 1)
    local light = glow:CreateTexture(nil, "OVERLAY")
    light:SetPoint("TOPLEFT", -8, 8)
    light:SetPoint("BOTTOMRIGHT", 8, -8)
    light:SetTexture("Interface/Buttons/ButtonHilight-Square")
    light:SetBlendMode("ADD")
    light:SetVertexColor(1, 0.8, 0.15)
    glow:SetScript("OnUpdate", function(self)
        self:SetAlpha(0.8 + 0.2 * math.sin(GetTime() * 6))
    end)
    glow:Hide()

    local switch = CreateFrame("Button", nil, button, "BackdropTemplate")
    button.switch = switch
    switch:SetClampedToScreen(true)
    switch:SetBackdrop({ bgFile = "Interface/Buttons/WHITE8X8", edgeFile = "Interface/Buttons/WHITE8X8", edgeSize = 1 })
    switch:SetBackdropColor(0.055, 0.07, 0.1, 0.98)
    switch:SetBackdropBorderColor(1, 0.8, 0.1, 1)
    switch:SetHighlightTexture("Interface/Buttons/ButtonHilight-Square", "ADD")
    -- Draw two opposing arrows without relying on a font glyph or a client-specific atlas.
    for _, sign in ipairs({ 1, -1 }) do
        local bar = switch:CreateTexture(nil, "ARTWORK")
        bar:SetSize(14, 2)
        bar:SetPoint("CENTER", -sign, 4 * sign)
        bar:SetColorTexture(1, 0.84, 0.15, 1)
        for i = 0, 3 do
            local tip = switch:CreateTexture(nil, "ARTWORK")
            tip:SetSize(1, 8 - i * 2)
            tip:SetPoint("CENTER", (5 + i) * sign, 4 * sign)
            tip:SetColorTexture(1, 0.84, 0.15, 1)
        end
    end
    switch:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    switch:SetScript("OnClick", suggestionClick)
    switch:SetScript("OnEnter", function(self)
        local _, suggested = statusLines(getTarget())
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Suggested gear change")
        GameTooltip:AddLine(suggested, 0.55, 0.82, 1, true)
        suggestionHints()
        GameTooltip:Show()
    end)
    switch:SetScript("OnLeave", function() GameTooltip:Hide() end)
    switch:Hide()
end

local function createGearButton(onMap)
    local getMetadata = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    local version = getMetadata and getMetadata(addonName, "Version")
    local parent = onMap and Minimap or UIParent
    local button = CreateFrame("Button", onMap and "ForeverGearSwitcherButton" or "ForeverGearSwitcherFloatingButton", parent)
    button.menuSettings = onMap and db.minimapMenu or db.floatingMenu
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(parent:GetFrameLevel() + 5)
    button:SetHighlightTexture(onMap and "Interface/Minimap/UI-Minimap-ZoomButton-Highlight"
        or "Interface/Buttons/ButtonHilight-Square", "ADD")
    button:GetHighlightTexture():SetAllPoints(button)
    if onMap then
        button:SetNormalTexture(gearTexture)
        button:SetPushedTexture("Interface/PaperDollInfoFrame/UI-GearManager-Button-Pushed")
        button:SetSize(31, 31)
        button.border = button:CreateTexture(nil, "OVERLAY")
        button.border:SetTexture("Interface/Minimap/MiniMap-TrackingBorder")
        button.border:SetSize(53, 53)
        button.border:SetPoint("TOPLEFT")
        local mask = button:CreateMaskTexture()
        mask:SetTexture("Interface/CharacterFrame/TempPortraitAlphaMask",
            "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetSize(24, 24)
        mask:SetPoint("CENTER")
        button:GetNormalTexture():AddMaskTexture(mask)
        button:GetPushedTexture():AddMaskTexture(mask)
    else
        local icon = "Interface/AddOns/ForeverGearSwitcher/Icon"
        button:SetNormalTexture(icon)
        button:SetPushedTexture(icon)
        button:GetPushedTexture():SetVertexColor(0.65, 0.65, 0.65)
        for _, texture in ipairs({ button:GetNormalTexture(), button:GetPushedTexture() }) do
            texture:ClearAllPoints()
            texture:SetAllPoints()
        end
        createFloatingIndicators(button)
        button:SetMovable(true)
        local grip = CreateFrame("Button", nil, button)
        button.resize = grip
        grip:SetSize(14, 14)
        grip:SetPoint("BOTTOMRIGHT")
        grip:SetNormalTexture("Interface/ChatFrame/UI-ChatIM-SizeGrabber-Up")
        grip:SetHighlightTexture("Interface/ChatFrame/UI-ChatIM-SizeGrabber-Highlight")
        grip:SetPushedTexture("Interface/ChatFrame/UI-ChatIM-SizeGrabber-Down")
        grip:RegisterForDrag("LeftButton")
        grip:SetScript("OnDragStart", function(self)
            if db.buttonLocked then return end
            closeSetMenu()
            local startX, startY = GetCursorPosition()
            local size, scale = db.buttonSize, button:GetEffectiveScale()
            self:SetScript("OnUpdate", function()
                local x, y = GetCursorPosition()
                -- Project onto the corner's diagonal to resize square around the center.
                db.buttonSize = math.max(minButtonSize, math.min(maxButtonSize,
                    math.floor(size + ((x - startX) - (y - startY)) / scale + 0.5)))
                button:SetSize(db.buttonSize, db.buttonSize)
            end)
        end)
        local function stopResize(self)
            self:SetScript("OnUpdate", nil)
            if button.switch:IsShown() then positionSwitch() end
        end
        grip:SetScript("OnDragStop", stopResize)
        grip:SetScript("OnHide", stopResize)
    end
    button:SetClampedToScreen(true)
    button:RegisterForDrag("LeftButton")
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp")
    button:SetScript("OnDragStart", function(self)
        closeSetMenu()
        if onMap then
            self:SetScript("OnUpdate", dragAroundMap)
        elseif not db.buttonLocked then
            self:StartMoving()
            self.isMoving = true
        end
    end)
    local function stopDrag(self)
        self:SetScript("OnUpdate", nil)
        if not self.isMoving then
            return
        end
        self:StopMovingOrSizing()
        self:SetUserPlaced(false)
        self.isMoving = false
        local x, y = self:GetCenter()
        local parentX, parentY = UIParent:GetCenter()
        if x and y and parentX and parentY then
            db.buttonX, db.buttonY = x - parentX, y - parentY
            positionFloatingButton()
            if self.switch:IsShown() then positionSwitch() end
        end
    end
    button:SetScript("OnDragStop", stopDrag)
    button:SetScript("OnHide", function(self)
        stopDrag(self)
        if menuAnchor == self then closeSetMenu() end
    end)
    button:SetScript("OnEnter", function(self)
        local equippedLine, suggestedLine = statusLines(getTarget())
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Forever Gear Switcher" .. (version and " " .. version or ""))
        GameTooltip:AddLine(equippedLine, 0.55, 0.82, 1, true)
        GameTooltip:AddLine(suggestedLine, 0.55, 0.82, 1, true)
        if not onMap and self.glow:IsShown() then
            suggestionHints()
            GameTooltip:AddLine("Ctrl-left-click: equipment sets. Ctrl-right-click: settings.", 1, 1, 1)
        else
            GameTooltip:AddLine("Left-click: equipment sets", 1, 1, 1)
            GameTooltip:AddLine("Right-click: open settings", 1, 1, 1)
        end
        if not onMap then
            GameTooltip:AddLine("Middle-click to lock or unlock. When unlocked, drag the corner to resize.", 1, 1, 1, true)
            GameTooltip:AddLine(db.buttonLocked and "Locked" or "Unlocked", 1, 1, 1)
        else
            GameTooltip:AddLine("Drag around the minimap", 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:SetScript("OnClick", function(self, mouseButton)
        if mouseButton == "MiddleButton" then
            if not onMap then
                closeSetMenu()
                db.buttonLocked = not db.buttonLocked
                updateGearButton()
                refreshWindow()
                GameTooltip:Hide()
            end
        elseif not onMap and self.glow:IsShown() and not IsControlKeyDown() then
            suggestionClick(self, mouseButton)
        elseif mouseButton == "RightButton" then
            showSettings()
        elseif setMenu and setMenu:IsShown() and menuAnchor == self then
            closeSetMenu()
        else
            showSetMenu(self)
        end
    end)
    return button
end

local function getCellValue(key, spec)
    local field = ruleByKey[key].enabledKey
    if field then return db[field][spec] end
    return ruleSet(key, spec)
end

local function setCellValue(key, spec, value)
    local field = ruleByKey[key].enabledKey
    if field then
        db[field][spec] = value
    else
        setRuleSet(key, spec, value)
    end
end

local function refreshRuleRow(row, key, dual)
    local rule = ruleByKey[key]
    if rule.enabledKey then
        for spec, button in ipairs(row.specToggles) do
            button:SetShown(spec == 1 or dual)
            button:SetText(db[rule.enabledKey][spec] and "Enabled" or "Off")
        end
        row.mode:SetText(modeLabels[db.suggestChangesByRule[key]] or "Global behavior")
        return
    end
    for spec, cell in ipairs(row.cells) do
        local value = getCellValue(key, spec)
        cell:SetText(value or "None")
    end
    if row.shared then
        row.shared:SetShown(dual)
    else
        row.cells[2]:SetShown(dual)
        row.copy:SetShown(dual)
    end
    row.mode:SetText(modeLabels[db.suggestChangesByRule[key]] or "Global behavior")
end

refreshWindow = function()
    if not window then
        return
    end
    window.enabled:SetChecked(db.enabled)
    window.suggestChanges:SetChecked(db.suggestChanges)
    window.showSetIcons:SetChecked(db.showSetIcons)
    window.minimapButton:SetChecked(db.showMinimapButton)
    window.floatingButton:SetChecked(db.floatingButton)
    window.buttonLocked:SetChecked(db.buttonLocked)
    window.buttonLocked:SetEnabled(db.floatingButton)
    window.buttonLocked.label:SetAlpha(db.floatingButton and 1 or 0.5)
    window.minimapMenu.setEnabled(db.showMinimapButton)
    window.floatingMenu.setEnabled(db.floatingButton)
    local dual = hasSecondarySpec()
    window.secondaryHeader:SetShown(dual)
    for index, key in ipairs(db.ruleOrder) do
        local row = window.rows[key]
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 10, -140 - (index - 1) * 32)
        row.label:SetText(index .. ".  " .. ruleByKey[key].label)
        refreshRuleRow(row, key, dual)
    end
    refreshRuleRow(window.fallbackRow, fallbackRule.key, dual)
    refreshStatus()
    if window:IsShown() and window.setsTab:IsShown() then
        refreshSetOrder(window.setsTab)
    end
    local assignments = window.assignmentsTab
    if window:IsShown() and assignments:IsShown() then
        if assignments.activePage == assignments.target then
            refreshTargets(assignments.target)
        else
            refreshBiomes(assignments.activePage)
        end
    end
end

local function createDropdown(parent, width, title, populate)
    local dropdown = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    dropdown:SetSize(width, 24)
    dropdown:SetText("None")
    local text = dropdown:GetFontString()
    if text then
        text:ClearAllPoints()
        text:SetPoint("LEFT", 8, 0)
        text:SetPoint("RIGHT", -22, 0)
        text:SetJustifyH("LEFT")
        text:SetWordWrap(false)
    end
    local arrow = dropdown:CreateTexture(nil, "OVERLAY")
    arrow:SetSize(20, 20)
    arrow:SetPoint("RIGHT", -3, 0)
    arrow:SetTexture("Interface/ChatFrame/UI-ChatIcon-ScrollDown-Up")
    dropdown:SetScript("OnClick", function(self)
        MenuUtil.CreateContextMenu(self, function(_, menu)
            menu:CreateTitle(title)
            populate(menu)
        end)
    end)
    return dropdown
end

local function optionDropdown(parent, width, title, settings, key, options, labels, onChange)
    local dropdown
    dropdown = createDropdown(parent, width, title, function(menu)
        for _, option in ipairs(options) do
            local value = option
            menu:CreateRadio(labels[value], function() return settings[key] == value end, function()
                settings[key] = value
                dropdown:SetText(labels[value])
                if onChange then onChange() end
            end)
        end
    end)
    dropdown:SetText(labels[settings[key]])
    return dropdown
end

local function createSetDropdown(parent, width, getValue, setValue)
    return createDropdown(parent, width, "Choose an equipment set", function(menu)
        local function selectSet(name)
            setValue(name)
            refreshWindow()
            evaluate(true)
        end
        menu:CreateRadio("None", function() return getValue() == nil end, function() selectSet(nil) end)
        for _, name in ipairs(getSetNames()) do
            local setName = name
            local icon = db.showSetIcons and ("|T" .. setIcon(name) .. ":16:16|t ") or ""
            menu:CreateRadio(icon .. name, function() return getValue() == setName end,
                function() selectSet(setName) end)
        end
    end)
end

-- Two overlapping sheets, drawn with plain textures so the icon exists in every client.
local function createCopyButton(parent, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(18, 18)
    for index, offset in ipairs({ { 2, -1 }, { 6, -5 } }) do
        local layer = index == 1 and "BORDER" or "ARTWORK"
        local edge = button:CreateTexture(nil, layer, nil, 0)
        edge:SetSize(10, 12)
        edge:SetPoint("TOPLEFT", offset[1], offset[2])
        edge:SetColorTexture(0.72, 0.84, 0.95, 1)
        local fill = button:CreateTexture(nil, layer, nil, 1)
        fill:SetSize(8, 10)
        fill:SetPoint("TOPLEFT", offset[1] + 1, offset[2] - 1)
        fill:SetColorTexture(0.1, 0.16, 0.22, 1)
    end
    button:SetHighlightTexture("Interface/Buttons/ButtonHilight-Square", "ADD")
    button:SetScript("OnClick", onClick)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Duplicate primary spec")
        GameTooltip:AddLine("Use the primary spec value for the secondary spec.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return button
end

local function createDragRow(parent, list, orderKey, width, height)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(width, height)
    row:RegisterForDrag("LeftButton")
    row:SetHighlightTexture("Interface/QuestFrame/UI-QuestTitleHighlight", "ADD")
    if not list.dropMarker then
        local marker = CreateFrame("Frame", nil, parent)
        marker:SetFrameLevel(parent:GetFrameLevel() + 8)
        marker:SetHeight(3)
        local line = marker:CreateTexture(nil, "OVERLAY")
        line:SetAllPoints()
        line:SetColorTexture(0.42, 0.85, 1, 1)
        marker:Hide()
        list.dropMarker = marker
    end
    local marker = list.dropMarker
    local target, before
    local function updateTarget(self, elapsed)
        target = nil
        marker:Hide()
        local scroll = list.scroll
        local _, cursorY = GetCursorPosition()
        local y = cursorY / parent:GetEffectiveScale()
        if scroll then
            if not scroll:IsMouseOver() then
                return
            end
            local scrollY = cursorY / scroll:GetEffectiveScale()
            local direction = scrollY > scroll:GetTop() - 18 and -1
                or (scrollY < scroll:GetBottom() + 18 and 1 or 0)
            if direction ~= 0 then
                local offset = scroll:GetVerticalScroll() + direction * elapsed * 200
                scroll:SetVerticalScroll(math.max(0, math.min(offset, scroll:GetVerticalScrollRange())))
            end
        elseif not parent:IsMouseOver() then
            return
        end
        local closest, top, bottom
        for _, candidate in pairs(list.rows) do
            if candidate:IsShown() then
                local _, center = candidate:GetCenter()
                if center then
                    top = math.max(top or center, center)
                    bottom = math.min(bottom or center, center)
                    if not closest or math.abs(y - center) < closest then
                        target, before, closest = candidate, y >= center, math.abs(y - center)
                    end
                end
            end
        end
        if target and not scroll and (y > top + height / 2 + 8 or y < bottom - height / 2 - 8) then
            target = nil
        end
        if target then
            local edge = before and "TOP" or "BOTTOM"
            marker:ClearAllPoints()
            marker:SetPoint("LEFT", target, edge .. "LEFT", 0, before and 1 or -1)
            marker:SetPoint("RIGHT", target, edge .. "RIGHT", 0, before and 1 or -1)
            marker:Show()
        end
    end
    local function cancel(self)
        self:SetScript("OnUpdate", nil)
        self:SetAlpha(1)
        marker:Hide()
        target = nil
    end
    row:SetScript("OnDragStart", function(self)
        self:SetAlpha(0.5)
        self:SetScript("OnUpdate", updateTarget)
    end)
    row:SetScript("OnHide", cancel)
    row:SetScript("OnDragStop", function(self)
        updateTarget(self, 0)
        local order = db[orderKey]
        local from, to
        for index, value in ipairs(order) do
            if self.value == value then from = index end
            if target and target.value == value then to = index end
        end
        if from and to then
            if not before then to = to + 1 end
            if from < to then to = to - 1 end
        end
        cancel(self)
        if from and to and from ~= to then
            table.insert(order, to, table.remove(order, from))
            categoryOrder[orderKey] = nil
            itemCache = {}
            if orderKey == "setOrder" and setMenu and setMenu:IsShown() then showSetMenu() end
            refreshWindow()
            evaluate(false)
        end
    end)
    return row
end

refreshSetOrder = function(page)
    local width, step = page.content:GetWidth(), 22
    for _, row in ipairs(page.rows) do
        row:Hide()
    end
    local names = getSetNames()
    for index, name in ipairs(names) do
        local row = page.rows[index]
        if not row then
            row = createDragRow(page.content, page, "setOrder", width, step - 1)
            row:SetPoint("TOPLEFT", 0, -(index - 1) * step)
            row.autoEquip = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
            row.autoEquip:SetSize(20, 20)
            row.autoEquip:SetPoint("LEFT")
            row.autoEquip:SetScript("OnClick", function(self)
                db.autoEquipSets[row.value] = self:GetChecked() and true or nil
                local match = getTarget()
                if match and match.name == row.value then evaluate(true) end
            end)
            row.icon = row:CreateTexture(nil, "ARTWORK")
            row.icon:SetSize(18, 18)
            row.icon:SetPoint("LEFT", row.autoEquip, "RIGHT", 4, 0)
            row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            row.label:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
            row.label:SetWidth(width - 52)
            row.label:SetJustifyH("LEFT")
            row.label:SetWordWrap(false)
            page.rows[index] = row
        end
        row.value = name
        row.autoEquip:SetChecked(db.autoEquipSets[name] == true)
        row.label:SetText(name)
        row.icon:SetTexture(setIcon(name))
        row:Show()
    end
    page.content:SetHeight(math.max(#names * step, 1))
end

local function createPanel()
    local frame = CreateFrame("Frame", "ForeverGearSwitcherWindow", UIParent, "BackdropTemplate")
    frame:Hide()
    frame:SetSize(650, 540)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("HIGH")
    frame:SetClampedToScreen(true)
    frame:SetBackdrop({
        bgFile = "Interface/Buttons/WHITE8X8",
        edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
        edgeSize = 12,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    frame:SetBackdropColor(0.055, 0.07, 0.1, 0.98)
    frame:SetBackdropBorderColor(accentColor[1], accentColor[2], accentColor[3], 0.9)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)
    frame.panel = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    frame.panel:SetPoint("TOPLEFT", 12, -44)
    frame.panel:SetPoint("BOTTOMRIGHT", -12, 46)
    frame.panel:SetBackdrop({ bgFile = "Interface/Buttons/WHITE8X8", edgeFile = "Interface/Buttons/WHITE8X8", edgeSize = 1 })
    frame.panel:SetBackdropColor(panelColor[1], panelColor[2], panelColor[3], 1)
    frame.panel:SetBackdropBorderColor(accentColor[1], accentColor[2], accentColor[3], 1)
    frame.pages = {}
    frame.rows = {}
    return frame
end

local function createTab(frame, title)
    local page = CreateFrame("Frame", nil, frame)
    page.tabGroup = frame
    page:SetFrameLevel(frame.panel:GetFrameLevel() + 1)
    page:SetPoint("TOPLEFT", frame.panel, "TOPLEFT")
    page:SetPoint("BOTTOMRIGHT", frame.panel, "BOTTOMRIGHT")
    page:Hide()
    local tab = CreateFrame("Button", nil, frame)
    local width = frame.rows and (title == "Biomes, zones & targets" and 210 or 125) or 188
    tab:SetWidth(width)
    tab:SetFrameLevel(frame.panel:GetFrameLevel() + 2)
    local previous = frame.pages[#frame.pages]
    tab.panel, tab.x = frame.panel, previous and (previous.tab.x + previous.tab:GetWidth() + 4) or 10
    tab.background = tab:CreateTexture(nil, "BACKGROUND")
    tab.background:SetAllPoints()
    tab.edges = {}
    for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local edge = tab:CreateTexture(nil, "BORDER")
        edge:SetPoint(side[1])
        edge:SetPoint(side[2])
        if side[2] == "TOPRIGHT" then edge:SetHeight(1) else edge:SetWidth(1) end
        tab.edges[#tab.edges + 1] = edge
    end
    tab.accent = tab:CreateTexture(nil, "ARTWORK")
    tab.accent:SetPoint("TOPLEFT", 1, -1)
    tab.accent:SetPoint("TOPRIGHT", -1, -1)
    tab.accent:SetHeight(2)
    tab.accent:SetColorTexture(0.4, 0.78, 1, 1)
    tab:SetHighlightTexture("Interface/QuestFrame/UI-QuestTitleHighlight", "ADD")
    tab.label = tab:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    tab.label:SetPoint("CENTER", 0, -1)
    tab.label:SetText(title)
    tab:SetScript("OnClick", function() selectTab(page) end)
    page.tab = tab
    frame.pages[#frame.pages + 1] = page
    styleTab(tab, false)
    return page
end

local function addScrollList(frame, x, top, width, bottom)
    local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", x, -top)
    scroll:SetPoint("BOTTOMLEFT", x, bottom or 8)
    scroll:SetWidth(width)
    frame.scroll = scroll
    frame.rows = {}
    frame.content = CreateFrame("Frame", nil, scroll)
    frame.content:SetSize(width, 1)
    scroll:SetScrollChild(frame.content)
end

local function checkbox(parent, x, y, text, onClick)
    local button = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    button:SetPoint("TOPLEFT", x, -y)
    button.label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    button.label:SetPoint("LEFT", button, "RIGHT", 2, 0)
    button.label:SetText(text)
    button:SetScript("OnClick", onClick)
    return button
end

local function ruleChanged()
    refreshWindow()
    evaluate(true)
end

local ruleColumns = { 130, 280 }

local function addRuleCells(row, key)
    local rule = ruleByKey[key]
    row.cells = {}
    for spec, x in ipairs(rule.enabledKey and {} or ruleColumns) do
        if rule.shared and spec == 2 then break end
        local cellSpec = spec
        local cell
        cell = createSetDropdown(row, 144, function() return ruleSet(key, cellSpec) end,
            function(name) setRuleSet(key, cellSpec, name) end)
        cell:SetPoint("LEFT", x, 0)
        row.cells[spec] = cell
    end
    if rule.enabledKey then
        row.specToggles = {}
        for spec, x in ipairs(ruleColumns) do
            local toggle = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
            toggle:SetSize(76, 24)
            toggle:SetPoint("LEFT", x, 0)
            toggle:SetScript("OnClick", function()
                setCellValue(key, spec, not getCellValue(key, spec))
                ruleChanged()
            end)
            row.specToggles[spec] = toggle
        end
        row.link = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        row.link:SetSize(88, 24)
        row.link:SetPoint("LEFT", 360, 0)
        row.link:SetText("Assignments")
        row.link:SetScript("OnClick", function()
            local assignments = window.assignmentsTab
            selectTab(assignments)
            selectTab(key == "zone" and assignments.zones or key == "biome" and assignments.biomes
                or assignments.target)
        end)
    elseif rule.shared then
        row.shared = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.shared:SetPoint("LEFT", ruleColumns[2] + 4, 0)
        row.shared:SetText("Same for both specs")
    else
        row.copy = createCopyButton(row, function()
            setCellValue(key, 2, getCellValue(key, 1))
            ruleChanged()
        end)
        row.copy:SetPoint("LEFT", 428, 0)
    end
    row.mode = createDropdown(row, 150, "Rule behavior", function(menu)
        local function option(value)
            local label = modeLabels[value] or "Global behavior"
            menu:CreateRadio(label, function() return db.suggestChangesByRule[key] == value end, function()
                db.suggestChangesByRule[key] = value
                ruleChanged()
            end)
        end
        option(nil)
        option(true)
        option(false)
        option("ignore")
    end)
    row.mode:SetPoint("LEFT", 452, 0)
end

local function createRulesTab(frame)
    local page = createTab(frame, "Rules")
    frame.enabled = checkbox(page, 10, 8, "Enable automatic switching", function(self)
        db.enabled = self:GetChecked() and true or false
        evaluate(true)
    end)
    frame.suggestChanges = checkbox(page, 10, 36, "Suggest set changes", function(self)
        db.suggestChanges = self:GetChecked() and true or false
        evaluate(true)
    end)
    frame.suggestionMethod = optionDropdown(page, 190, "Suggestion method", db, "suggestionMethod",
        { "POPUP", "GLOW", "SWITCH" }, suggestionLabels)
    frame.suggestionMethod:SetPoint("TOPRIGHT", -16, -34)
    local methodLabel = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    methodLabel:SetPoint("RIGHT", frame.suggestionMethod, "LEFT", -6, 0)
    methodLabel:SetText("Suggestion method:")
    local methodHint = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    methodHint:SetPoint("TOPRIGHT", -18, -68)
    methodHint:SetText("When the floating button is hidden, suggestions use a popup.")
    frame.showSetIcons = checkbox(page, 10, 64, "Show set icons in set menus", function(self)
        db.showSetIcons = self:GetChecked() and true or false
    end)

    local hint = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", 14, -98)
    hint:SetText("Drag rules to change priority. The first match wins, skipping ignored rules and dismissed suggestions.")
    local headers = { { "Rule", 14 }, { specLabels[1], 148 }, { specLabels[2], 298 }, { "Mode", 470 } }
    for index, header in ipairs(headers) do
        local text = page:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        text:SetPoint("TOPLEFT", header[2], -120)
        text:SetText(header[1])
        if index == 3 then frame.secondaryHeader = text end
    end
    for _, rule in ipairs(rules) do
        local key = rule.key
        local row = createDragRow(page, frame, "ruleOrder", 606, 30)
        row.value = key
        row.label = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.label:SetPoint("LEFT", 4, 0)
        addRuleCells(row, key)
        frame.rows[key] = row
    end

    local top = 140 + #rules * 32 + 6
    local separator = page:CreateTexture(nil, "ARTWORK")
    separator:SetPoint("TOPLEFT", 10, -top + 3)
    separator:SetSize(606, 1)
    separator:SetColorTexture(accentColor[1], accentColor[2], accentColor[3], 0.5)
    local fallback = CreateFrame("Frame", nil, page)
    fallback:SetSize(606, 30)
    fallback:SetPoint("TOPLEFT", 10, -top)
    fallback.label = fallback:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fallback.label:SetPoint("LEFT", 4, 0)
    fallback.label:SetText(fallbackRule.label)
    addRuleCells(fallback, fallbackRule.key)
    frame.fallbackRow = fallback
    local fallbackHint = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fallbackHint:SetPoint("TOPLEFT", 14, -top - 34)
    fallbackHint:SetText("Default gear applies when no rule above matches. None leaves that rule unused for the spec.")

    return page
end

local function toggleZone(page, row, checked)
    setZoneInBiome(row.zone, page.selectedBiome, checked)
    refreshWindow()
    evaluate(false)
end

local function createZoneRow(page, index, step)
    local row = CreateFrame("Button", nil, page.content)
    row:SetSize(page.content:GetWidth(), step)
    row:SetPoint("TOPLEFT", 0, -(index - 1) * step)
    row:SetHighlightTexture("Interface/QuestFrame/UI-QuestTitleHighlight", "ADD")
    row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    row.check:SetSize(step, step)
    row.check:SetPoint("LEFT")
    row.check:SetScript("OnClick", function(self) toggleZone(page, row, self:GetChecked()) end)
    row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.label:SetPoint("LEFT", step + 4, 0)
    row.label:SetPoint("RIGHT", -82, 0)
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(false)
    row.kind = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.kind:SetPoint("RIGHT", -4, 0)
    row.kind:SetTextColor(0.6, 0.67, 0.74)
    row:SetScript("OnClick", function()
        if row.zone then
            row.check:SetChecked(not row.check:GetChecked())
            toggleZone(page, row, row.check:GetChecked())
        end
    end)
    page.rows[index] = row
    return row
end

local function groupZoneRows(names, key, query)
    local roots, children, indented = {}, {}, {}
    local function matches(name) return name:lower():find(query, 1, true) end
    for _, name in ipairs(names) do
        local parent = db.locationParents[name] or zoneData.subzoneParents[name]
        if validSetName(parent) and parent ~= name and db.knownLocations[name] ~= "Zone" then
            if matches(name) or matches(parent) then
                children[parent] = children[parent] or {}
                children[parent][#children[parent] + 1] = name
                indented[name] = true
                roots[parent] = true
            end
        elseif matches(name) then
            roots[name] = true
        end
    end
    local sorted = {}
    for name in pairs(roots) do sorted[#sorted + 1] = name end
    table.sort(sorted)
    local members, others = {}, {}
    for _, name in ipairs(sorted) do
        local list = children[name] or {}
        local selected = isZoneInBiome(name, key)
        for _, child in ipairs(list) do selected = selected or isZoneInBiome(child, key) end
        local entries = selected and members or others
        entries[#entries + 1] = name
        for _, child in ipairs(list) do entries[#entries + 1] = child end
    end
    return members, others, indented
end

refreshBiomes = function(page, rebuild)
    local zone = GetRealZoneText()
    local area = currentArea(zone)
    local subzone = GetSubZoneText()
    local categories = orderedCategories(page.groups)
    rememberLocations(zone, subzone)
    local function isHere(key)
        if terrainKeys[key] then return isZoneInBiome(area, key) end
        return groupLocation(zone, key) ~= nil
    end
    if not page.selectedBiome then
        local firstHere
        for _, biome in ipairs(categories) do
            if isHere(biome.key) then
                firstHere = firstHere or biome.key
                if assignment(db.biomeSets, biome.key, activeSpec()) then
                    page.selectedBiome = biome.key
                    break
                end
            end
        end
        page.selectedBiome = page.selectedBiome or firstHere or categories[1].key
        rebuild = true
    end
    local key = page.selectedBiome
    for index, biome in ipairs(categories) do
        local row = page.biomeRows[index] or page.createBiomeRow(index)
        row.key, row.value = biome.key, biome.key
        row:Show()
        row.label:SetText(biome.label)
        local name = assignment(db.biomeSets, row.key, activeSpec())
        row.selected:SetShown(row.key == key)
        row.set:SetText(name or "No set")
        row.set:SetTextColor(name and 0.85 or 0.5, name and 0.9 or 0.5, name and 1 or 0.5)
        row.here:SetShown(isHere(row.key))
        if row.key == key then page.heading:SetText(biome.label) end
    end
    for index = #categories + 1, #page.biomeRows do page.biomeRows[index]:Hide() end
    page.biomeList.content:SetHeight(#categories * 30)
    for spec, dropdown in ipairs(page.setDropdowns) do
        dropdown:SetText(assignment(db.biomeSets, key, spec) or "None")
        dropdown:SetShown(spec == 1 or hasSecondarySpec())
        page.specHeaders[spec]:SetShown(spec == 1 or hasSecondarySpec())
    end
    page.mode:SetText(modeLabels[db.entryModes[page.rule][key]] or "Rule behavior")
    local hasDefaults = terrainKeys[key] == true or zoneData.defaultLocationGroups[key] == true
    page.reset:SetShown(hasDefaults)
    page.reset:SetEnabled(hasDefaults and biomeHasOverrides(key) or false)
    if page.editGroup then
        local custom = not hasDefaults
        page.editGroup:SetShown(custom)
        page.removeGroup:SetShown(custom)
    end
    if terrainKeys[key] then
        page.hint:SetText("Check or uncheck zones to customize this biome.")
    else
        page.hint:SetText("Check a whole zone to include all its subzones.")
    end
    -- Keep rows in place while editing; members move to the top when the list is rebuilt.
    if rebuild or page.listKey ~= key or page.lastZone ~= zone or page.lastSubzone ~= subzone then
        local names, seen = {}, {}
        local query = (page.search:GetText() or ""):lower()
        local function addZone(name)
            if validSetName(name) and not seen[name] and (page.groups or name:lower():find(query, 1, true)) then
                names[#names + 1] = name
                seen[name] = true
            end
        end
        addZone(area)
        addZone(zone)
        addZone(subzone)
        for _, source in ipairs({ zoneData.biomeZones, db.knownLocations, db.biomeOverrides }) do
            for name in pairs(source) do addZone(name) end
        end
        table.sort(names)
        local entries, others, indented = {}, {}, {}
        if page.groups then
            entries, others, indented = groupZoneRows(names, key, query)
        else
            for _, name in ipairs(names) do
                local list = isZoneInBiome(name, key) and entries or others
                list[#list + 1] = name
            end
        end
        page.memberCount = #entries
        if #others > 0 then entries[#entries + 1] = false end
        for _, name in ipairs(others) do
            entries[#entries + 1] = name
        end
        page.entries, page.listKey, page.indented = entries, key, indented
        page.lastZone, page.lastSubzone = zone, subzone
        page.scroll:SetVerticalScroll(0)
    end
    page.empty:SetShown(#page.entries == 0)
    local step = 20
    for index, name in ipairs(page.entries) do
        local row = page.rows[index] or createZoneRow(page, index, step)
        local offset = page.indented[name] and 14 or 0
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", offset, -(index - 1) * step)
        row:SetWidth(page.content:GetWidth() - offset)
        row.zone = name or nil
        row.check:SetShown(name ~= false)
        row.kind:SetShown(name ~= false)
        row:SetEnabled(name ~= false)
        if name then
            row.check:SetChecked(isZoneInBiome(name, key))
            local kind = (offset > 0 and "Subzone") or db.knownLocations[name] or (zoneData.subzones[name] and "Subzone")
                or (zoneData.biomeZones[name] and "Zone") or "Unclassified"
            row.label:SetText(name)
            row.kind:SetText(kind)
            if name == area or name == zone or name == subzone then
                row.label:SetTextColor(0.5, 1, 0.5)
            else
                row.label:SetTextColor(1, 1, 1)
            end
        else
            row.label:SetText(page.memberCount == 0 and "No zones yet. Check zones below to add them."
                or "Other zones")
            row.label:SetTextColor(1, 0.82, 0)
        end
        row:Show()
    end
    for index = #page.entries + 1, #page.rows do
        page.rows[index]:Hide()
    end
    page.content:SetHeight(math.max(1, #page.entries * step))
end

local function createBiomeList(page)
    page.biomeList = CreateFrame("Frame", nil, page)
    page.biomeList:SetAllPoints()
    addScrollList(page.biomeList, 8, 27, 178, page.groups and 42 or 8)
    local hint = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", 10, -8)
    hint:SetText("Drag to change priority")
    page.biomeRows = page.biomeList.rows
    page.createBiomeRow = function(index)
        local row = createDragRow(page.biomeList.content, page.biomeList,
            page.groups and "zoneOrder" or "biomeOrder", 178, 28)
        row:SetPoint("TOPLEFT", 0, -(index - 1) * 30)
        row.selected = row:CreateTexture(nil, "BACKGROUND")
        row.selected:SetAllPoints()
        row.selected:SetColorTexture(0.12, 0.29, 0.38, 1)
        row.label = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.label:SetPoint("TOPLEFT", 6, -2)
        row.label:SetWidth(168)
        row.label:SetJustifyH("LEFT")
        row.label:SetWordWrap(false)
        row.set = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.set:SetPoint("BOTTOMLEFT", 6, 2)
        row.set:SetWidth(130)
        row.set:SetJustifyH("LEFT")
        row.set:SetWordWrap(false)
        row.here = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.here:SetPoint("BOTTOMRIGHT", -6, 2)
        row.here:SetText("|cff7fff7fhere|r")
        row:SetScript("OnClick", function()
            page.selectedBiome = row.key
            refreshBiomes(page, true)
        end)
        page.biomeRows[index] = row
        return row
    end
end

local function createGroupEditor(page)
    local newGroup = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    newGroup:SetSize(178, 26)
    newGroup:SetPoint("BOTTOMLEFT", 8, 8)
    newGroup:SetText("New location group")
    local groupName = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
    groupName:SetSize(171, 24)
    groupName:SetPoint("BOTTOMLEFT", 15, 8)
    groupName:SetAutoFocus(false)
    groupName:SetMaxLetters(32)
    groupName:Hide()
    local editing
    local function selectedGroup()
        for _, group in ipairs(db.customBiomes) do
            if group.key == page.selectedBiome then return group end
        end
    end
    local function closeNameEditor(self)
        editing = nil
        self:ClearFocus()
        self:Hide()
        newGroup:Show()
    end
    local function openNameEditor(group)
        editing = group
        newGroup:Hide()
        groupName:SetText(group and group.label or "")
        groupName:Show()
        groupName:SetFocus()
        setStatus("Enter a group name, then press Enter. Press Esc to cancel.")
    end
    newGroup:SetScript("OnClick", function() openNameEditor(nil) end)
    page.editGroup = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    page.editGroup:SetSize(118, 26)
    page.editGroup:SetPoint("BOTTOMLEFT", 222, 8)
    page.editGroup:SetText("Rename group")
    page.editGroup:SetScript("OnClick", function() openNameEditor(selectedGroup()) end)
    page.removeGroup = createDropdown(page, 146, "Remove this custom group?", function(menu)
        local group = selectedGroup()
        if not group then return end
        menu:CreateButton("Remove " .. group.label, function()
            for index, candidate in ipairs(db.customBiomes) do
                if candidate == group then
                    table.remove(db.customBiomes, index)
                    db.biomeSets[group.key], db.entryModes.zone[group.key] = nil, nil
                    for zone, override in pairs(db.biomeOverrides) do
                        override[group.key] = nil
                        cleanBiomeOverride(zone)
                    end
                    if page.selectedBiome == group.key then page.selectedBiome = nil end
                    closeNameEditor(groupName)
                    rebuildBiomeEntries()
                    refreshBiomes(page, true)
                    evaluate(true)
                    break
                end
            end
        end)
    end)
    page.removeGroup:SetPoint("BOTTOMLEFT", 347, 8)
    page.removeGroup:SetText("Remove group")
    groupName:SetScript("OnEscapePressed", function(self)
        closeNameEditor(self)
        setStatus("")
    end)
    groupName:SetScript("OnEnterPressed", function(self)
        local label = (self:GetText() or ""):match("^%s*(.-)%s*$")
        if label == "" or label:find("|", 1, true) then
            setStatus("Enter a nonempty group name without the | character.")
            return
        end
        for _, entry in ipairs(biomeEntries) do
            if entry ~= editing and entry.label:lower() == label:lower() then
                setStatus("A group with that name already exists.")
                return
            end
        end
        local group = editing
        if not group then
            local used, index = {}, 1
            for _, entry in ipairs(db.customBiomes) do used[entry.key] = true end
            while used["user" .. index] do index = index + 1 end
            group = { key = "user" .. index }
            db.customBiomes[#db.customBiomes + 1] = group
        end
        local action = editing and "Renamed" or "Created"
        group.label = label
        rebuildBiomeEntries()
        page.selectedBiome = group.key
        closeNameEditor(self)
        setStatus(action .. " location group: " .. label)
        refreshBiomes(page, true)
        evaluate(true)
    end)
    return function() closeNameEditor(groupName) end
end

local function assignmentHeader(page, label, x, top)
    local header = page:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    header:SetPoint("TOPLEFT", x, -top)
    header:SetText(label)
    return header
end

local function createEntryMode(parent, width, rule, getEntry)
    return createDropdown(parent, width, "Mode", function(menu)
        local modes, entry = db.entryModes[rule], getEntry()
        local function option(value)
            menu:CreateRadio(modeLabels[value] or "Rule behavior", function() return modes[entry] == value end,
                function()
                    modes[entry] = value
                    itemCache = {}
                    ruleChanged()
                end)
        end
        option(nil)
        option(true)
        option(false)
        option("ignore")
    end)
end

local function createLocationTab(frame, groups)
    local page = createTab(frame, groups and "Zones" or "Biomes")
    page.groups = groups
    page.rule = groups and "zone" or "biome"
    createBiomeList(page)
    local closeEditor = groups and createGroupEditor(page)
    local divider = page:CreateTexture(nil, "ARTWORK")
    divider:SetPoint("TOPLEFT", 212, -8)
    divider:SetPoint("BOTTOMLEFT", 212, 8)
    divider:SetWidth(1)
    divider:SetColorTexture(accentColor[1], accentColor[2], accentColor[3], 0.5)
    page.heading = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    page.heading:SetPoint("TOPLEFT", 224, -10)
    page.setDropdowns, page.specHeaders = {}, {}
    for spec = 1, 2 do
        local cellSpec = spec
        local x = 224 + (spec - 1) * 185
        page.specHeaders[spec] = assignmentHeader(page, specLabels[spec], x + 4, 36)
        local dropdown = createSetDropdown(page, 175,
            function() return assignment(db.biomeSets, page.selectedBiome, cellSpec) end,
            function(name) setAssignment(db.biomeSets, page.selectedBiome, cellSpec, name) end)
        dropdown:SetPoint("TOPLEFT", x, -51)
        page.setDropdowns[spec] = dropdown
    end
    assignmentHeader(page, "Mode", 228, 86)
    page.mode = createEntryMode(page, 175, page.rule, function() return page.selectedBiome end)
    page.mode:SetPoint("TOPLEFT", 280, -80)
    page.hint = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    page.hint:SetPoint("TOPLEFT", 224, -112)
    page.hint:SetWidth(390)
    page.hint:SetJustifyH("LEFT")
    local searchLabel = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    searchLabel:SetPoint("TOPLEFT", 224, -138)
    searchLabel:SetText("Search zones:")
    page.search = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
    page.search:SetSize(270, 24)
    page.search:SetPoint("TOPLEFT", 310, -131)
    page.search:SetAutoFocus(false)
    page.search:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    page.search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    page.search:SetScript("OnTextChanged", function() refreshBiomes(page, true) end)
    addScrollList(page, 222, 161, 366, 40)
    page.empty = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    page.empty:SetPoint("TOPLEFT", 224, -167)
    page.empty:SetText("No locations match your search.")
    page.reset = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    page.reset:SetSize(200, 26)
    page.reset:SetPoint("BOTTOMLEFT", 222, 8)
    page.reset:SetText("Restore default zones")
    page.reset:SetScript("OnClick", function()
        restoreBiome(page.selectedBiome)
        refreshBiomes(page, true)
        refreshWindow()
        evaluate(false)
    end)
    page:SetScript("OnShow", function(self) refreshBiomes(self, true) end)
    page:SetScript("OnHide", function()
        if closeEditor then closeEditor() end
        page.search:ClearFocus()
    end)
    return page
end

local function createTargetRow(page, creature)
    local row = createDragRow(page.content, page, "targetOrder", page.content:GetWidth(), 30)
    row.value = creature
    row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.label:SetPoint("LEFT", 6, 0)
    row.label:SetWidth(115)
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(false)
    row.label:SetText(creature)
    row.setDropdowns = {}
    for spec = 1, 2 do
        local cellSpec = spec
        local dropdown = createSetDropdown(row, 134, function() return assignment(db.targetSets, creature, cellSpec) end,
            function(name) setAssignment(db.targetSets, creature, cellSpec, name) end)
        dropdown:SetPoint("LEFT", 126 + (spec - 1) * 140, 0)
        row.setDropdowns[spec] = dropdown
    end
    row.mode = createEntryMode(row, 164, "target", function() return creature end)
    row.mode:SetPoint("LEFT", 406, 0)
    row.current = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.current:SetPoint("RIGHT", row.label, "RIGHT", 0, 0)
    row.current:SetText("|cff7fff7f*|r")
    page.rows[creature] = row
    return row
end

refreshTargets = function(page)
    local current, matched = currentTargetEntries()
    local names, seen = orderedTargetEntries(current)
    page.current:SetText("Current target: " .. (next(current) and table.concat(current, ", ") or "none"))
    page.specHeaders[2]:SetShown(hasSecondarySpec())
    for index, name in ipairs(names) do
        local row = page.rows[name] or createTargetRow(page, name)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -(index - 1) * 30)
        for spec, dropdown in ipairs(row.setDropdowns) do
            dropdown:SetText(assignment(db.targetSets, name, spec) or "None")
            dropdown:SetShown(spec == 1 or hasSecondarySpec())
        end
        row.mode:SetText(modeLabels[db.entryModes.target[name]] or "Rule behavior")
        row.current:SetShown(matched[name] == true)
        row:Show()
    end
    for name, row in pairs(page.rows) do
        if not seen[name] then row:Hide() end
    end
    page.content:SetHeight(#names * 30)
end

local function createAssignmentsTab(frame)
    local page = createTab(frame, "Biomes, zones & targets")
    page.pages = {}
    page.panel = CreateFrame("Frame", nil, page)
    page.panel:SetPoint("TOPLEFT", 0, -38)
    page.panel:SetPoint("BOTTOMRIGHT")
    local line = page.panel:CreateTexture(nil, "BORDER")
    line:SetPoint("TOPLEFT")
    line:SetPoint("TOPRIGHT")
    line:SetHeight(1)
    line:SetColorTexture(accentColor[1], accentColor[2], accentColor[3], 1)
    page.biomes = createLocationTab(page, false)
    page.zones = createLocationTab(page, true)
    local target = createTab(page, "Target")
    page.target = target
    target.current = target:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    target.current:SetPoint("TOPLEFT", 16, -14)
    local hint = target:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", 16, -36)
    hint:SetText("Drag rows to set precedence; the first matching row with a set wins. Otherwise, items are checked.")
    target.specHeaders = {
        assignmentHeader(target, specLabels[1], 140, 62),
        assignmentHeader(target, specLabels[2], 280, 62),
    }
    assignmentHeader(target, "Mode", 420, 62)
    addScrollList(target, 10, 79, 576, 10)
    target:SetScript("OnShow", refreshTargets)
    page:SetScript("OnShow", function(self) selectTab(self.activePage or self.biomes) end)
    page:SetScript("OnHide", function(self) self.activePage:Hide() end)
    return page
end

local function createDirectionGrid(page, x, top, title, settings, key, onChange)
    local buttons = {}
    local label = page:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("TOPLEFT", x, -top)
    label:SetText(title)
    local function refresh()
        for value, button in pairs(buttons) do
            button.selected:SetShown(settings[key] == value)
        end
    end
    for _, direction in ipairs(directions) do
        local value = direction.key
        local button = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
        button:SetSize(22, 22)
        button:SetPoint("TOPLEFT", x + (direction.x + 1) * 24, -top - 16 + (direction.y - 1) * 24)
        local selected = button:CreateTexture(nil, "OVERLAY")
        selected:SetPoint("TOPLEFT", 3, -3)
        selected:SetPoint("BOTTOMRIGHT", -3, 3)
        selected:SetColorTexture(0.35, 0.75, 1, 0.55)
        button.selected = selected
        if key == "direction" then
            local arrow = button:CreateTexture(nil, "OVERLAY", nil, 1)
            arrow:SetSize(20, 20)
            arrow:SetPoint("CENTER")
            arrow:SetTexture("Interface/ChatFrame/UI-ChatIcon-ScrollUp-Up")
            arrow:SetRotation(math.atan2(-direction.x, direction.y))
        end
        button:SetScript("OnClick", function()
            settings[key] = value
            refresh()
            onChange()
        end)
        button:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(title .. ": " .. direction.label)
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", function() GameTooltip:Hide() end)
        buttons[value] = button
    end
    refresh()
    return buttons, label
end

local function createMenuOptions(page, x, top, settings)
    local controls = {}
    local preview = CreateFrame("Frame", nil, page)
    preview:SetSize(250, 110)
    preview:SetPoint("TOPLEFT", x, -top - 225)
    local previewLabel = preview:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    previewLabel:SetPoint("TOPLEFT")
    previewLabel:SetText("Example (screen space changes wrapping)")
    local origin = preview:CreateTexture(nil, "ARTWORK")
    origin:SetSize(16, 16)
    origin:SetPoint("CENTER", 0, -8)
    origin:SetColorTexture(0.25, 0.55, 0.7, 1)
    local tiles = {}
    for index = 1, 6 do
        local tile = preview:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        tile:SetText(tostring(index))
        tiles[index] = tile
    end
    local function refreshPreview()
        local side, flow = directionByKey[settings.anchor], directionByKey[settings.direction]
        local sx, sy = side.x == 0 and 1 or side.x, side.y == 0 and 1 or side.y
        for index, tile in ipairs(tiles) do
            tile:SetShown(settings.layout ~= "LEGACY" or index <= 3)
            local slot, lane = (index - 1) % 3, math.floor((index - 1) / 3)
            local dx, dy
            if settings.layout == "LEGACY" then
                dx, dy = (index - 1) * flow.x * 17, (index - 1) * flow.y * 13
            else
                dx = (settings.layout == "ROW" and slot or lane) * sx * 17
                dy = (settings.layout == "ROW" and lane or slot) * sy * 13
            end
            tile:ClearAllPoints()
            tile:SetPoint("CENTER", origin, "CENTER", side.x * 16 + dx, side.y * 14 + dy)
        end
    end
    local function refreshMenu()
        local legacy = settings.layout == "LEGACY"
        controls.flowLabel:SetShown(legacy)
        for _, button in pairs(controls.direction) do button:SetShown(legacy) end
        refreshPreview()
        if settings == db.floatingMenu and floatingButton.switch:IsShown() then positionSwitch() end
        if setMenu and setMenu:IsShown() and menuAnchor.menuSettings == settings then showSetMenu() end
    end
    controls.anchor, controls.anchorLabel = createDirectionGrid(page, x, top, "List anchor", settings, "anchor", refreshMenu)
    controls.direction, controls.flowLabel = createDirectionGrid(page, x + 120, top, "Previous flow", settings, "direction", refreshMenu)
    top = top + 92
    local function option(key, title, values, labels)
        local dropdown = optionDropdown(page, 150, title, settings, key, values, labels, refreshMenu)
        dropdown:SetPoint("TOPLEFT", x + 120, -top)
        local label = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        label:SetPoint("LEFT", dropdown, "LEFT", -120, 0)
        label:SetText(title .. ":")
        controls[key] = dropdown
        controls[key .. "Label"] = label
        top = top + 30
    end
    option("layout", "List layout", { "ROW", "COLUMN", "LEGACY" }, layoutLabels)
    option("display", "List contents", { "ICONS", "NAMES", "BOTH" }, displayLabels)
    option("keepOpen", "After equipping", { false, true }, { [false] = "Close list", [true] = "Keep list open" })
    controls.setEnabled = function(enabled)
        for _, grid in ipairs({ controls.anchor, controls.direction }) do
            for _, button in pairs(grid) do button:SetEnabled(enabled); button:SetAlpha(enabled and 1 or 0.5) end
        end
        for _, key in ipairs({ "layout", "display", "keepOpen" }) do
            controls[key]:SetEnabled(enabled)
            controls[key .. "Label"]:SetAlpha(enabled and 1 or 0.5)
        end
        controls.flowLabel:SetAlpha(enabled and 1 or 0.5)
        controls.anchorLabel:SetAlpha(enabled and 1 or 0.5)
        preview:SetAlpha(enabled and 1 or 0.5)
    end
    refreshMenu()
    return controls
end

local function createSetsTab(frame)
    local page = createTab(frame, "Sets")
    local hint = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", 14, -10)
    hint:SetText("Check sets to auto-equip without asking.\nDrag names to the insertion line to reorder.")
    hint:SetJustifyH("LEFT")
    addScrollList(page, 10, 46, 570)
    page:SetScript("OnShow", refreshSetOrder)
    return page
end

local function createButtonsTab(frame)
    local page = createTab(frame, "Buttons")
    frame.minimapButton = checkbox(page, 10, 8, "Show minimap button", function(self)
        db.showMinimapButton = self:GetChecked() and true or false
        updateGearButton()
        refreshWindow()
    end)
    frame.minimapMenu = createMenuOptions(page, 12, 40, db.minimapMenu)
    frame.floatingButton = checkbox(page, 325, 8, "Show floating button", function(self)
        db.floatingButton = self:GetChecked() and true or false
        updateGearButton()
        refreshWindow()
    end)
    frame.floatingMenu = createMenuOptions(page, 327, 40, db.floatingMenu)
    frame.buttonLocked = checkbox(page, 327, 225, "Lock floating button", function(self)
        db.buttonLocked = self:GetChecked() and true or false
        updateGearButton()
    end)
    return page
end

createWindow = function()
    local frame = createPanel()
    frame.rulesTab = createRulesTab(frame)
    frame.assignmentsTab = createAssignmentsTab(frame)
    frame.buttonsTab = createButtonsTab(frame)
    frame.setsTab = createSetsTab(frame)
    frame:SetScript("OnHide", function()
        if pendingSuggestion then evaluate(true) end
    end)
    for _, field in ipairs({ "equippedStatus", "suggestedStatus", "status" }) do
        local text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        text:SetWidth(590)
        text:SetJustifyH("LEFT")
        text:SetWordWrap(true)
        frame[field] = text
    end
    frame.equippedStatus:SetPoint("TOPLEFT", 24, -16)
    frame.suggestedStatus:SetPoint("TOPLEFT", frame.equippedStatus, "BOTTOMLEFT", 0, -3)
    frame.status:SetPoint("TOPLEFT", frame.suggestedStatus, "BOTTOMLEFT", 0, -3)

    local retry = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    retry:SetSize(90, 24)
    retry:SetPoint("BOTTOMRIGHT", -22, 14)
    retry:SetText("Retry")
    retry:SetScript("OnClick", function()
        dismissed = nil
        evaluate(true)
    end)
    retry:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Check the rules again")
        GameTooltip:AddLine("Also shows suggestions dismissed in this zone again.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    retry:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return frame
end

events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
events:RegisterEvent("PLAYER_TARGET_CHANGED")
events:RegisterEvent("EQUIPMENT_SETS_CHANGED")
events:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED")
events:RegisterEvent("PLAYER_TALENT_UPDATE")
events:RegisterEvent("UNIT_SPELLCAST_STOP")
events:RegisterEvent("UNIT_SPELLCAST_INTERRUPTED")
events:RegisterEvent("UNIT_SPELLCAST_FAILED")
events:RegisterEvent("UNIT_SPELLCAST_CHANNEL_STOP")
events:RegisterEvent("EQUIPMENT_SWAP_FINISHED")
events:SetScript("OnEvent", function(_, event, name, setID)
    if event == "ADDON_LOADED" then
        if name ~= addonName then
            return
        end
        if type(ForeverGearSwitcherDB) ~= "table" then
            ForeverGearSwitcherDB = {}
        end
        db = ForeverGearSwitcherDB
        local upgrading = next(db) ~= nil
        db.enabled = db.enabled == true
        migrateZones()
        db.customBiomes = type(db.customBiomes) == "table" and db.customBiomes or {}
        db.knownLocations = type(db.knownLocations) == "table" and db.knownLocations or {}
        db.locationParents = type(db.locationParents) == "table" and db.locationParents or {}
        local previousSchema = type(db.schemaVersion) == "number" and db.schemaVersion or 0
        if previousSchema < 2 then
            migrateRuleColumns()
        end
        if previousSchema < 3 then
            migrateSharedRulesAndLocations()
        end
        if previousSchema < 4 then
            migrateSplitRulesAndMenus(upgrading)
        end
        if previousSchema < 5 then
            for _, field in ipairs({ "biomeSets", "targetSets" }) do
                local sets = db[field]
                if type(sets) == "table" then
                    for key, name in pairs(sets) do
                        if validSetName(name) then sets[key] = { name, name } end
                    end
                end
            end
        end
        if previousSchema < 6 and upgrading then
            for _, key in ipairs({ "minimapMenu", "floatingMenu" }) do
                if type(db[key]) ~= "table" then db[key] = {} end
                db[key].layout = "LEGACY"
            end
        end
        if previousSchema < 7 and db.biomeOverrides["Caer Darrow"] then
            db.biomeOverrides["Caer Darrow"].caerDarrow = true
        end
        if previousSchema < schemaVersion then db.schemaVersion = schemaVersion end
        rebuildBiomeEntries()
        sanitizeRules()
        db.showSetIcons = db.showSetIcons ~= false
        db.suggestChanges = db.suggestChanges == true
        db.autoEquipSets = type(db.autoEquipSets) == "table" and db.autoEquipSets or {}
        db.setOrder = type(db.setOrder) == "table" and db.setOrder or {}
        db.floatingButton = db.floatingButton == true
        db.showMinimapButton = db.showMinimapButton ~= false
        db.mapAngle = type(db.mapAngle) == "number" and db.mapAngle or -3 * math.pi / 4
        db.minimapMenu = sanitizeMenu(db.minimapMenu)
        db.floatingMenu = sanitizeMenu(db.floatingMenu)
        db.suggestionMethod = suggestionLabels[db.suggestionMethod] and db.suggestionMethod or "POPUP"
        db.buttonLocked = db.buttonLocked ~= false
        db.buttonX = type(db.buttonX) == "number" and db.buttonX or 0
        db.buttonY = type(db.buttonY) == "number" and db.buttonY or 100
        db.buttonSize = type(db.buttonSize) == "number"
            and math.max(minButtonSize, math.min(maxButtonSize, db.buttonSize)) or 36
        minimapButton = createGearButton(true)
        floatingButton = createGearButton(false)
        updateGearButton()
        SLASH_FOREVERGEARSWITCHER1 = "/fgs"
        SlashCmdList.FOREVERGEARSWITCHER = function()
            if window and window:IsShown() then
                window:Hide()
            else
                showSettings()
            end
        end
        events:UnregisterEvent("ADDON_LOADED")
    elseif db then
        if event == "EQUIPMENT_SWAP_FINISHED" then
            if automaticAttempt and not name and (not setID or setID == automaticAttempt.id) then
                automaticAttempt.failed = true
            end
            return
        end
        if event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_INTERRUPTED"
            or event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_CHANNEL_STOP" then
            if name == "player" and pendingAuto and not isCasting() then evaluate(true) end
            return
        end
        if event == "PLAYER_TARGET_CHANGED" then
            local assignments = window and window.assignmentsTab
            if assignments and window:IsShown() and assignments:IsShown() and assignments.target:IsShown() then
                refreshTargets(assignments.target)
            end
            evaluate(false)
            return
        end
        if event == "EQUIPMENT_SETS_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
            local ids = C_EquipmentSet.GetEquipmentSetIDs()
            if ids then
                local available = {}
                for _, id in ipairs(ids) do
                    local setName = C_EquipmentSet.GetEquipmentSetInfo(id)
                    if setName then available[setName] = true end
                end
                for _, cells in pairs(db.ruleSets) do
                    for spec = 1, 2 do
                        if cells[spec] and not available[cells[spec]] then cells[spec] = nil end
                    end
                end
                for _, sets in ipairs({ db.biomeSets, db.targetSets }) do
                    for key, cells in pairs(sets) do
                        for spec = 1, 2 do
                            if cells[spec] and not available[cells[spec]] then cells[spec] = nil end
                        end
                        if not cells[1] and not cells[2] then sets[key] = nil end
                    end
                end
            end
            itemCache = {}
            if setMenu and setMenu:IsShown() then showSetMenu() end
        end
        refreshWindow()
        -- A previously active set may no longer be equipped after a world or equipment change.
        evaluate(targetWasEquipped or (event == "EQUIPMENT_SETS_CHANGED" and pendingSuggestion ~= nil))
    end
end)
events:SetScript("OnUpdate", function(_, elapsed)
    if not db then
        return
    end
    elapsedTime = elapsedTime + elapsed
    if pendingAuto then retryElapsed = retryElapsed + elapsed end
    if elapsedTime >= 0.5 then
        elapsedTime = 0
        evaluate(pendingAuto ~= nil and (pendingCast or retryElapsed >= retryInterval) and not isCasting())
    end
end)
