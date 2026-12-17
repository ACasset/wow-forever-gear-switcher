local addonName = ...
local events = CreateFrame("Frame")
local db
local window
local statusText = "Ready"
local lastTarget
local elapsedTime = 0
local suggestionPopup
local pendingSuggestion
local getSetNames
local zoneItemCacheValid
local zoneItemCacheZone
local zoneItemCacheSet
local zoneItemCacheType
local zoneItemCacheName

local rules = {
    { key = "swimming", label = "Swimming" },
    { key = "mounted", label = "Mounted" },
    { key = "zone", label = "Zone" },
    { key = "default", label = "Default" },
}
local ruleByKey = {}
for _, rule in ipairs(rules) do
    ruleByKey[rule.key] = rule
end

local zoneData = ForeverGearSwitcherZoneData

local function setStatus(message)
    statusText = message
    if window then
        window.status:SetText(message)
    end
end

local function getZoneItemTarget()
    local zone = GetRealZoneText()
    if zoneItemCacheValid and zoneItemCacheZone == zone then
        return zoneItemCacheSet, zoneItemCacheType, zoneItemCacheName
    end
    local biomes = {}
    for biome, enabled in pairs(zoneData.biomeZones[zone] or {}) do
        biomes[biome] = enabled
    end
    for biome, field in pairs({ forest = "forestZones", wasteland = "wastelandZones" }) do
        for entry in (db[field] .. ","):gmatch("(.-),") do
            entry = entry:match("^%s*(.-)%s*$")
            if entry ~= "" and entry == zone then
                biomes = biomes or {}
                biomes[biome] = true
            end
        end
    end
    local matchedZoneItems = zoneData.zoneItems[zone]
    local matchedBattlegroundItems = zoneData.battlegroundZones[zone] and zoneData.battlegroundItems
    if not next(biomes) then
        biomes = nil
    end
    if not biomes and not matchedZoneItems and not matchedBattlegroundItems then
        zoneItemCacheValid = true
        zoneItemCacheZone = zone
        zoneItemCacheSet, zoneItemCacheType, zoneItemCacheName = nil, nil, nil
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
                for _, biome in ipairs({ "forest", "wasteland" }) do
                    for _, itemID in ipairs(itemIDs) do
                        local matchedBiomes = zoneData.biomeItems[itemID]
                        if biomes[biome] and matchedBiomes and matchedBiomes[biome] then
                            zoneItemCacheValid = true
                            zoneItemCacheZone = zone
                            zoneItemCacheSet, zoneItemCacheType, zoneItemCacheName =
                                name, "biome", matchedBiomes[biome]
                            return zoneItemCacheSet, zoneItemCacheType, zoneItemCacheName
                        end
                    end
                end
            end
            for _, itemID in ipairs(itemIDs) do
                local itemName = (matchedZoneItems and matchedZoneItems[itemID])
                    or (matchedBattlegroundItems and matchedBattlegroundItems[itemID])
                if itemName then
                    zoneItemCacheValid = true
                    zoneItemCacheZone = zone
                    zoneItemCacheSet, zoneItemCacheType, zoneItemCacheName =
                        name, "zone", itemName
                    return zoneItemCacheSet, zoneItemCacheType, zoneItemCacheName
                end
            end
        end
    end
    zoneItemCacheValid = true
    zoneItemCacheZone = zone
    zoneItemCacheSet, zoneItemCacheType, zoneItemCacheName = nil, nil, nil
end

local function getTarget()
    if not db.enabled then
        return nil, "Automatic switching is off.", nil, nil, "disabled"
    end
    for _, key in ipairs(db.ruleOrder) do
        if key == "swimming" and db.swimming and IsSwimming() then
            return db.swimming, "Swimming", "swimming", nil, key
        elseif key == "mounted" and db.mounted and IsMounted() then
            return db.mounted, "Mounted", "mounted", nil, key
        elseif key == "zone" then
            local zone = GetRealZoneText()
            if db.zone and db.zoneName ~= "" and zone == db.zoneName then
                return db.zone, zone, "configured", nil, key .. ":" .. zone
            end
            local itemSet, itemType, itemName = getZoneItemTarget()
            if itemSet then
                return itemSet, zone, itemType, itemName, key .. ":" .. zone
            end
        elseif key == "default" and db.default then
            return db.default, "Default rule", "default", nil, key
        end
    end
    return nil, "No matching set. Your current gear is unchanged.", nil, nil, "none"
end

