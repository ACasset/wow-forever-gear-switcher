local addonName = ...
local events = CreateFrame("Frame")
local db
local window
local statusText = "Ready"
local lastTarget
local targetWasEquipped
local elapsedTime = 0
local suggestionPopup
local pendingSuggestion
local dismissed
local equippedBy
local getSetNames
local createWindow
local refreshWindow
local refreshSetOrder
local refreshBiomes
local gearButton
local setMenu
local zoneItemCache
local quickSetButtons = {}
local directionLabels = { UP = "Up", DOWN = "Down", LEFT = "Left", RIGHT = "Right" }
local displayLabels = { ICONS = "Icons only", NAMES = "Names only", BOTH = "Icons and names" }
local gearTexture = "Interface/PaperDollInfoFrame/UI-GearManager-Button"
local schemaVersion = 2
local minimapOffset = 8
local panelColor = { 0.075, 0.095, 0.13 }
local accentColor = { 0.25, 0.55, 0.7 }

local rules = {
    { key = "swimming", label = "Swimming" },
    { key = "mounted", label = "Mounted" },
    { key = "zone", label = "Specific biomes" },
}
local fallbackRule = { key = "fallback", label = "Default gear" }
local ruleByKey = { [fallbackRule.key] = fallbackRule }
for _, rule in ipairs(rules) do
    ruleByKey[rule.key] = rule
end
local specLabels = { "Primary spec", "Secondary spec" }

