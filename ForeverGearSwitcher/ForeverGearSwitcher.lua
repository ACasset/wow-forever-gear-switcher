local addonName = ...
local events = CreateFrame("Frame")
local db
local window
local statusText = "Ready"
local lastTarget
local elapsedTime = 0

local rules = {
    { key = "swimming", label = "Swimming" },
    { key = "mounted", label = "Mounted" },
    { key = "zone", label = "Zone" },
    { key = "default", label = "Default" },
}

local function setStatus(message)
    statusText = message
    if window then
        window.status:SetText(message)
    end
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
        return db.zone
    end
    if db.default then
        return db.default
    end
    return nil, "No matching set. Your current gear is unchanged."
end

local function evaluate(force)
    if not db then
        return
    end
    local target, message = getTarget()
    if not force and target == lastTarget then
        return
    end
    lastTarget = target
    if not target then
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
        setStatus("Active: " .. target)
    elseif C_EquipmentSet.UseEquipmentSet(id) then
        setStatus("Equipped: " .. target)
    else
        setStatus("Could not equip " .. target .. ". Check your bags, then click Retry.")
    end
end

local function getSetNames()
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
                    elseif C_EquipmentSet.UseEquipmentSet(id) then
                        setStatus("Equipped: " .. setName)
                    else
                        setStatus("Could not equip " .. setName .. ". Check your bags.")
                        print("|cff33ff99Forever Gear Switcher:|r Could not equip " .. setName .. ". Check your bags.")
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
    for _, rule in ipairs(rules) do
        window.buttons[rule.key]:SetText(db[rule.key] or "None")
    end
    if not window.zoneName:HasFocus() then
        window.zoneName:SetText(db.zoneName)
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
    frame:SetSize(420, 345)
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

    local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", 22, -72)
    hint:SetText("Click a set to cycle choices. Priority is top to bottom.")

    frame.buttons = {}
    for index, rule in ipairs(rules) do
        local key = rule.key
        local label = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        label:SetPoint("TOPLEFT", 24, -85 - index * 30)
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
    zoneLabel:SetPoint("TOPLEFT", 24, -235)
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

    local status = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    status:SetPoint("TOPLEFT", 24, -265)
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