local function clearSuggestion()
    if suggestionPopup and suggestionPopup:IsShown() then
        suggestionPopup:Hide()
    end
    pendingSuggestion = nil
end

local function equipSet(name)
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
        setStatus("Equipped: " .. name)
        return true
    end
    setStatus("Could not equip " .. name .. ". Check your bags.")
    return false
end

local function showSuggestion(name, context, itemName, targetType, contextKey)
    if not suggestionPopup then
        local popup = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
        popup:SetSize(360, 140)
        popup:SetPoint("CENTER")
        popup:SetFrameStrata("DIALOG")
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
        popup.message:SetPoint("TOP", 0, -50)
        popup.message:SetWidth(320)
        popup.message:SetJustifyH("CENTER")
        local equip = CreateFrame("Button", nil, popup, "UIPanelButtonTemplate")
        equip:SetSize(100, 26)
        equip:SetPoint("BOTTOMLEFT", 55, 18)
        equip:SetText("Equip")
        equip:SetScript("OnClick", function()
            local suggestion = pendingSuggestion
            clearSuggestion()
            if suggestion then
                local currentTarget, _, _, _, currentContextKey = getTarget()
                if currentTarget == suggestion.name and currentContextKey == suggestion.contextKey then
                    equipSet(suggestion.name)
                else
                    setStatus("Suggestion expired because the current gear rule changed.")
                end
            end
        end)
        local dismiss = CreateFrame("Button", nil, popup, "UIPanelButtonTemplate")
        dismiss:SetSize(100, 26)
        dismiss:SetPoint("BOTTOMRIGHT", -55, 18)
        dismiss:SetText("Dismiss")
        dismiss:SetScript("OnClick", clearSuggestion)
        popup:SetScript("OnHide", function() pendingSuggestion = nil end)
        suggestionPopup = popup
    end
    pendingSuggestion = { name = name, contextKey = contextKey }
    suggestionPopup.title:SetText("Suggested gear change")
    if targetType == "biome" or targetType == "zone" then
        suggestionPopup.message:SetText(name .. " contains " .. itemName .. ", recommended for " .. context .. ".")
    else
        local prompt
        if targetType == "mounted" then
            prompt = "Equip " .. name .. " while mounted?"
        elseif targetType == "swimming" then
            prompt = "Equip " .. name .. " while swimming?"
        elseif targetType == "configured" then
            prompt = "Equip " .. name .. " in " .. context .. "?"
        else
            prompt = "Equip " .. name .. " as your default set?"
        end
        suggestionPopup.message:SetText(prompt)
    end
    suggestionPopup:Show()
end

local function evaluate(force)
    if not db then
        return
    end
    local target, message, targetType, itemName, contextKey = getTarget()
    local targetKey = table.concat({
        tostring(target or ""),
        tostring(targetType or ""),
        tostring(message or ""),
        tostring(contextKey or ""),
    }, "\31")
    if not force and targetKey == lastTarget then
        return
    end
    lastTarget = targetKey
    if not target then
        clearSuggestion()
        setStatus(message)
        return
    end
    if InCombatLockdown() then
        setStatus("Waiting until combat ends: " .. target)
        return
    end
    local id = C_EquipmentSet.GetEquipmentSetID(target)
    if not id then
        setStatus("Set not found: " .. target)
        return
    end
    local _, _, _, isEquipped = C_EquipmentSet.GetEquipmentSetInfo(id)
    if isEquipped then
        clearSuggestion()
        setStatus("Active: " .. target)
    elseif db.suggestChanges then
        showSuggestion(target, message, itemName, targetType, contextKey)
        setStatus("Suggested: " .. target)
    else
        clearSuggestion()
        equipSet(target)
    end
end