local zoneData = ForeverGearSwitcherZoneData
local customBiome = { key = "custom", label = "Custom zones" }
local biomeEntries, biomeByKey = {}, {}
for _, biome in ipairs(zoneData.biomes) do
    biomeEntries[#biomeEntries + 1] = biome
end
biomeEntries[#biomeEntries + 1] = customBiome
for _, biome in ipairs(biomeEntries) do
    biomeByKey[biome.key] = biome
end

local function setStatus(message)
    statusText = message
    if window then
        window.status:SetText(message)
    end
end

local function highlight(text)
    return "|cffffffff" .. text .. "|r"
end

local function validSetName(value)
    if type(value) == "string" and value ~= "" then
        return value
    end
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
    return cells and cells[spec]
end

local function setRuleSet(key, spec, name)
    db.ruleSets[key] = db.ruleSets[key] or {}
    db.ruleSets[key][spec] = name
end

local function ruleLabel(key, spec)
    local label = ruleByKey[key].label
    if key ~= "zone" and spec and hasSecondarySpec() then
        label = label .. " (" .. specLabels[spec] .. ")"
    end
    return label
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
    if key == customBiome.key then
        return db.selectedZones[zone] == true
    end
    local biomes = getBiomes(zone)
    return biomes ~= nil and biomes[key] == true
end

local function setZoneInBiome(zone, key, enabled)
    if key == customBiome.key then
        db.selectedZones[zone] = enabled and true or nil
    else
        editableBiomes(zone)[key] = enabled and true or nil
        cleanBiomeOverride(zone)
    end
    zoneItemCache = nil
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
    zoneItemCache = nil
end

local function migrateZones()
    db.selectedZones = type(db.selectedZones) == "table" and db.selectedZones or {}
    db.biomeOverrides = type(db.biomeOverrides) == "table" and db.biomeOverrides or {}
    if type(db.zoneName) == "string" and db.zoneName ~= "" then
        db.selectedZones[db.zoneName] = true
    end
    db.zoneName = nil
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
    db.biomeSets = { [customBiome.key] = validSetName(db.zone) }
    db.swimming, db.mounted, db.zone, db.primarySpec, db.secondarySpec = nil, nil, nil, nil, nil
end

local function sanitizeRules()
    local ruleSets = type(db.ruleSets) == "table" and db.ruleSets or {}
    db.ruleSets = {}
    for _, key in ipairs({ "swimming", "mounted", fallbackRule.key }) do
        local cells = type(ruleSets[key]) == "table" and ruleSets[key] or {}
        db.ruleSets[key] = { validSetName(cells[1]), validSetName(cells[2]) }
    end
    local zoneEnabled = type(db.zoneEnabled) == "table" and db.zoneEnabled or {}
    db.zoneEnabled = { zoneEnabled[1] ~= false, zoneEnabled[2] ~= false }
    local biomeSets = type(db.biomeSets) == "table" and db.biomeSets or {}
    db.biomeSets = {}
    for _, biome in ipairs(biomeEntries) do
        db.biomeSets[biome.key] = validSetName(biomeSets[biome.key])
    end
    local modes = type(db.suggestChangesByRule) == "table" and db.suggestChangesByRule or {}
    db.suggestChangesByRule = {}
    for key in pairs(ruleByKey) do
        if type(modes[key]) == "boolean" then
            db.suggestChangesByRule[key] = modes[key]
        end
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
    if subzone and subzone ~= "" and getBiomes(subzone) then
        return subzone
    end
    return zone
end

local function selectedCustomZone(zone)
    local subzone = GetSubZoneText()
    if subzone and subzone ~= "" and db.selectedZones[subzone] then
        return subzone
    end
    return db.selectedZones[zone] and zone or nil
end

local function findZoneItemTarget(zone, area)
    local biomes = getBiomes(area)
    local matchedZoneItems = zoneData.zoneItems[zone]
    local matchedBattlegroundItems = zoneData.battlegroundZones[zone] and zoneData.battlegroundItems
    if biomes and not next(biomes) then
        biomes = nil
    end
    if not biomes and not matchedZoneItems and not matchedBattlegroundItems then
        return nil
    end

    local names = getSetNames()
    for _, name in ipairs(names) do
        local id = C_EquipmentSet.GetEquipmentSetID(name)
        if id then
            local itemIDs = {}
            for _, itemID in pairs(C_EquipmentSet.GetItemIDs(id) or {}) do
                itemIDs[#itemIDs + 1] = itemID
            end
            table.sort(itemIDs)
            if biomes then
                for _, biome in ipairs(zoneData.biomes) do
                    if biomes[biome.key] then
                        for _, itemID in ipairs(itemIDs) do
                            local matchedBiomes = zoneData.biomeItems[itemID]
                            if matchedBiomes and matchedBiomes[biome.key] then
                                return name, "biome", matchedBiomes[biome.key], biome.label
                            end
                        end
                    end
                end
            end
            for _, itemID in ipairs(itemIDs) do
                local itemName = (matchedZoneItems and matchedZoneItems[itemID])
                    or (matchedBattlegroundItems and matchedBattlegroundItems[itemID])
                if itemName then
                    return name, "zone", itemName
                end
            end
        end
    end
end

local function getZoneItemTarget(zone, area)
    if not zoneItemCache or zoneItemCache.zone ~= zone or zoneItemCache.area ~= area then
        local name, kind, item, biome = findZoneItemTarget(zone, area)
        zoneItemCache = { zone = zone, area = area, name = name, kind = kind, item = item, biome = biome }
    end
    return zoneItemCache.name, zoneItemCache.kind, zoneItemCache.item, zoneItemCache.biome
end

-- Explicit choices win: Custom zones, then biome sets in list order, then sets containing matching items.
local function getZoneMatch(zone, area)
    local custom = db.biomeSets[customBiome.key]
    local selected = custom and selectedCustomZone(zone)
    if selected then
        return { name = custom, type = "configured", context = selected, biome = customBiome.label,
            contextKey = "zone:" .. selected }
    end
    local biomes = getBiomes(area)
    if biomes then
        for _, biome in ipairs(zoneData.biomes) do
            local name = biomes[biome.key] and db.biomeSets[biome.key]
            if name then
                return { name = name, type = "biomeSet", context = area, biome = biome.label,
                    contextKey = "zone:" .. area }
            end
        end
    end
    local itemSet, itemType, itemName, biome = getZoneItemTarget(zone, area)
    if itemSet then
        local context = itemType == "biome" and area or zone
        return { name = itemSet, type = itemType, context = context, item = itemName, biome = biome,
            contextKey = "zone:" .. context }
    end
end

local function getTarget()
    if not db.enabled then
        return nil, "Automatic switching is off."
    end
    local spec = activeSpec()
    for _, key in ipairs(db.ruleOrder) do
        local name = ruleSet(key, spec)
        if key == "swimming" and name and IsSwimming() then
            return { name = name, rule = key, spec = spec, type = "swimming", contextKey = key }
        elseif key == "mounted" and name and IsMounted() then
            return { name = name, rule = key, spec = spec, type = "mounted", contextKey = key }
        elseif key == "zone" and db.zoneEnabled[spec] then
            local zone = GetRealZoneText()
            local match = getZoneMatch(zone, currentArea(zone))
            if match then
                match.rule, match.spec = key, spec
                return match
            end
        end
    end
    local name = ruleSet(fallbackRule.key, spec)
    if name then
        return { name = name, rule = fallbackRule.key, spec = spec, type = "spec", contextKey = fallbackRule.key }
    end
    return nil, "No matching set. Your current gear is unchanged."
end

local function matchLocation(match)
    return match.biome and (match.context .. " (" .. match.biome .. ")") or match.context
end

local function describeRule(match)
    if match.rule ~= "zone" then
        return ruleLabel(match.rule, match.spec)
    end
    local detail = matchLocation(match)
    if match.item then
        detail = match.item .. " for " .. detail
    end
    return ruleByKey.zone.label .. ": " .. detail
end

local function suggestionPrompt(match)
    local name = match.name
    if match.item then
        return name .. " contains " .. match.item .. ", recommended for " .. matchLocation(match) .. "."
    elseif match.type == "mounted" then
        return "Equip " .. name .. " while mounted?"
    elseif match.type == "swimming" then
        return "Equip " .. name .. " while swimming?"
    elseif match.rule == "zone" then
        return "Equip " .. name .. " in " .. matchLocation(match) .. "?"
    elseif hasSecondarySpec() then
        return "Equip " .. name .. " as default gear for your " .. specLabels[match.spec]:lower() .. "?"
    end
    return "Equip " .. name .. " as your default gear?"
end

local function isDismissed(match)
    return match.rule == "zone" and dismissed ~= nil and dismissed.zone == GetRealZoneText()
        and dismissed.sets[match.name] == true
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
    for _, key in ipairs(db.ruleOrder) do
        if key == "zone" then
            if db.zoneEnabled[spec] then
                for _, biome in ipairs(biomeEntries) do
                    if db.biomeSets[biome.key] == name then
                        return ruleByKey.zone.label .. ": " .. biome.label
                    end
                end
            end
        elseif ruleSet(key, spec) == name then
            return ruleLabel(key, spec)
        end
    end
    if ruleSet(fallbackRule.key, spec) == name then
        return ruleLabel(fallbackRule.key, spec)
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
        suggestedLine = "Suggested: " .. highlight(target) .. " (already equipped)"
    else
        suggestedLine = "Suggested: " .. highlight(target) .. " - " .. describeRule(match)
        if isDismissed(match) then
            suggestedLine = suggestedLine .. " (dismissed while in " .. dismissed.zone .. ")"
        elseif InCombatLockdown() then
            suggestedLine = suggestedLine .. " (after combat)"
        end
    end
    return equippedLine, suggestedLine
end

local function refreshHeader(match, reason)
    if window then
        local equippedLine, suggestedLine = statusLines(match, reason)
        window.equipped:SetText(equippedLine)
        window.suggested:SetText(suggestedLine)
    end
end

local function clearSuggestion()
    if suggestionPopup and suggestionPopup:IsShown() then
        suggestionPopup:Hide()
    end
    pendingSuggestion = nil
end

local function equipSet(name, label)
    if InCombatLockdown() then
        setStatus("Cannot equip a set during combat.")
        return false
    end
    local id = C_EquipmentSet.GetEquipmentSetID(name)
    if not id then
        setStatus("Set not found: " .. name)
        return false
    end
    if C_EquipmentSet.UseEquipmentSet(id) then
        equippedBy = { name = name, label = label }
        setStatus("Equipped: " .. name)
        return true
    end
    setStatus("Could not equip " .. name .. ". Check your bags.")
    return false
end

local function acceptSuggestion(autoEquip)
    local suggestion = pendingSuggestion
    clearSuggestion()
    if not suggestion then return end
    local match = getTarget()
    if not match or match.name ~= suggestion.name or match.contextKey ~= suggestion.contextKey then
        lastTarget = nil
        setStatus("Suggestion expired because the current gear rule changed.")
        return
    end
    local equipped = equipSet(match.name, describeRule(match))
    if autoEquip and equipped then
        db.autoEquipSets[match.name] = true
    end
end

-- Dismissing a Specific biomes suggestion lasts until the player leaves the main zone.
local function dismissSuggestion()
    local suggestion = pendingSuggestion
    clearSuggestion()
    if suggestion and suggestion.rule == "zone" and suggestion.zone == GetRealZoneText() then
        if not dismissed or dismissed.zone ~= suggestion.zone then
            dismissed = { zone = suggestion.zone, sets = {} }
        end
        dismissed.sets[suggestion.name] = true
        setStatus("Dismissed while in " .. suggestion.zone .. ": " .. suggestion.name)
    end
end

local function showSuggestion(match)
    local zone = GetRealZoneText()
    pendingSuggestion = { name = match.name, contextKey = match.contextKey, rule = match.rule, zone = zone }
    if window and window:IsShown() then
        return
    end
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
            GameTooltip:SetText("Equip now and skip future prompts for this set.")
            GameTooltip:AddLine("Uncheck it in Quick sets to restore prompts.", 1, 1, 1)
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
    suggestionPopup.hint:SetText(match.rule == "zone" and ("Dismiss skips it until you leave " .. zone .. ".") or "")
    suggestionPopup:Show()
end

local function applyTarget(match, reason, force)
    local target = match and match.name
    local inCombat = InCombatLockdown()
    local id = target and not inCombat and C_EquipmentSet.GetEquipmentSetID(target)
    local targetKey = table.concat({
        tostring(target or ""),
        inCombat and "combat" or tostring(id or ""),
        tostring(match and match.type or reason or ""),
        tostring(match and match.item or ""),
        tostring(match and match.biome or ""),
        tostring(match and match.contextKey or ""),
        tostring(match and match.spec or ""),
    }, "\31")
    if not force and targetKey == lastTarget then
        return
    end
    -- A swap can trigger more notifications before the client reports the set as equipped.
    lastTarget = targetKey
    targetWasEquipped = false
    if not target then
        clearSuggestion()
        setStatus(reason)
        return
    end
    if inCombat then
        clearSuggestion()
        setStatus("Waiting until combat ends: " .. target)
        return
    end
    if not id then
        clearSuggestion()
        setStatus("Set not found: " .. target)
        return
    end
    local _, _, _, isEquipped = C_EquipmentSet.GetEquipmentSetInfo(id)
    if isEquipped then
        targetWasEquipped = true
        clearSuggestion()
        setStatus("Active: " .. target)
        return
    end
    local suggestChanges = db.suggestChangesByRule[match.rule]
    if suggestChanges == nil then
        suggestChanges = db.suggestChanges
    end
    if not suggestChanges or db.autoEquipSets[target] == true then
        clearSuggestion()
        equipSet(target, describeRule(match))
    elseif isDismissed(match) then
        clearSuggestion()
        setStatus("Dismissed while in " .. dismissed.zone .. ": " .. target)
    else
        showSuggestion(match)
        setStatus("Suggested: " .. target)
    end
end

local function evaluate(force)
    if not db then
        return
    end
    if dismissed and dismissed.zone ~= GetRealZoneText() then
        dismissed = nil
    end
    local match, reason = getTarget()
    applyTarget(match, reason, force)
    if window and window:IsShown() then
        refreshHeader(match, reason)
    end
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
    for _, page in ipairs(window.pages) do
        styleTab(page.tab, page == active)
        page:SetShown(page == active)
    end
end

local function showSettings()
    if not window then
        window = createWindow()
    end
    -- Keep the pending suggestion so closing settings can recheck it against the current rules.
    if suggestionPopup then suggestionPopup:Hide() end
    window.biomesTab.selectedBiome = nil
    selectTab(window.rulesTab)
    refreshHeader(getTarget())
    refreshWindow()
    window:Show()
end

local function showSetMenu()
    if not setMenu then
        setMenu = CreateFrame("Frame", nil, UIParent)
        setMenu:SetFrameStrata("DIALOG")
        setMenu:SetClampedToScreen(true)
    end
    local names = getSetNames()
    local count = #names
    if count == 0 then
        closeSetMenu()
        setStatus("No equipment sets. Create one in the Equipment Manager.")
        return
    end
    local icons, labels = db.buttonDisplay ~= "NAMES", db.buttonDisplay ~= "ICONS"
    local width = labels and (icons and 156 or 132) or 26
    local height = icons and 26 or 22
    local direction = db.buttonDirection
    local vertical = direction == "UP" or direction == "DOWN"
    local positive = direction == "UP" or direction == "RIGHT"
    local x, y = gearButton:GetCenter()
    local scale = gearButton:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local before = (vertical and y or x) * scale
    local after = (vertical and UIParent:GetHeight() or UIParent:GetWidth()) - before
    local step = vertical and height or width
    -- Grow away from the screen edge, wrapping long lists instead of clamping individual buttons.
    local radius = gearButton:GetWidth() * scale / 2
    if (positive and after or before) < count * step + radius then
        positive = after > before
    end
    local span = math.max(1, math.min(count, math.floor(((positive and after or before) - radius) / step)))
    local lines = math.ceil(count / span)
    setMenu:SetSize((vertical and lines or span) * width, (vertical and span or lines) * height)
    setMenu:ClearAllPoints()
    if vertical then
        setMenu:SetPoint(positive and "BOTTOM" or "TOP", gearButton, positive and "TOP" or "BOTTOM")
    else
        setMenu:SetPoint(positive and "LEFT" or "RIGHT", gearButton, positive and "RIGHT" or "LEFT")
    end
    local function showButton(index, label, iconFileID, onClick)
        local menuButton = quickSetButtons[index]
        if not menuButton then
            menuButton = CreateFrame("Button", nil, setMenu)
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
                GameTooltip:Show()
            end)
            menuButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
            quickSetButtons[index] = menuButton
        end
        local line, slot = math.floor((index - 1) / span), (index - 1) % span
        if (vertical and positive) or (not vertical and not positive) then
            slot = span - 1 - slot
        end
        menuButton:SetSize(width - 2, height - 2)
        menuButton:ClearAllPoints()
        menuButton:SetPoint("TOPLEFT", 1 + (vertical and line or slot) * width,
            -1 - (vertical and slot or line) * height)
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
            if not db.keepSetListOpen then closeSetMenu() end
            equipSet(setName, "chosen from the quick list")
        end)
    end
    for i = count + 1, #quickSetButtons do
        quickSetButtons[i]:Hide()
    end
    setMenu:Show()
end

local function positionOnMap()
    gearButton:ClearAllPoints()
    gearButton:SetPoint("CENTER", Minimap, "CENTER",
        math.cos(db.mapAngle) * (Minimap:GetWidth() / 2 + minimapOffset),
        math.sin(db.mapAngle) * (Minimap:GetHeight() / 2 + minimapOffset))
end

local function positionFloatingButton()
    gearButton:ClearAllPoints()
    gearButton:SetPoint("CENTER", UIParent, "CENTER", db.buttonX, db.buttonY)
end

local function updateGearButton()
    local onMap = not db.floatingButton
    local parent = onMap and Minimap or UIParent
    local size = onMap and 31 or 36
    gearButton:SetParent(parent)
    gearButton:SetFrameLevel(parent:GetFrameLevel() + 5)
    gearButton:SetSize(size, size)
    gearButton.border:SetShown(onMap)
    gearButton:SetHighlightTexture(onMap and "Interface/Minimap/UI-Minimap-ZoomButton-Highlight"
        or "Interface/Buttons/ButtonHilight-Square", "ADD")
    gearButton:GetHighlightTexture():SetAllPoints(gearButton)
    if onMap then
        if not gearButton.mask then
            gearButton.mask = gearButton:CreateMaskTexture()
            gearButton.mask:SetTexture("Interface/CharacterFrame/TempPortraitAlphaMask",
                "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            gearButton.mask:SetSize(24, 24)
            gearButton.mask:SetPoint("CENTER")
        end
        gearButton:GetNormalTexture():AddMaskTexture(gearButton.mask)
        gearButton:GetPushedTexture():AddMaskTexture(gearButton.mask)
        positionOnMap()
    else
        if gearButton.mask then
            gearButton:GetNormalTexture():RemoveMaskTexture(gearButton.mask)
            gearButton:GetPushedTexture():RemoveMaskTexture(gearButton.mask)
        end
        positionFloatingButton()
    end
end

local function dragAroundMap()
    local x, y = GetCursorPosition()
    local cx, cy = Minimap:GetCenter()
    local scale = Minimap:GetEffectiveScale()
    db.mapAngle = math.atan2(y / scale - cy, x / scale - cx)
    positionOnMap()
end

local function createGearButton()
    local getMetadata = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    local version = getMetadata and getMetadata(addonName, "Version")
    local button = CreateFrame("Button", "ForeverGearSwitcherButton", UIParent)
    button:SetFrameStrata("MEDIUM")
    button:SetScript("OnHide", closeSetMenu)
    button:SetNormalTexture(gearTexture)
    button:SetPushedTexture("Interface/PaperDollInfoFrame/UI-GearManager-Button-Pushed")
    button.border = button:CreateTexture(nil, "OVERLAY")
    button.border:SetTexture("Interface/Minimap/MiniMap-TrackingBorder")
    button.border:SetSize(53, 53)
    button.border:SetPoint("TOPLEFT")
    button:SetMovable(true)
    button:SetClampedToScreen(true)
    button:RegisterForDrag("LeftButton")
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp")
    button:SetScript("OnDragStart", function(self)
        closeSetMenu()
        if not db.floatingButton then
            self:SetScript("OnUpdate", dragAroundMap)
        elseif not db.buttonLocked then
            self:StartMoving()
            self.isMoving = true
        end
    end)
    button:SetScript("OnDragStop", function(self)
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
        end
    end)
    button:SetScript("OnEnter", function(self)
        local equippedLine, suggestedLine = statusLines(getTarget())
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Forever Gear Switcher" .. (version and " " .. version or ""))
        GameTooltip:AddLine(equippedLine, 0.55, 0.82, 1, true)
        GameTooltip:AddLine(suggestedLine, 0.55, 0.82, 1, true)
        GameTooltip:AddLine("Left-click: equipment sets", 1, 1, 1)
        GameTooltip:AddLine("Right-click: open settings", 1, 1, 1)
        if db.floatingButton then
            GameTooltip:AddLine("Middle-click: lock or unlock; drag when unlocked", 1, 1, 1)
            GameTooltip:AddLine(db.buttonLocked and "Locked" or "Unlocked", 1, 1, 1)
        else
            GameTooltip:AddLine("Drag around the minimap", 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:SetScript("OnClick", function(self, mouseButton)
        if mouseButton == "MiddleButton" then
            if db.floatingButton then
                closeSetMenu()
                db.buttonLocked = not db.buttonLocked
                refreshWindow()
                GameTooltip:Hide()
            end
        elseif mouseButton == "RightButton" then
            showSettings()
        elseif setMenu and setMenu:IsShown() then
            closeSetMenu()
        else
            showSetMenu()
        end
    end)
    return button
end

local function getCellValue(key, spec)
    if key == "zone" then
        return db.zoneEnabled[spec]
    end
    return ruleSet(key, spec)
end

local function setCellValue(key, spec, value)
    if key == "zone" then
        db.zoneEnabled[spec] = value and true or false
    else
        setRuleSet(key, spec, value)
    end
end

local function refreshRuleRow(row, key, dual)
    for spec, cell in ipairs(row.cells) do
        local value = getCellValue(key, spec)
        if key == "zone" then
            cell:SetText(value and "Biome sets" or "Off")
        else
            cell:SetText(value or "None")
        end
    end
    row.cells[2]:SetShown(dual)
    row.copy:SetShown(dual)
    local mode = db.suggestChangesByRule[key]
    row.mode:SetText(mode == nil and "Default" or (mode and "Suggest" or "Auto"))
end

refreshWindow = function()
    if not window then
        return
    end
    window.enabled:SetChecked(db.enabled)
    window.suggestChanges:SetChecked(db.suggestChanges)
    window.showSetIcons:SetChecked(db.showSetIcons)
    window.floatingButton:SetChecked(db.floatingButton)
    window.keepSetListOpen:SetChecked(db.keepSetListOpen)
    window.buttonLocked:SetChecked(db.buttonLocked)
    window.buttonLocked:SetEnabled(db.floatingButton)
    window.buttonLocked.label:SetAlpha(db.floatingButton and 1 or 0.5)
    window.buttonDirection:SetText("Direction: " .. directionLabels[db.buttonDirection])
    window.buttonDisplay:SetText(displayLabels[db.buttonDisplay])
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
    local count = 0
    for _, biome in ipairs(biomeEntries) do
        if db.biomeSets[biome.key] then count = count + 1 end
    end
    window.zones:SetText("Edit biome sets (" .. count .. ")")
    window.status:SetText(statusText)
    if window:IsShown() and window.quickSetsTab:IsShown() then
        refreshSetOrder(window.quickSetsTab)
    end
    if window.biomesTab:IsShown() then
        refreshBiomes(window.biomesTab)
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
    local target
    local function updateTarget(self, elapsed)
        if target then
            target:UnlockHighlight()
            target = nil
        end
        local scroll = list.scroll
        if scroll then
            if not scroll:IsMouseOver() then
                return
            end
            local _, y = GetCursorPosition()
            y = y / scroll:GetEffectiveScale()
            local direction = y > scroll:GetTop() - 18 and -1 or (y < scroll:GetBottom() + 18 and 1 or 0)
            if direction ~= 0 then
                local offset = scroll:GetVerticalScroll() + direction * elapsed * 200
                scroll:SetVerticalScroll(math.max(0, math.min(offset, scroll:GetVerticalScrollRange())))
            end
        end
        for _, candidate in pairs(list.rows) do
            if candidate:IsShown() and candidate:IsMouseOver() then
                target = candidate
                target:LockHighlight()
                break
            end
        end
    end
    local function cancel(self)
        self:SetScript("OnUpdate", nil)
        self:SetAlpha(1)
        if target then
            target:UnlockHighlight()
            target = nil
        end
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
        cancel(self)
        if from and to and from ~= to then
            table.insert(order, to, table.remove(order, from))
            zoneItemCache = nil
            if orderKey == "setOrder" and setMenu and setMenu:IsShown() then showSetMenu() end
            refreshWindow()
            evaluate(false)
        end
    end)
    return row
end

local function cycleRuleMode(key)
    if db.suggestChangesByRule[key] == nil then
        db.suggestChangesByRule[key] = not db.suggestChanges
    else
        db.suggestChangesByRule[key] = nil
    end
    refreshWindow()
    evaluate(true)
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
    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    frame.title:SetPoint("TOPLEFT", 20, -16)
    frame.title:SetText("Forever Gear Switcher")
    frame.title:SetTextColor(0.55, 0.82, 1)
    for index, field in ipairs({ "equipped", "suggested" }) do
        local line = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        line:SetPoint("TOPLEFT", 22, -24 - index * 16)
        line:SetWidth(606)
        line:SetJustifyH("LEFT")
        line:SetWordWrap(false)
        line:SetTextColor(0.7, 0.78, 0.86)
        frame[field] = line
    end
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)
    frame.panel = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    frame.panel:SetPoint("TOPLEFT", 12, -104)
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
    page:SetFrameLevel(frame.panel:GetFrameLevel() + 1)
    page:SetPoint("TOPLEFT", frame.panel, "TOPLEFT")
    page:SetPoint("BOTTOMRIGHT", frame.panel, "BOTTOMRIGHT")
    page:Hide()
    local tab = CreateFrame("Button", nil, frame)
    tab:SetWidth(132)
    tab:SetFrameLevel(frame.panel:GetFrameLevel() + 2)
    tab.panel, tab.x = frame.panel, 10 + #frame.pages * 136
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

local ruleColumns = { 146, 318 }

local function addRuleCells(row, key)
    row.cells = {}
    for spec, x in ipairs(ruleColumns) do
        local cellSpec = spec
        local cell
        if key == "zone" then
            cell = createDropdown(row, 166, "Specific biomes for " .. specLabels[spec]:lower(), function(menu)
                menu:CreateRadio("Biome sets", function() return db.zoneEnabled[cellSpec] end, function()
                    setCellValue(key, cellSpec, true)
                    ruleChanged()
                end)
                menu:CreateRadio("Off", function() return not db.zoneEnabled[cellSpec] end, function()
                    setCellValue(key, cellSpec, false)
                    ruleChanged()
                end)
            end)
        else
            cell = createSetDropdown(row, 166, function() return ruleSet(key, cellSpec) end,
                function(name) setRuleSet(key, cellSpec, name) end)
        end
        cell:SetPoint("LEFT", x, 0)
        row.cells[spec] = cell
    end
    row.copy = createCopyButton(row, function()
        setCellValue(key, 2, getCellValue(key, 1))
        ruleChanged()
    end)
    row.copy:SetPoint("LEFT", 488, 0)
    row.mode = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.mode:SetSize(88, 24)
    row.mode:SetPoint("LEFT", 512, 0)
    row.mode:SetScript("OnClick", function() cycleRuleMode(key) end)
end

local function createRulesTab(frame)
    local page = createTab(frame, "Rules")
    frame.enabled = checkbox(page, 10, 8, "Enable automatic switching", function(self)
        db.enabled = self:GetChecked() and true or false
        evaluate(true)
    end)
    frame.suggestChanges = checkbox(page, 10, 36, "Suggest set changes (show a popup)", function(self)
        db.suggestChanges = self:GetChecked() and true or false
        evaluate(true)
    end)
    frame.showSetIcons = checkbox(page, 10, 64, "Show set icons in set menus", function(self)
        db.showSetIcons = self:GetChecked() and true or false
    end)

    local hint = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", 14, -98)
    hint:SetText("Drag rule names to set priority. The first match wins. Click the mode to override the default.")
    local headers = { { "Rule", 14 }, { specLabels[1], 160 }, { specLabels[2], 332 }, { "Mode", 526 } }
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

    frame.zones = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    frame.zones:SetSize(170, 24)
    frame.zones:SetPoint("TOPLEFT", 12, -top - 60)
    frame.zones:SetScript("OnClick", function() selectTab(frame.biomesTab) end)
    local zonesHint = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    zonesHint:SetPoint("LEFT", frame.zones, "RIGHT", 10, 0)
    zonesHint:SetWidth(410)
    zonesHint:SetJustifyH("LEFT")
    zonesHint:SetText("Specific biomes uses each biome's set, then sets with items for the current biome or zone.")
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
    row.label:SetPoint("RIGHT", -4, 0)
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(false)
    row:SetScript("OnClick", function()
        if row.zone then
            row.check:SetChecked(not row.check:GetChecked())
            toggleZone(page, row, row.check:GetChecked())
        end
    end)
    page.rows[index] = row
    return row
end

refreshBiomes = function(page, rebuild)
    local zone = GetRealZoneText()
    local area = currentArea(zone)
    local subzone = GetSubZoneText()
    local function isHere(key)
        if key == customBiome.key then
            return selectedCustomZone(zone) ~= nil
        end
        return isZoneInBiome(area, key)
    end
    -- Open on the entry that decides the current match: Custom zones, then the first biome with a set.
    if not page.selectedBiome then
        local firstHere
        for _, biome in ipairs(biomeEntries) do
            if isHere(biome.key) then
                firstHere = firstHere or biome.key
                if db.biomeSets[biome.key] and (not page.selectedBiome or biome.key == customBiome.key) then
                    page.selectedBiome = biome.key
                end
            end
        end
        page.selectedBiome = page.selectedBiome or firstHere or biomeEntries[1].key
        rebuild = true
    end
    local key = page.selectedBiome
    for _, row in ipairs(page.biomeRows) do
        local name = db.biomeSets[row.key]
        row.selected:SetShown(row.key == key)
        row.set:SetText(name or "No set")
        row.set:SetTextColor(name and 0.85 or 0.5, name and 0.9 or 0.5, name and 1 or 0.5)
        row.here:SetShown(isHere(row.key))
    end
    page.heading:SetText(biomeByKey[key].label)
    page.setDropdown:SetText(db.biomeSets[key] or "None")
    page.reset:SetShown(key ~= customBiome.key)
    page.reset:SetEnabled(biomeHasOverrides(key))
    if key == customBiome.key then
        page.hint:SetText("Checked zones use this set before any biome set, for example battlegrounds.")
    else
        page.hint:SetText("Checked zones belong to this biome. Check or uncheck zones to customize it.")
    end
    -- Keep rows in place while editing; members move to the top when the list is rebuilt.
    if rebuild or page.listKey ~= key then
        local names, seen = {}, {}
        local function addZone(name)
            if name and name ~= "" and not seen[name] then
                names[#names + 1] = name
                seen[name] = true
            end
        end
        addZone(area)
        addZone(zone)
        addZone(subzone)
        for _, source in ipairs({ zoneData.biomeZones, db.selectedZones, db.biomeOverrides }) do
            for name in pairs(source) do addZone(name) end
        end
        table.sort(names)
        local entries, others = {}, {}
        for _, name in ipairs(names) do
            if isZoneInBiome(name, key) then
                entries[#entries + 1] = name
            else
                others[#others + 1] = name
            end
        end
        page.memberCount = #entries
        entries[#entries + 1] = false
        for _, name in ipairs(others) do
            entries[#entries + 1] = name
        end
        page.entries, page.listKey = entries, key
        page.scroll:SetVerticalScroll(0)
    end
    local step = 20
    for index, name in ipairs(page.entries) do
        local row = page.rows[index] or createZoneRow(page, index, step)
        row.zone = name or nil
        row.check:SetShown(name ~= false)
        row:SetEnabled(name ~= false)
        if name then
            row.check:SetChecked(isZoneInBiome(name, key))
            row.label:SetText(name)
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
    page.content:SetHeight(#page.entries * step)
end

local function createBiomesTab(frame)
    local page = createTab(frame, "Biomes")
    page.biomeRows = {}
    for index, biome in ipairs(biomeEntries) do
        local row = CreateFrame("Button", nil, page)
        row:SetSize(196, 28)
        row:SetPoint("TOPLEFT", 8, -8 - (index - 1) * 30)
        row:SetHighlightTexture("Interface/QuestFrame/UI-QuestTitleHighlight", "ADD")
        row.selected = row:CreateTexture(nil, "BACKGROUND")
        row.selected:SetAllPoints()
        row.selected:SetColorTexture(0.12, 0.29, 0.38, 1)
        row.label = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.label:SetPoint("TOPLEFT", 6, -2)
        row.label:SetText(biome.label)
        row.set = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.set:SetPoint("BOTTOMLEFT", 6, 2)
        row.set:SetWidth(150)
        row.set:SetJustifyH("LEFT")
        row.set:SetWordWrap(false)
        row.here = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.here:SetPoint("BOTTOMRIGHT", -6, 2)
        row.here:SetText("|cff7fff7fhere|r")
        row.key = biome.key
        row:SetScript("OnClick", function()
            page.selectedBiome = biome.key
            refreshBiomes(page, true)
        end)
        page.biomeRows[index] = row
    end
    local divider = page:CreateTexture(nil, "ARTWORK")
    divider:SetPoint("TOPLEFT", 212, -8)
    divider:SetPoint("BOTTOMLEFT", 212, 8)
    divider:SetWidth(1)
    divider:SetColorTexture(accentColor[1], accentColor[2], accentColor[3], 0.5)
    page.heading = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    page.heading:SetPoint("TOPLEFT", 224, -10)
    local setLabel = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    setLabel:SetPoint("TOPLEFT", 224, -42)
    setLabel:SetText("Suggested set:")
    page.setDropdown = createSetDropdown(page, 220, function() return db.biomeSets[page.selectedBiome] end,
        function(name) db.biomeSets[page.selectedBiome] = name end)
    page.setDropdown:SetPoint("TOPLEFT", 330, -36)
    page.hint = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    page.hint:SetPoint("TOPLEFT", 224, -70)
    page.hint:SetWidth(390)
    page.hint:SetJustifyH("LEFT")
    addScrollList(page, 222, 88, 366, 40)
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
    return page
end

local function menuOption(parent, x, y, key, title, options, labels)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(156, 26)
    button:SetPoint("TOPLEFT", x, -y)
    button:SetScript("OnClick", function(self)
        MenuUtil.CreateContextMenu(self, function(_, menu)
            menu:CreateTitle(title)
            for _, option in ipairs(options) do
                local value = option
                menu:CreateRadio(labels[value], function() return db[key] == value end, function()
                    db[key] = value
                    if setMenu and setMenu:IsShown() then showSetMenu() end
                    refreshWindow()
                end)
            end
        end)
    end)
    return button
end

local function createQuickSetsTab(frame)
    local page = createTab(frame, "Quick sets")
    local hint = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", 14, -10)
    hint:SetText("Check sets to auto-equip without asking.\nDrag names to reorder the quick list.")
    hint:SetJustifyH("LEFT")
    addScrollList(page, 10, 46, 254)
    page:SetScript("OnShow", refreshSetOrder)
    frame.floatingButton = checkbox(page, 300, 8, "Use floating button instead of minimap", function(self)
        db.floatingButton = self:GetChecked() and true or false
        closeSetMenu()
        updateGearButton()
        refreshWindow()
    end)
    frame.buttonLocked = checkbox(page, 300, 36, "Lock floating button", function(self)
        db.buttonLocked = self:GetChecked() and true or false
    end)
    frame.keepSetListOpen = checkbox(page, 300, 64, "Keep set list open after equipping", function(self)
        db.keepSetListOpen = self:GetChecked() and true or false
    end)
    frame.buttonDirection = menuOption(page, 302, 100, "buttonDirection", "Set list direction",
        { "UP", "DOWN", "LEFT", "RIGHT" }, directionLabels)
    frame.buttonDisplay = menuOption(page, 464, 100, "buttonDisplay", "Show in quick set list",
        { "ICONS", "NAMES", "BOTH" }, displayLabels)
    return page
end

createWindow = function()
    local frame = createPanel()
    frame.rulesTab = createRulesTab(frame)
    frame.biomesTab = createBiomesTab(frame)
    frame.quickSetsTab = createQuickSetsTab(frame)
    frame:SetScript("OnHide", function()
        if pendingSuggestion then evaluate(true) end
    end)
    local status = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    status:SetPoint("BOTTOMLEFT", 24, 20)
    status:SetWidth(500)
    status:SetJustifyH("LEFT")
    frame.status = status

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
events:RegisterEvent("EQUIPMENT_SETS_CHANGED")
events:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED")
events:RegisterEvent("PLAYER_TALENT_UPDATE")
events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" then
        if name ~= addonName then
            return
        end
        if type(ForeverGearSwitcherDB) ~= "table" then
            ForeverGearSwitcherDB = {}
        end
        db = ForeverGearSwitcherDB
        db.enabled = db.enabled == true
        migrateZones()
        if type(db.schemaVersion) ~= "number" or db.schemaVersion < schemaVersion then
            migrateRuleColumns()
            db.schemaVersion = schemaVersion
        end
        sanitizeRules()
        db.showSetIcons = db.showSetIcons ~= false
        db.suggestChanges = db.suggestChanges == true
        db.autoEquipSets = type(db.autoEquipSets) == "table" and db.autoEquipSets or {}
        db.setOrder = type(db.setOrder) == "table" and db.setOrder or {}
        db.floatingButton = db.floatingButton == true
        db.keepSetListOpen = db.keepSetListOpen == true
        db.mapAngle = type(db.mapAngle) == "number" and db.mapAngle or -3 * math.pi / 4
        db.buttonDirection = directionLabels[db.buttonDirection] and db.buttonDirection or "DOWN"
        db.buttonDisplay = displayLabels[db.buttonDisplay] and db.buttonDisplay or "ICONS"
        db.buttonLocked = db.buttonLocked ~= false
        db.buttonX = type(db.buttonX) == "number" and db.buttonX or 0
        db.buttonY = type(db.buttonY) == "number" and db.buttonY or 100
        gearButton = createGearButton()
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
        if event == "EQUIPMENT_SETS_CHANGED" then
            zoneItemCache = nil
            if setMenu and setMenu:IsShown() then showSetMenu() end
        end
        refreshWindow()
        -- A previously active set may no longer be equipped after a world or equipment change.
        evaluate(targetWasEquipped)
    end
end)
events:SetScript("OnUpdate", function(_, elapsed)
    if not db then
        return
    end
    elapsedTime = elapsedTime + elapsed
    if elapsedTime >= 0.5 then
        elapsedTime = 0
        evaluate(false)
    end
end)
