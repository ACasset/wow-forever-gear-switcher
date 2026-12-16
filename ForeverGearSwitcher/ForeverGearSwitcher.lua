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
local biomeCacheValid
local biomeCacheZone
local biomeCacheSet
local biomeCacheType
local biomeCacheItem

local rules = {
    { key = "swimming", label = "Swimming" },
    { key = "mounted", label = "Mounted" },
    { key = "zone", label = "Zone" },
    { key = "default", label = "Default" },
}

local biomeZones = {
    ["Elwynn Forest"] = { forest = true },
    ["Ashenvale"] = { forest = true },
    ["Mulgore"] = { forest = true },
    ["Westfall"] = { forest = true },
    ["Redridge Mountains"] = { forest = true },
    ["Badlands"] = { wasteland = true },
    ["Blasted Lands"] = { wasteland = true },
    ["Desolace"] = { wasteland = true },
    ["Durotar"] = { wasteland = true },
    ["Silithus"] = { wasteland = true },
}

local biomeItems = {
    [19120] = { forest = "Rune of the Guard Captain" },
    [270225] = { forest = "Jewel of the Guard Captain" },
    [277950] = { wasteland = "Wastewanderer Rations" },
}

local function setStatus(message)
    statusText = message
    if window then
        window.status:SetText(message)
    end
end

local function getBiomeTarget()
    local zone = GetRealZoneText()
    if biomeCacheValid and biomeCacheZone == zone then
        return biomeCacheSet, biomeCacheType, biomeCacheItem
    end
    local biomes = {}
    for biome, enabled in pairs(biomeZones[zone] or {}) do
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
    if not next(biomes) then
        biomeCacheValid = true
        biomeCacheZone = zone
        biomeCacheSet, biomeCacheType, biomeCacheItem = nil, nil, nil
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
            for _, biome in ipairs({ "forest", "wasteland" }) do
                for _, itemID in ipairs(itemIDs) do
                    local matchedBiomes = biomeItems[itemID]
                    if biomes[biome] and matchedBiomes and matchedBiomes[biome] then
                        biomeCacheValid = true
                        biomeCacheZone = zone
                        biomeCacheSet, biomeCacheType, biomeCacheItem = name, biome, matchedBiomes[biome]
                        return biomeCacheSet, biomeCacheType, biomeCacheItem
                    end
                end
            end
        end
    end
    biomeCacheValid = true
    biomeCacheZone = zone
    biomeCacheSet, biomeCacheType, biomeCacheItem = nil, nil, nil
end

local function getTarget()
    if not db.enabled then
        return nil, "Automatic switching is off."
    end
    if IsSwimming() and db.swimming then
        return db.swimming
    end
    if IsMounted() and db.mounted then
        return db.mounted
    end
    if db.zone and db.zoneName ~= "" and GetRealZoneText() == db.zoneName then
        return db.zone, nil, "configured"
    end
    local biomeSet, biome, itemName = getBiomeTarget()
    if biomeSet then
        return biomeSet, biome, "biome", itemName
    end
    if db.default then
        return db.default, nil, "default"
    end
    return nil, "No matching set. Your current gear is unchanged."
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

local function showSuggestion(name, biome, itemName, targetType)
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
            local target = pendingSuggestion
            clearSuggestion()
            if target then
                local currentTarget = getTarget()
                if currentTarget == target then
                    equipSet(target)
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
    pendingSuggestion = name
    suggestionPopup.title:SetText("Suggested gear change")
    if targetType == "biome" then
        suggestionPopup.message:SetText(name .. " contains " .. itemName .. ", recommended for " .. biome .. " areas.")
    else
        suggestionPopup.message:SetText("Equip " .. name .. " for " .. biome .. "?")
    end
    suggestionPopup:Show()
end