getSetNames = function()
    local names = {}
    for _, id in ipairs(C_EquipmentSet.GetEquipmentSetIDs() or {}) do
        local name = C_EquipmentSet.GetEquipmentSetInfo(id)
        if name then
            names[#names + 1] = name
        end
    end
    table.sort(names)
    return names
end

local function addSetMenuButton(menu, name, onClick, iconName)
    local description = menu:CreateButton(name, onClick)
    if db.showSetIcons then
        local id = C_EquipmentSet.GetEquipmentSetID(iconName or name)
        if id then
            local _, iconFileID = C_EquipmentSet.GetEquipmentSetInfo(id)
            if iconFileID then
                description:AddInitializer(function(button)
                    local icon = button:AttachTexture()
                    icon:SetSize(16, 16)
                    icon:SetPoint("LEFT", button, "LEFT", 4, 0)
                    icon:SetTexture(iconFileID)
                    local text = button.fontString or button:GetFontString()
                    if text then
                        text:ClearAllPoints()
                        text:SetPoint("LEFT", icon, "RIGHT", 4, 0)
                        text:SetPoint("RIGHT", button, "RIGHT", -4, 0)
                        text:SetJustifyH("LEFT")
                    end
                end)
            end
        end
    end
    return description
end

local function createGearButton()
    local button = CreateFrame("Button", "ForeverGearSwitcherButton", UIParent)
    button:SetSize(36, 36)
    button:SetPoint("CENTER", UIParent, "CENTER", db.buttonX, db.buttonY)
    button:SetNormalTexture("Interface/PaperDollInfoFrame/UI-GearManager-Button")
    button:SetPushedTexture("Interface/PaperDollInfoFrame/UI-GearManager-Button-Pushed")
    button:SetHighlightTexture("Interface/Buttons/UI-MicroButton-Hilight", "ADD")
    button:SetMovable(true)
    button:SetClampedToScreen(true)
    button:RegisterForDrag("LeftButton")
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetScript("OnDragStart", function(self)
        if not db.buttonLocked then
            self:StartMoving()
            self.isMoving = true
        end
    end)
    button:SetScript("OnDragStop", function(self)
        if not self.isMoving then
            return
        end
        self:StopMovingOrSizing()
        self.isMoving = false
        local x, y = self:GetCenter()
        local parentX, parentY = UIParent:GetCenter()
        if x and y and parentX and parentY then
            db.buttonX, db.buttonY = x - parentX, y - parentY
            self:ClearAllPoints()
            self:SetPoint("CENTER", UIParent, "CENTER", db.buttonX, db.buttonY)
        end
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Equipment Sets")
        GameTooltip:AddLine("Left-click: equipment sets", 1, 1, 1)
        GameTooltip:AddLine("Right-click: lock or unlock; drag when unlocked", 1, 1, 1)
        GameTooltip:AddLine(db.buttonLocked and "Locked" or "Unlocked", 1, 1, 1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:SetScript("OnClick", function(self, mouseButton)
        if mouseButton == "RightButton" then
            db.buttonLocked = not db.buttonLocked
            GameTooltip:Hide()
            return
        end
        MenuUtil.CreateContextMenu(self, function(_, menu)
            menu:CreateTitle("Equipment sets")
            local names = getSetNames()
            if #names == 0 then
                menu:CreateTitle("No equipment sets")
            end
            for _, name in ipairs(names) do
                local setName = name
                addSetMenuButton(menu, setName, function()
                    if InCombatLockdown() then
                        setStatus("Cannot equip a set during combat.")
                        print("|cff33ff99Forever Gear Switcher:|r Cannot equip a set during combat.")
                        return
                    end
                    local id = C_EquipmentSet.GetEquipmentSetID(setName)
                    if not id then
                        setStatus("Set not found: " .. setName)
                        print("|cff33ff99Forever Gear Switcher:|r Set not found: " .. setName)
                    else
                        equipSet(setName)
                    end
                end)
            end
        end)
    end)
    return button
end

local function refreshWindow()
    if not window then
        return
    end
    window.enabled:SetChecked(db.enabled)
    window.suggestChanges:SetChecked(db.suggestChanges)
    window.showSetIcons:SetChecked(db.showSetIcons)
    for _, rule in ipairs(rules) do
        window.buttons[rule.key]:SetText((db[rule.key] or "None") .. "  ▼")
        local position
        for index, key in ipairs(db.ruleOrder) do
            if key == rule.key then
                position = index
                break
            end
        end
        window.priorities[rule.key]:SetText(tostring(position or "-"))
    end
    for index, key in ipairs(db.ruleOrder) do
        local row = window.rows[key]
        row.label:ClearAllPoints()
        row.label:SetPoint("TOPLEFT", 24, -130 - index * 30)
        row.priority:ClearAllPoints()
        row.priority:SetPoint("LEFT", row.label, "LEFT", 105, 0)
        row.dropdown:ClearAllPoints()
        row.dropdown:SetPoint("LEFT", row.label, "LEFT", 130, 0)
        row.up:ClearAllPoints()
        row.up:SetPoint("LEFT", row.dropdown, "RIGHT", 4, 0)
        row.down:ClearAllPoints()
        row.down:SetPoint("LEFT", row.up, "RIGHT", 2, 0)
    end
    if not window.zoneName:HasFocus() then
        window.zoneName:SetText(db.zoneName)
    end
    if not window.forestZones:HasFocus() then
        window.forestZones:SetText(db.forestZones)
    end
    if not window.wastelandZones:HasFocus() then
        window.wastelandZones:SetText(db.wastelandZones)
    end
    window.status:SetText(statusText)
end

local function createSetDropdown(parent, key)
    local dropdown = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    dropdown:SetSize(220, 24)
    dropdown:SetScript("OnClick", function(self)
        MenuUtil.CreateContextMenu(self, function(_, menu)
            menu:CreateTitle("Choose an equipment set")
            menu:CreateButton(db[key] == nil and "None  ✓" or "None", function()
                db[key] = nil
                refreshWindow()
                evaluate(true)
            end)
            for _, name in ipairs(getSetNames()) do
                local setName = name
                local label = setName == db[key] and (setName .. "  ✓") or setName
                addSetMenuButton(menu, label, function()
                    db[key] = setName
                    refreshWindow()
                    evaluate(true)
                end, setName)
            end
        end)
    end)
    return dropdown
end

local function moveRule(key, offset)
    local currentIndex
    for index, ruleKey in ipairs(db.ruleOrder) do
        if ruleKey == key then
            currentIndex = index
            break
        end
    end
    local targetIndex = currentIndex and currentIndex + offset
    if not targetIndex or targetIndex < 1 or targetIndex > #db.ruleOrder then
        return
    end
    db.ruleOrder[currentIndex], db.ruleOrder[targetIndex] = db.ruleOrder[targetIndex], db.ruleOrder[currentIndex]
    lastTarget = nil
    refreshWindow()
    evaluate(true)
end

local function createWindow()
    local frame = CreateFrame("Frame", "ForeverGearSwitcherWindow", UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(480, 455)
    frame:SetPoint("CENTER")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    frame.title:SetPoint("TOP", 0, -6)
    frame.title:SetText("Forever Gear Switcher")

    local enabled = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    enabled:SetPoint("TOPLEFT", 18, -35)
    local enabledLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    enabledLabel:SetPoint("LEFT", enabled, "RIGHT", 2, 0)
    enabledLabel:SetText("Enable automatic switching")
    enabled:SetScript("OnClick", function(self)
        db.enabled = self:GetChecked() and true or false
        evaluate(true)
    end)
    frame.enabled = enabled

    local showSetIcons = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    showSetIcons:SetPoint("TOPLEFT", 18, -62)
    local iconLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    iconLabel:SetPoint("LEFT", showSetIcons, "RIGHT", 2, 0)
    iconLabel:SetText("Show equipment set icons in menus")
    showSetIcons:SetScript("OnClick", function(self)
        db.showSetIcons = self:GetChecked() and true or false
    end)
    frame.showSetIcons = showSetIcons

    local suggestChanges = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    suggestChanges:SetPoint("TOPLEFT", 18, -89)
    local suggestLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    suggestLabel:SetPoint("LEFT", suggestChanges, "RIGHT", 2, 0)
    suggestLabel:SetText("Suggest set changes (show a popup)")
    suggestChanges:SetScript("OnClick", function(self)
        db.suggestChanges = self:GetChecked() and true or false
        evaluate(true)
    end)
    frame.suggestChanges = suggestChanges

    local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", 22, -117)
    hint:SetText("Rule order is priority. Use arrows to reorder.")

    frame.buttons = {}
    frame.priorities = {}
    frame.rows = {}
    for _, key in ipairs(db.ruleOrder) do
        local ruleKey = key
        local rule = ruleByKey[ruleKey]
        local label = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        label:SetText(rule.label)
        local priority = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        frame.priorities[ruleKey] = priority
        local button = createSetDropdown(frame, ruleKey)
        frame.buttons[ruleKey] = button
        local up = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        up:SetSize(26, 24)
        up:SetText("↑")
        up:SetScript("OnClick", function() moveRule(ruleKey, -1) end)
        local down = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        down:SetSize(26, 24)
        down:SetText("↓")
        down:SetScript("OnClick", function() moveRule(ruleKey, 1) end)
        frame.rows[ruleKey] = {
            label = label,
            priority = priority,
            dropdown = button,
            up = up,
            down = down,
        }
    end

    local zoneLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    zoneLabel:SetPoint("TOPLEFT", 24, -280)
    zoneLabel:SetText("Zone name")
    local zoneName = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    zoneName:SetSize(210, 24)
    zoneName:SetPoint("LEFT", zoneLabel, "LEFT", 125, 0)
    zoneName:SetAutoFocus(false)
    zoneName:SetMaxLetters(100)
    zoneName:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    zoneName:SetScript("OnEscapePressed", function(self)
        self:SetText(db.zoneName)
        self:ClearFocus()
    end)
    zoneName:SetScript("OnEditFocusLost", function(self)
        db.zoneName = self:GetText():match("^%s*(.-)%s*$")
        self:SetText(db.zoneName)
        evaluate(true)
    end)
    frame.zoneName = zoneName

    local forestZones = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    forestZones:SetSize(370, 24)
    forestZones:SetPoint("TOPLEFT", 24, -327)
    forestZones:SetAutoFocus(false)
    forestZones:SetMaxLetters(300)
    forestZones:SetTextInsets(4, 4, 0, 0)
    forestZones:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    forestZones:SetScript("OnEditFocusLost", function(self)
        db.forestZones = self:GetText()
        zoneItemCacheValid = false
        evaluate(true)
    end)
    local forestLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    forestLabel:SetPoint("BOTTOMLEFT", forestZones, "TOPLEFT", 0, 4)
    forestLabel:SetText("Additional Forest/Grassland zones (comma-separated)")
    frame.forestZones = forestZones

    local wastelandZones = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    wastelandZones:SetSize(370, 24)
    wastelandZones:SetPoint("TOPLEFT", 24, -372)
    wastelandZones:SetAutoFocus(false)
    wastelandZones:SetMaxLetters(300)
    wastelandZones:SetTextInsets(4, 4, 0, 0)
    wastelandZones:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    wastelandZones:SetScript("OnEditFocusLost", function(self)
        db.wastelandZones = self:GetText()
        zoneItemCacheValid = false
        evaluate(true)
    end)
    local wastelandLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    wastelandLabel:SetPoint("BOTTOMLEFT", wastelandZones, "TOPLEFT", 0, 4)
    wastelandLabel:SetText("Additional Wasteland zones (comma-separated)")
    frame.wastelandZones = wastelandZones

    local status = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    status:SetPoint("TOPLEFT", 24, -412)
    status:SetPoint("RIGHT", -24, 0)
    status:SetJustifyH("LEFT")
    frame.status = status

    local retry = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    retry:SetSize(90, 24)
    retry:SetPoint("BOTTOMRIGHT", -22, 16)
    retry:SetText("Retry")
    retry:SetScript("OnClick", function() evaluate(true) end)
    frame:Hide()
    return frame
end

events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
events:RegisterEvent("EQUIPMENT_SETS_CHANGED")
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
        db.zoneName = type(db.zoneName) == "string" and db.zoneName or ""
        db.showSetIcons = db.showSetIcons ~= false
        db.suggestChanges = db.suggestChanges == true
        db.forestZones = type(db.forestZones) == "string" and db.forestZones or ""
        db.wastelandZones = type(db.wastelandZones) == "string" and db.wastelandZones or ""
        db.buttonLocked = db.buttonLocked ~= false
        db.buttonX = type(db.buttonX) == "number" and db.buttonX or 0
        db.buttonY = type(db.buttonY) == "number" and db.buttonY or 100
        local validOrder, seen = {}, {}
        for _, key in ipairs(type(db.ruleOrder) == "table" and db.ruleOrder or {}) do
            if ruleByKey[key] and not seen[key] then
                validOrder[#validOrder + 1] = key
                seen[key] = true
            end
        end
        for _, rule in ipairs(rules) do
            if not seen[rule.key] then
                validOrder[#validOrder + 1] = rule.key
            end
        end
        db.ruleOrder = validOrder
        for _, rule in ipairs(rules) do
            if type(db[rule.key]) ~= "string" or db[rule.key] == "" then
                db[rule.key] = nil
            end
        end
        createGearButton()
        SLASH_FOREVERGEARSWITCHER1 = "/fgs"
        SlashCmdList.FOREVERGEARSWITCHER = function()
            if not window then
                window = createWindow()
            end
            refreshWindow()
            if window:IsShown() then
                window:Hide()
            else
                window:Show()
            end
        end
        events:UnregisterEvent("ADDON_LOADED")
    elseif db then
        if event == "EQUIPMENT_SETS_CHANGED" then
            zoneItemCacheValid = false
        end
        refreshWindow()
        evaluate(true)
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
