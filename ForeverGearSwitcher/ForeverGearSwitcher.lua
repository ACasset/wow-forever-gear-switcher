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
local createWindow
local refreshWindow
local setOrderWindow
local refreshSetOrderPopup
local zoneWindow
local gearButton
local setMenu
local zoneItemCache
local quickSetButtons = {}
local directionLabels = { UP = "Up", DOWN = "Down", LEFT = "Left", RIGHT = "Right" }
local displayLabels = { ICONS = "Icons only", NAMES = "Names only", BOTH = "Icons and names" }
local gearTexture = "Interface/PaperDollInfoFrame/UI-GearManager-Button"

local rules = {
    { key = "swimming", label = "Swimming" },
    { key = "mounted", label = "Mounted" },
    { key = "zone", label = "Zone" },
    { key = "primarySpec", label = "Primary spec" },
    { key = "secondarySpec", label = "Secondary spec" },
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

local function currentArea(zone)
    local subzone = GetSubZoneText()
    if subzone and subzone ~= "" and (getBiomes(subzone) or db.selectedZones[subzone]) then
        return subzone
    end
    return zone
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
                                return name, "biome", matchedBiomes[biome.key]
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
        local name, kind, item = findZoneItemTarget(zone, area)
        zoneItemCache = { zone = zone, area = area, name = name, kind = kind, item = item }
    end
    return zoneItemCache.name, zoneItemCache.kind, zoneItemCache.item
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
            local area = currentArea(zone)
            if db.zone and (db.selectedZones[area] or db.selectedZones[zone]) then
                local selected = db.selectedZones[area] and area or zone
                return db.zone, selected, "configured", nil, key .. ":" .. selected
            end
            local itemSet, itemType, itemName = getZoneItemTarget(zone, area)
            if itemSet then
                local context = itemType == "biome" and area or zone
                return itemSet, context, itemType, itemName, key .. ":" .. context
            end
        elseif key == "primarySpec" and db.primarySpec and getActiveTalentGroup() == 1 then
            return db.primarySpec, "Primary specialization", "spec", nil, key
        elseif key == "secondarySpec" and db.secondarySpec and getActiveTalentGroup() == 2 then
            return db.secondarySpec, "Secondary specialization", "spec", nil, key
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
        elseif targetType == "spec" then
            prompt = "Equip " .. name .. " for your " .. context .. "?"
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
        tostring(itemName or ""),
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
    else
        local modeKey = contextKey:match("^([^:]+)") or contextKey
        local suggestChanges = db.suggestChangesByRule[modeKey]
        if suggestChanges == nil then
            suggestChanges = db.suggestChanges
        end
        if suggestChanges then
            showSuggestion(target, message, itemName, targetType, contextKey)
            setStatus("Suggested: " .. target)
        else
            clearSuggestion()
            equipSet(target)
        end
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

local function showSettings()
    closeSetMenu()
    if not window then
        window = createWindow()
    end
    refreshWindow()
    window:Show()
end

local function showSetMenu()
    if not setMenu then
        setMenu = CreateFrame("Frame", nil, UIParent)
        setMenu:SetFrameStrata("HIGH")
        setMenu:SetClampedToScreen(true)
    end
    local names = getSetNames()
    local count = #names + 1
    local icons, labels = db.buttonDisplay ~= "NAMES", db.buttonDisplay ~= "ICONS"
    local width = labels and (icons and 182 or 152) or 38
    local height = 38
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
            menuButton.icon:SetSize(26, 26)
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
        menuButton:SetSize(width - 4, height - 4)
        menuButton:ClearAllPoints()
        menuButton:SetPoint("TOPLEFT", 2 + (vertical and line or slot) * width,
            -2 - (vertical and slot or line) * height)
        menuButton.itemName = label
        menuButton.icon:ClearAllPoints()
        menuButton.icon:SetPoint(labels and "LEFT" or "CENTER", labels and 4 or 0, 0)
        menuButton.icon:SetTexture(iconFileID)
        menuButton.icon:SetShown(icons)
        menuButton.label:ClearAllPoints()
        menuButton.label:SetPoint("LEFT", icons and labels and 34 or 4, 0)
        menuButton.label:SetPoint("RIGHT", -4, 0)
        menuButton.label:SetText(labels and label or "")
        menuButton.label:SetShown(labels)
        menuButton:SetScript("OnClick", onClick)
        menuButton:Show()
    end

    for index, name in ipairs(names) do
        local setName = name
        showButton(index, setName, setIcon(name), function()
            closeSetMenu()
            equipSet(setName)
        end)
    end
    showButton(count, "Settings", gearTexture, showSettings)
    for i = count + 1, #quickSetButtons do
        quickSetButtons[i]:Hide()
    end
    setMenu:Show()
end

local function positionOnMap()
    gearButton:ClearAllPoints()
    gearButton:SetPoint("CENTER", Minimap, "CENTER",
        math.cos(db.mapAngle) * Minimap:GetWidth() / 2,
        math.sin(db.mapAngle) * Minimap:GetHeight() / 2)
end

local function positionGearButton()
    if db.floatingButton then
        gearButton:SetParent(UIParent)
        gearButton:ClearAllPoints()
        gearButton:SetPoint("CENTER", UIParent, "CENTER", db.buttonX, db.buttonY)
    else
        gearButton:SetParent(Minimap)
        gearButton:SetFrameLevel(Minimap:GetFrameLevel() + 5)
        positionOnMap()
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
    local button = CreateFrame("Button", "ForeverGearSwitcherButton", UIParent)
    button:SetSize(36, 36)
    button:SetFrameStrata("MEDIUM")
    button:SetScript("OnHide", closeSetMenu)
    button:SetNormalTexture(gearTexture)
    button:SetPushedTexture("Interface/PaperDollInfoFrame/UI-GearManager-Button-Pushed")
    button:SetHighlightTexture("Interface/Buttons/ButtonHilight-Square", "ADD")
    button:GetHighlightTexture():SetAllPoints(button)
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
            positionGearButton()
        end
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Equipment Sets")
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

refreshWindow = function()
    if not window then
        return
    end
    window.enabled:SetChecked(db.enabled)
    window.suggestChanges:SetChecked(db.suggestChanges)
    window.showSetIcons:SetChecked(db.showSetIcons)
    window.floatingButton:SetChecked(db.floatingButton)
    window.buttonLocked:SetChecked(db.buttonLocked)
    window.buttonLocked:SetEnabled(db.floatingButton)
    window.buttonLocked.label:SetAlpha(db.floatingButton and 1 or 0.5)
    window.buttonDirection:SetText("Direction: " .. directionLabels[db.buttonDirection])
    window.buttonDisplay:SetText(displayLabels[db.buttonDisplay])
    local count = 0
    for _ in pairs(db.selectedZones) do
        count = count + 1
    end
    window.zones:SetText("Zones (" .. count .. ")")
    for index, key in ipairs(db.ruleOrder) do
        local row = window.rows[key]
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 20, -170 - (index - 1) * 32)
        row.label:SetText(index .. ".  " .. ruleByKey[key].label)
        row.dropdown:SetText(db[key] or "None")
        local mode = db.suggestChangesByRule[key]
        row.mode:SetText(mode == nil and "Default" or (mode and "Suggest" or "Auto"))
    end
    window.status:SetText(statusText)
    if setOrderWindow and setOrderWindow:IsShown() then
        refreshSetOrderPopup()
    end