local function evaluate(force)
    if not db then
        return
    end
    local target, message, targetType, itemName = getTarget()
    local targetKey = table.concat({
        tostring(target or ""),
        tostring(targetType or ""),
        tostring(message or ""),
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
        showSuggestion(target, targetType == "biome" and message or GetRealZoneText(), itemName, targetType)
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

local function createGearButton()
    local button = CreateFrame("Button", "ForeverGearSwitcherButton", UIParent, "UIPanelButtonTemplate")
    button:SetSize(64, 28)
    button:SetPoint("CENTER", UIParent, "CENTER", db.buttonX, db.buttonY)
    button:SetText("Gear")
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
        GameTooltip:SetText("Forever Gear Switcher")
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
                menu:CreateButton(setName, function()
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
    for _, rule in ipairs(rules) do
        window.buttons[rule.key]:SetText(db[rule.key] or "None")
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

local function cycleSet(key)
    local names = getSetNames()
    local nextName = names[1]
    for index, name in ipairs(names) do
        if name == db[key] then
            nextName = names[index + 1]
            break
        end
    end
    db[key] = nextName
    refreshWindow()
    evaluate(true)
end

local function createWindow()
    local frame = CreateFrame("Frame", "ForeverGearSwitcherWindow", UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(440, 425)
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

    local suggestChanges = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    suggestChanges:SetPoint("TOPLEFT", 18, -62)
    local suggestLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    suggestLabel:SetPoint("LEFT", suggestChanges, "RIGHT", 2, 0)
    suggestLabel:SetText("Suggest set changes (show a popup)")
    suggestChanges:SetScript("OnClick", function(self)
        db.suggestChanges = self:GetChecked() and true or false
        evaluate(true)
    end)
    frame.suggestChanges = suggestChanges

    local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", 22, -95)
    hint:SetText("Click a set to cycle choices. Priority is top to bottom.")

    frame.buttons = {}
    for index, rule in ipairs(rules) do
        local key = rule.key
        local label = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        label:SetPoint("TOPLEFT", 24, -108 - index * 30)
        label:SetText(rule.label)
        local button = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        button:SetSize(220, 24)
        button:SetPoint("LEFT", label, "LEFT", 120, 0)
        button:SetScript("OnClick", function()
            cycleSet(key)
        end)
        frame.buttons[key] = button
    end

    local zoneLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    zoneLabel:SetPoint("TOPLEFT", 24, -258)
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
    forestZones:SetPoint("TOPLEFT", 24, -305)
    forestZones:SetAutoFocus(false)
    forestZones:SetMaxLetters(300)
    forestZones:SetTextInsets(4, 4, 0, 0)
    forestZones:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    forestZones:SetScript("OnEditFocusLost", function(self)
        db.forestZones = self:GetText()
        biomeCacheValid = false
        evaluate(true)
    end)
    local forestLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    forestLabel:SetPoint("BOTTOMLEFT", forestZones, "TOPLEFT", 0, 4)
    forestLabel:SetText("Additional Forest/Grassland zones (comma-separated)")
    frame.forestZones = forestZones

    local wastelandZones = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    wastelandZones:SetSize(370, 24)
    wastelandZones:SetPoint("TOPLEFT", 24, -350)
    wastelandZones:SetAutoFocus(false)
    wastelandZones:SetMaxLetters(300)
    wastelandZones:SetTextInsets(4, 4, 0, 0)
    wastelandZones:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    wastelandZones:SetScript("OnEditFocusLost", function(self)
        db.wastelandZones = self:GetText()
        biomeCacheValid = false
        evaluate(true)
    end)
    local wastelandLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    wastelandLabel:SetPoint("BOTTOMLEFT", wastelandZones, "TOPLEFT", 0, 4)
    wastelandLabel:SetText("Additional Wasteland zones (comma-separated)")
    frame.wastelandZones = wastelandZones

    local status = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    status:SetPoint("TOPLEFT", 24, -390)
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
        db.suggestChanges = db.suggestChanges == true
        db.forestZones = type(db.forestZones) == "string" and db.forestZones or ""
        db.wastelandZones = type(db.wastelandZones) == "string" and db.wastelandZones or ""
        db.buttonLocked = db.buttonLocked ~= false
        db.buttonX = type(db.buttonX) == "number" and db.buttonX or 0
        db.buttonY = type(db.buttonY) == "number" and db.buttonY or 100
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
            biomeCacheValid = false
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
