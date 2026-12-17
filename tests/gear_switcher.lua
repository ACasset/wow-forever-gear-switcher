-- Run from the repository root with lua5.1 tests/gear_switcher.lua.
local frames, choices = {}, {}
local widget = {}
local function noop() end
for method in ([[
    SetFrameStrata SetFrameLevel SetClampedToScreen SetBackdrop SetBackdropColor SetBackdropBorderColor
    SetHighlightTexture SetAllPoints SetTextColor SetJustifyH SetWordWrap
    SetColorTexture SetAlpha SetMovable SetUserPlaced SetScrollChild SetVerticalScroll EnableMouse RegisterForDrag
    RegisterForClicks LockHighlight UnlockHighlight StartMoving StopMovingOrSizing
]]):gmatch("%S+") do
    widget[method] = noop
end
function CreateFrame(kind, name, parent)
    local frame = setmetatable({ parent = parent, scripts = {}, shown = true }, { __index = widget })
    frames[#frames + 1] = frame
    if name then _G[name] = frame end
    return frame
end
function widget:CreateTexture() return CreateFrame("Texture", nil, self) end
widget.CreateFontString = widget.CreateTexture
widget.CreateMaskTexture = widget.CreateTexture
widget.GetHighlightTexture = widget.CreateTexture
function widget:SetNormalTexture() self.normal = self:CreateTexture() end
function widget:SetPushedTexture() self.pushed = self:CreateTexture() end
function widget:GetNormalTexture() return self.normal end
function widget:GetPushedTexture() return self.pushed end
function widget:AddMaskTexture(mask) self.mask = mask end
function widget:RemoveMaskTexture(mask) assert(self.mask == mask); self.mask = nil end
function widget:SetScript(event, fn) self.scripts[event] = fn end
function widget:RegisterEvent(event)
    self.events = self.events or {}
    self.events[event] = true
end
function widget:UnregisterEvent(event) self.events[event] = nil end
function widget:SetParent(parent) self.parent = parent end
function widget:fire(event, ...)
    if event == "OnEvent" and not self.events[(...)] then return end
    self.scripts[event](self, ...)
end
function widget:SetChecked(value) self.checked = value end
function widget:GetChecked() return self.checked end
function widget:SetEnabled(value) self.enabled = value end
function widget:SetTexture(value) self.texture = value end
function widget:SetText(value) self.text = value end
function widget:SetShown(value)
    if value then self:Show() else self:Hide() end
end
function widget:Show()
    if self.shown then return end
    self.shown = true
    if self.scripts.OnShow then self:fire("OnShow") end
end
function widget:Hide()
    if not self.shown then return end
    self.shown = false
    if self.scripts.OnHide then self:fire("OnHide") end
end
function widget:IsShown() return self.shown end
function widget:GetFrameLevel() return 1 end
function widget:GetEffectiveScale() return 1 end
function widget:GetTop() return 600 end
function widget:GetBottom() return 200 end
function widget:GetCenter() return self.x or 600, self.y or 400 end
function widget:SetPoint(...) self.point = { ... } end
function widget:ClearAllPoints() self.point = nil end
function widget:SetSize(w, h) self.w, self.h = w, h end
function widget:SetWidth(w) self.w = w end
function widget:SetHeight(h) self.h = h end
function widget:GetHeight() return self.h or 370 end
function widget:GetWidth() return self.w end
function widget:IsMouseOver() return self.hovered end
function widget:click(value)
    if type(value) == "boolean" then self:SetChecked(value) end
    self:fire("OnClick", value)
end
local function find(field, value)
    for i = #frames, 1, -1 do
        local frame = frames[i]
        if frame[field] == value then return frame end
    end
    error("Missing widget: " .. value)
end
local function drag(row, target)
    target.hovered = true
    row:fire("OnDragStart")
    row:fire("OnUpdate", 0.1)
    row:fire("OnDragStop")
    target.hovered = false
end

MenuUtil = {
    CreateContextMenu = function(owner, populate)
        choices = {}
        populate(owner, {
            CreateTitle = noop,
            CreateRadio = function(_, name, _, select) choices[name] = select end,
        })
    end,
}
local zone, subzone, equipped, combat = "Tanaris", "", nil, false
local swimming, mounted = false, false
function IsSwimming() return swimming end
function IsMounted() return mounted end
function GetRealZoneText() return zone end
function GetSubZoneText() return subzone end
function GetCursorPosition() return 800, 400 end
function InCombatLockdown() return combat end
local sets = { "Dunes", "Forest", "Travel" }
local items = { 274648, 19120, 279863 }
C_EquipmentSet = {
    GetEquipmentSetIDs = function() return { 1, 2, 3 } end,
    GetEquipmentSetID = function(name)
        for i, set in ipairs(sets) do if set == name then return i end end
    end,
    GetEquipmentSetInfo = function(id) return sets[id], id, id, equipped == id end,
    GetItemIDs = function(id) return { items[id] } end,
    UseEquipmentSet = function(id) equipped = id; return true end,
}
UIParent = CreateFrame("Frame")
UIParent:SetSize(1200, 800)
Minimap = CreateFrame("Frame")
Minimap:SetSize(150, 150)
GameTooltip = CreateFrame("GameTooltip")
function GameTooltip:SetOwner() self.lines = {} end
function GameTooltip:AddLine(text) self.lines[#self.lines + 1] = text end
local version = "v1.2.1"
C_AddOns = { GetAddOnMetadata = function(name, field)
    assert(name == "FGS" and field == "Version")
    return version
end }
local function tooltipReason(button)
    button:fire("OnEnter")
    assert(GameTooltip.text:find(version, 1, true))
    button:fire("OnLeave")
    return GameTooltip.lines[1]
end
local function checkTab(settings, active)
    for _, page in ipairs({ settings.rulesTab, settings.zonesTab, settings.quickSetsTab }) do
        assert(page.parent == settings and page:IsShown() == (page == active))
    end
end
SlashCmdList = {}
dofile("ForeverGearSwitcher/ZoneData.lua")
local function loadAddon(db)
    ForeverGearSwitcherDB = db
    local index = #frames + 1
    assert(loadfile("ForeverGearSwitcher/ForeverGearSwitcher.lua"))("FGS")
    local events = frames[index]
    events:fire("OnEvent", "ADDON_LOADED", "FGS")
    return events
end

local db = {
    enabled = true, zone = "Travel", zoneName = "Old Zone",
    forestZones = " Other, Old Zone, ", wastelandZones = "Old Zone, Elwynn Forest",
    buttonX = 15, buttonY = -26, default = "Dunes", suggestChangesByRule = { default = true },
    ruleOrder = { "default", "zone", "swimming", "mounted", "primarySpec", "secondarySpec" },
}
local events = loadAddon(db)
assert(db.selectedZones["Old Zone"] and db.biomeOverrides.Other.forest)
assert(db.biomeOverrides["Old Zone"].forest and db.biomeOverrides["Old Zone"].wasteland)
assert(db.biomeOverrides["Elwynn Forest"].forest and db.biomeOverrides["Elwynn Forest"].wasteland)
assert(not db.zoneName and not db.forestZones and not db.wastelandZones)
assert(not db.default and db.suggestChangesByRule.default == nil)
assert(table.concat(db.ruleOrder, ",") == "zone,swimming,mounted,primarySpec,secondarySpec")
events:fire("OnUpdate", 0.5)
assert(equipped == 1)
subzone = "Gadgetzan"
events:fire("OnUpdate", 0.5)
assert(equipped == 3)
subzone = ""
events:fire("OnUpdate", 0.5)
assert(equipped == 1)

local gear = ForeverGearSwitcherButton
assert(gear.point[2] == Minimap and gear.border:IsShown() and gear.normal.mask and gear.pushed.mask)
local reason = tooltipReason(gear)
assert(reason:find("Dunes") and reason:find("The Desert Rose") and reason:find("Tanaris (Desert)", 1, true))
gear:fire("OnDragStart")
gear:fire("OnUpdate", 0.1)
gear:fire("OnDragStop")
assert(gear.point[4] == 75 and gear.point[5] == 0)
gear:click("RightButton")
local settings = ForeverGearSwitcherWindow
checkTab(settings, settings.rulesTab)
assert(settings.reason.text == reason and settings.rows.zone.label.text:find("Specific biomes"))
settings.quickSetsTab.tab:click()
checkTab(settings, settings.quickSetsTab)
gear:click("LeftButton")
local quick = find("itemName", "Dunes")
for _, frame in ipairs(frames) do assert(frame.itemName ~= "Settings") end
assert(quick.icon.shown and not quick.label.shown)
quick:click()
assert(not quick.parent:IsShown() and not settings.keepSetListOpen.checked)
gear:click("LeftButton")
settings.buttonDisplay:click()
choices["Names only"]()
assert(not quick.icon.shown and quick.label.text == "Dunes")
settings.floatingButton:click(true)
assert(gear.point[2] == UIParent and gear.point[4] == 15 and gear.point[5] == -26)
assert(not gear.border:IsShown() and not gear.normal.mask and not gear.pushed.mask)
assert(tooltipReason(gear) == settings.reason.text)
gear:click("MiddleButton")
assert(not settings.buttonLocked.checked and not db.buttonLocked)
gear:fire("OnDragStart")
gear.x, gear.y = 840, 560
gear:fire("OnDragStop")
assert(db.buttonX == 240 and db.buttonY == 160)
gear:click("MiddleButton")
assert(settings.buttonLocked.checked and db.buttonLocked)
settings.floatingButton:click(false)
assert(gear.parent == Minimap and gear.point[4] == 75)
assert(gear.border:IsShown() and gear.normal.mask and gear.pushed.mask)
settings.floatingButton:click(true)
assert(gear.point[4] == 240 and gear.point[5] == 160)
settings.buttonDisplay:click()
choices["Icons and names"]()
gear:click("LeftButton")
assert(quick.icon.shown and quick.label.shown and quick.label.text == "Dunes")
combat = true
find("itemName", "Travel"):click()
assert(equipped == 1 and not quick.parent:IsShown())
combat = false
settings.keepSetListOpen:click(true)
gear:click("LeftButton")
find("itemName", "Travel"):click()
assert(equipped == 3 and quick.parent:IsShown())
quick:click()
assert(equipped == 1 and quick.parent:IsShown())
gear:click("LeftButton")
assert(not quick.parent:IsShown())

settings.rulesTab.tab:click()
settings.zones:click()
local editor = settings.zonesTab
checkTab(settings, editor)
assert(editor.biomes.desert.checked and editor.biomes.wasteland.checked)
editor.biomes.desert:click(false)
editor.biomes.wasteland:click(false)
assert(not next(db.biomeOverrides.Tanaris) and ForeverGearSwitcherZoneData.biomeZones.Tanaris.desert)
editor.biomes.forest:click(true)
assert(equipped == 2 and settings.reason.text:find("Rune of the Guard Captain"))
find("text", "Restore default zone biomes"):click()
assert(equipped == 1 and not db.biomeOverrides.Tanaris)
find("zone", "Tanaris").check:click(true)
assert(equipped == 3 and db.selectedZones.Tanaris and db.selectedZones["Old Zone"])
assert(settings.reason.text:find("Travel") and settings.reason.text:find("Tanaris") and
    settings.reason.text:find("Specific biomes"))
subzone = "Gadgetzan"
events:fire("OnUpdate", 0.5)
assert(settings.status.text == "Equipped: Travel")
subzone = ""
find("zone", "Tanaris").check:click(false)
editor.biomes.forest:click(true)
assert(equipped == 1)
local order = settings.quickSetsTab
order.tab:click()
checkTab(settings, order)
order.scroll.hovered = true
drag(order.rows[1], order.rows[3])
assert(table.concat(db.setOrder, ",") == "Forest,Travel,Dunes" and equipped == 2)
settings.rulesTab.tab:click()
checkTab(settings, settings.rulesTab)
drag(settings.rows.secondarySpec, settings.rows.mounted)
assert(table.concat(db.ruleOrder, ",") == "zone,swimming,secondarySpec,mounted,primarySpec")
settings.rows.secondarySpec.dropdown:click()
choices["|T3:16:16|t Travel"]()
assert(db.secondarySpec == "Travel")
loadAddon(db)
assert(db.biomeOverrides.Tanaris.forest and db.floatingButton and db.buttonDisplay == "BOTH" and db.keepSetListOpen)
assert(db.ruleOrder[3] == "secondarySpec" and db.setOrder[1] == "Forest")
local fresh = {}
loadAddon(fresh)
assert(ForeverGearSwitcherButton.parent == Minimap and not next(fresh.biomeOverrides) and not fresh.keepSetListOpen)

local specGroup = 1
C_SpecializationInfo = { GetActiveSpecGroup = function() return specGroup end }
GetAddOnMetadata, C_AddOns = C_AddOns.GetAddOnMetadata, nil
zone, equipped = "Nowhere", nil
events = loadAddon({ enabled = true, primarySpec = "Forest", secondarySpec = "Travel" })
events:fire("OnUpdate", 0.5)
assert(equipped == 2 and tooltipReason(ForeverGearSwitcherButton):find("Primary specialization"))
specGroup = 2
events:fire("OnEvent", "ACTIVE_TALENT_GROUP_CHANGED", 2, 1)
assert(equipped == 3 and tooltipReason(ForeverGearSwitcherButton):find("Secondary specialization"))

zone, equipped = "Tanaris", nil
local suggestions = { enabled = true, suggestChanges = true, mounted = "Travel", swimming = "Forest" }
events = loadAddon(suggestions)
events:fire("OnUpdate", 0.5)
local popup = find("text", "Suggested gear change").parent
local dismiss, equip = find("text", "Dismiss"), find("text", "Equip")
assert(popup:IsShown() and dismiss.point[1] == "BOTTOMLEFT" and equip.point[1] == "BOTTOMRIGHT")
combat = true
events:fire("OnEvent", "PLAYER_REGEN_DISABLED")
assert(not popup:IsShown() and not equipped)
mounted = true
events:fire("OnUpdate", 0.5)
assert(not popup:IsShown() and not equipped)
combat = false
events:fire("OnEvent", "PLAYER_REGEN_ENABLED")
assert(popup:IsShown() and popup.message.text:find("Travel") and not equipped)
mounted = false
events:fire("OnUpdate", 0.5)
gear = ForeverGearSwitcherButton
gear:click("RightButton")
settings = ForeverGearSwitcherWindow
assert(not popup:IsShown() and settings.reason.text == reason)
settings.zonesTab.tab:click()
mounted = true
events:fire("OnUpdate", 0.5)
assert(not popup:IsShown() and not equipped and settings.reason.text:find("mounted"))
assert(tooltipReason(gear) == settings.reason.text)
swimming = true
SlashCmdList.FOREVERGEARSWITCHER()
assert(popup:IsShown() and popup.message.text:find("Forest") and popup.message.text:find("swimming"))
dismiss:click()
swimming = false
SlashCmdList.FOREVERGEARSWITCHER()
assert(settings.reason.text:find("mounted"))
swimming = true
events:fire("OnUpdate", 0.5)
assert(settings.reason.text:find("swimming") and tooltipReason(gear) == settings.reason.text)
SlashCmdList.FOREVERGEARSWITCHER()
assert(not popup:IsShown() and not equipped)

SlashCmdList.FOREVERGEARSWITCHER()
swimming = false
events:fire("OnUpdate", 0.5)
assert(not popup:IsShown() and settings.reason.text:find("Travel"))
settings:Hide()
assert(popup:IsShown() and popup.message.text:find("mounted"))
equip:click()
assert(not popup:IsShown() and equipped == 3 and not next(suggestions.autoEquipSets))

mounted, zone, items[1] = false, "Alterac Valley", 17691
events:fire("OnEvent", "ZONE_CHANGED_NEW_AREA")
assert(popup:IsShown() and tooltipReason(gear):find("Stormpike Insignia Rank 1"))
local autoEquip = find("text", "Auto-equip")
mounted = true
autoEquip:click()
assert(equipped == 3 and not next(suggestions.autoEquipSets))
mounted = false
events:fire("OnEvent", "ZONE_CHANGED_NEW_AREA")
autoEquip:click()
assert(not popup:IsShown() and equipped == 1 and suggestions.autoEquipSets.Dunes)
zone = "Elwynn Forest"
events:fire("OnEvent", "ZONE_CHANGED_NEW_AREA")
assert(popup:IsShown() and popup.message.text:find("Forest") and equipped == 1)
gear:click("RightButton")
settings.enabled:click(false)
settings:Hide()
assert(not popup:IsShown() and equipped == 1)

suggestions.enabled, suggestions.mounted = true, "Dunes"
suggestions.suggestChangesByRule.mounted = true
swimming, mounted, equipped = false, true, nil
events = loadAddon(suggestions)
events:fire("OnUpdate", 0.5)
assert(equipped == 1 and suggestions.suggestChanges and suggestions.suggestChangesByRule.mounted)
ForeverGearSwitcherButton:click("RightButton")
settings = ForeverGearSwitcherWindow
order = settings.quickSetsTab
order.tab:click()
order.scroll.hovered = true
drag(order.rows[1], order.rows[3])
assert(order.rows[3].autoEquip.checked and not order.rows[1].autoEquip.checked)
order.rows[3].autoEquip:click(false)
settings:Hide()
equipped = nil
events:fire("OnEvent", "PLAYER_ENTERING_WORLD")
popup = find("text", "Suggested gear change").parent
assert(not equipped and popup:IsShown() and popup.message.text:find("Dunes"))
local useSet = C_EquipmentSet.UseEquipmentSet
C_EquipmentSet.UseEquipmentSet = function() return false end
find("text", "Auto-equip"):click()
C_EquipmentSet.UseEquipmentSet = useSet
assert(not next(suggestions.autoEquipSets) and settings.status.text:find("Could not equip Dunes"))

-- Set notifications may arrive before the client reports the swap as complete.
zone, mounted, equipped, items[1] = "Nowhere", false, nil, 209619
events = loadAddon({ enabled = true })
events:fire("OnEvent", "PLAYER_ENTERING_WORLD")
local attempts = 0
C_EquipmentSet.UseEquipmentSet = function(id)
    attempts = attempts + 1
    assert(id == 1 and attempts == 1, "Repeated battleground equip request")
    events:fire("OnEvent", "EQUIPMENT_SETS_CHANGED")
    return true
end
zone = "Darkspear Islands"
events:fire("OnEvent", "ZONE_CHANGED_NEW_AREA")
local function entryBurst()
    for i = 1, 10 do
        events:fire("OnEvent", "PLAYER_ENTERING_WORLD")
        events:fire("OnEvent", "ZONE_CHANGED_NEW_AREA")
        events:fire("OnEvent", "EQUIPMENT_SETS_CHANGED")
        events:fire("OnEvent", "PLAYER_TALENT_UPDATE")
    end
end
entryBurst()
assert(attempts == 1 and tooltipReason(ForeverGearSwitcherButton):find("Insignia of the Horde"))
C_EquipmentSet.UseEquipmentSet = function()
    attempts = attempts + 1
    return false
end
ForeverGearSwitcherButton:click("RightButton")
find("text", "Retry"):click()
entryBurst()
assert(attempts == 2 and ForeverGearSwitcherWindow.status.text:find("Could not equip Dunes"))
C_EquipmentSet.UseEquipmentSet = useSet
items[1] = nil
events:fire("OnEvent", "EQUIPMENT_SETS_CHANGED")
assert(equipped == 2)

-- The match can stay the same while combat or set availability changes.
equipped, combat = nil, true
events:fire("OnEvent", "PLAYER_REGEN_DISABLED")
entryBurst()
assert(not equipped)
combat = false
events:fire("OnEvent", "PLAYER_REGEN_ENABLED")
assert(equipped == 2)
events = loadAddon({ enabled = true, zone = "PvP", selectedZones = { [zone] = true } })
events:fire("OnEvent", "PLAYER_ENTERING_WORLD")
assert(equipped == 2)
sets[3] = "PvP"
events:fire("OnEvent", "EQUIPMENT_SETS_CHANGED")
assert(equipped == 3)

print("Gear switcher scenarios passed")