end

local function createSetDropdown(parent, key)
    local dropdown = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    dropdown:SetSize(220, 24)
    local arrow = dropdown:CreateTexture(nil, "OVERLAY")
    arrow:SetSize(20, 20)
    arrow:SetPoint("RIGHT", -3, 0)
    arrow:SetTexture("Interface/ChatFrame/UI-ChatIcon-ScrollDown-Up")
    dropdown:SetScript("OnClick", function(self)
        MenuUtil.CreateContextMenu(self, function(_, menu)
            menu:CreateTitle("Choose an equipment set")
            local function selectSet(name)
                db[key] = name
                refreshWindow()
                evaluate(true)
            end
            menu:CreateRadio("None", function() return db[key] == nil end, function() selectSet(nil) end)
            for _, name in ipairs(getSetNames()) do
                local setName = name
                local icon = db.showSetIcons and ("|T" .. setIcon(name) .. ":16:16|t ") or ""
                menu:CreateRadio(icon .. name, function() return db[key] == setName end,
                    function() selectSet(setName) end)
            end
        end)
    end)
    return dropdown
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

refreshSetOrderPopup = function()
    if not setOrderWindow then
        return
    end
    for _, row in ipairs(setOrderWindow.rows) do
        row:Hide()
    end
    local names = getSetNames()
    for index, name in ipairs(names) do
        local row = setOrderWindow.rows[index]
        if not row then
            row = createDragRow(setOrderWindow.content, setOrderWindow, "setOrder", 324, 28)
            row:SetPoint("TOPLEFT", 0, -(index - 1) * 29)
            row.icon = row:CreateTexture(nil, "ARTWORK")
            row.icon:SetSize(20, 20)
            row.icon:SetPoint("LEFT", 4, 0)
            row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            row.label:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
            row.label:SetWidth(284)
            row.label:SetJustifyH("LEFT")
            setOrderWindow.rows[index] = row
        end
        row.value = name
        row.label:SetText(name)
        row.icon:SetTexture(setIcon(name))
        row:Show()
    end
    setOrderWindow.content:SetHeight(math.max(#names * 29, 1))
end

local function createPanel(name, title, width, height)
    local frame = CreateFrame("Frame", name, window or UIParent, "BackdropTemplate")
    frame:SetSize(width, height)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    if window then
        frame:SetFrameLevel(window:GetFrameLevel() + 10)
    end
    frame:SetClampedToScreen(true)
    frame:SetBackdrop({
        bgFile = "Interface/Buttons/WHITE8X8",
        edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
        edgeSize = 12,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    frame:SetBackdropColor(0.055, 0.07, 0.1, 0.98)
    frame:SetBackdropBorderColor(0.25, 0.55, 0.7, 0.9)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    frame.title:SetPoint("TOPLEFT", 20, -18)
    frame.title:SetText(title)
    frame.title:SetTextColor(0.55, 0.82, 1)
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)
    frame.rows = {}
    return frame
end

local function addScrollList(frame, width, top)
    local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 18, -top)
    scroll:SetPoint("BOTTOMLEFT", 18, 18)
    scroll:SetWidth(width)
    frame.scroll = scroll
    frame.content = CreateFrame("Frame", nil, scroll)
    frame.content:SetSize(width, 1)
    scroll:SetScrollChild(frame.content)
end

local function showSetOrderPopup()
    closeSetMenu()
    if zoneWindow then zoneWindow:Hide() end
    if not setOrderWindow then
        setOrderWindow = createPanel(nil, "Drag sets to reorder", 380, 420)
        addScrollList(setOrderWindow, 324, 52)
    end
    refreshSetOrderPopup()
    setOrderWindow:Show()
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

local function selectArea(row)
    if zoneWindow.active then zoneWindow.active:UnlockHighlight() end
    zoneWindow.active = row
    row:LockHighlight()
    zoneWindow.heading:SetText(row.zone)
    local biomes = getBiomes(row.zone) or {}
    for key, button in pairs(zoneWindow.biomes) do
        button:SetChecked(biomes[key] == true)
    end
    zoneWindow.reset:SetEnabled(db.biomeOverrides[row.zone] ~= nil)
end

local function areaChanged(row)
    selectArea(row)
    zoneItemCache = nil
    refreshWindow()
    evaluate(false)
end

local function createZoneWindow()
    local frame = createPanel(nil, "Zones and biomes", 650, 470)
    local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", 22, -46)
    hint:SetText("Check zones to use the Zone rule set. Click a name to edit its biomes for item matching.")
    addScrollList(frame, 280, 78)
    frame.heading = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    frame.heading:SetPoint("TOPLEFT", 350, -80)
    frame.heading:SetWidth(275)
    frame.heading:SetJustifyH("LEFT")
    frame.biomes = {}
    for i, biome in ipairs(zoneData.biomes) do
        local key = biome.key
        frame.biomes[key] = checkbox(frame, 344, 105 + 29 * (i - 1), biome.label, function(self)
            local row = frame.active
            editableBiomes(row.zone)[key] = self:GetChecked() and true or nil
            areaChanged(row)
        end)
    end
    frame.reset = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    frame.reset:SetSize(200, 26)
    frame.reset:SetPoint("BOTTOMLEFT", 348, 22)
    frame.reset:SetText("Restore zone biomes")
    frame.reset:SetScript("OnClick", function()
        db.biomeOverrides[frame.active.zone] = nil
        areaChanged(frame.active)
    end)
    return frame
end

local function showZoneWindow()
    if setOrderWindow then setOrderWindow:Hide() end
    if not zoneWindow then zoneWindow = createZoneWindow() end
    local names, seen = {}, {}
    local function addZone(zone)
        if zone and zone ~= "" and not seen[zone] then
            names[#names + 1] = zone
            seen[zone] = true
        end
    end
    local current = currentArea(GetRealZoneText())
    addZone(current)
    addZone(GetRealZoneText())
    for _, source in ipairs({ zoneData.biomeZones, db.selectedZones, db.biomeOverrides }) do
        for zone in pairs(source) do addZone(zone) end
    end
    table.sort(names)
    local activeIndex = 1
    for index, zone in ipairs(names) do
        local row = zoneWindow.rows[index]
        if not row then
            row = CreateFrame("Button", nil, zoneWindow.content)
            row:SetSize(278, 28)
            row:SetPoint("TOPLEFT", 0, -(index - 1) * 29)
            row:SetHighlightTexture("Interface/QuestFrame/UI-QuestTitleHighlight", "ADD")
            row:SetScript("OnClick", selectArea)
            row.check = checkbox(row, 0, 0, "", function(self)
                db.selectedZones[row.zone] = self:GetChecked() and true or nil
                areaChanged(row)
            end)
            row.check:SetSize(28, 28)
            row.check.label:SetWidth(242)
            row.check.label:SetJustifyH("LEFT")
            row.check.label:SetWordWrap(false)
            zoneWindow.rows[index] = row
        end
        row.zone = zone
        row.check.label:SetText(zone)
        row.check:SetChecked(db.selectedZones[zone] == true)
        row:Show()
        if zone == current then activeIndex = index end
    end
    for i = #names + 1, #zoneWindow.rows do zoneWindow.rows[i]:Hide() end
    zoneWindow.content:SetHeight(#names * 29)
    zoneWindow:Show()
    selectArea(zoneWindow.rows[activeIndex])
    local height = zoneWindow.scroll:GetHeight()
    zoneWindow.scroll:SetVerticalScroll(math.max(0, math.min((activeIndex - 1) * 29, #names * 29 - height)))
end

local function menuOption(parent, x, key, title, options, labels)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(156, 26)
    button:SetPoint("TOPLEFT", x, -103)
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

createWindow = function()
    local frame = createPanel("ForeverGearSwitcherWindow", "Forever Gear Switcher", 650, 450)
    frame:SetScript("OnHide", function()
        if zoneWindow then zoneWindow:Hide() end
        if setOrderWindow then setOrderWindow:Hide() end
    end)
    frame.enabled = checkbox(frame, 18, 40, "Enable automatic switching", function(self)
        db.enabled = self:GetChecked() and true or false
        evaluate(true)
    end)
    frame.suggestChanges = checkbox(frame, 18, 69, "Suggest set changes (show a popup)", function(self)
        db.suggestChanges = self:GetChecked() and true or false
        evaluate(true)
    end)
    frame.showSetIcons = checkbox(frame, 18, 100, "Show set icons in rule menus", function(self)
        db.showSetIcons = self:GetChecked() and true or false
    end)
    frame.floatingButton = checkbox(frame, 308, 40, "Use floating button instead of minimap", function(self)
        db.floatingButton = self:GetChecked() and true or false
        closeSetMenu()
        positionGearButton()
        refreshWindow()
    end)
    frame.buttonLocked = checkbox(frame, 308, 69, "Lock floating button", function(self)
        db.buttonLocked = self:GetChecked() and true or false
    end)
    frame.buttonDirection = menuOption(frame, 310, "buttonDirection", "Set list direction",
        { "UP", "DOWN", "LEFT", "RIGHT" }, directionLabels)
    frame.buttonDisplay = menuOption(frame, 472, "buttonDisplay", "Show in quick set list",
        { "ICONS", "NAMES", "BOTH" }, displayLabels)

    local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", 22, -147)
    hint:SetText("Drag rule names to set priority. The first match wins. Click the mode to override the default.")
    for _, key in ipairs(db.ruleOrder) do
        local ruleKey = key
        local row = createDragRow(frame, frame, "ruleOrder", 610, 30)
        row.value = key
        row.label = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.label:SetPoint("LEFT", 4, 0)
        row.dropdown = createSetDropdown(row, key)
        row.dropdown:SetPoint("LEFT", 148, 0)
        row.mode = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        row.mode:SetSize(96, 24)
        row.mode:SetPoint("LEFT", row.dropdown, "RIGHT", 8, 0)
        row.mode:SetScript("OnClick", function() cycleRuleMode(ruleKey) end)
        frame.rows[key] = row
    end

    frame.zones = CreateFrame("Button", nil, frame.rows.zone, "UIPanelButtonTemplate")
    frame.zones:SetSize(126, 24)
    frame.zones:SetPoint("LEFT", frame.rows.zone.mode, "RIGHT", 8, 0)
    frame.zones:SetScript("OnClick", showZoneWindow)

    local reorderSets = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    reorderSets:SetSize(190, 26)
    reorderSets:SetPoint("TOPLEFT", 24, -372)
    reorderSets:SetText("Reorder quick set list")
    reorderSets:SetScript("OnClick", showSetOrderPopup)

    local status = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    status:SetPoint("BOTTOMLEFT", 24, 22)
    status:SetWidth(500)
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
        db.showSetIcons = db.showSetIcons ~= false
        db.suggestChanges = db.suggestChanges == true
        db.suggestChangesByRule = type(db.suggestChangesByRule) == "table" and db.suggestChangesByRule or {}
        db.setOrder = type(db.setOrder) == "table" and db.setOrder or {}
        db.floatingButton = db.floatingButton == true
        db.mapAngle = type(db.mapAngle) == "number" and db.mapAngle or -3 * math.pi / 4
        db.buttonDirection = directionLabels[db.buttonDirection] and db.buttonDirection or "DOWN"
        db.buttonDisplay = displayLabels[db.buttonDisplay] and db.buttonDisplay or "ICONS"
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
            if type(db.suggestChangesByRule[rule.key]) ~= "boolean" then
                db.suggestChangesByRule[rule.key] = nil
            end
        end
        gearButton = createGearButton()
        positionGearButton()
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
