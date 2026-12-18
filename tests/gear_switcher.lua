-- Run from the repository root with lua5.1 tests/gear_switcher.lua.
local frames, choices = {}, {}
local widget = {}
local function noop() end
for method in ([[
    SetFrameStrata SetFrameLevel SetClampedToScreen SetBackdropColor SetBackdropBorderColor
    SetHighlightTexture SetAllPoints SetTextColor SetJustifyH SetWordWrap
    SetColorTexture SetAlpha SetMovable SetUserPlaced SetScrollChild SetVerticalScroll EnableMouse RegisterForDrag
    RegisterForClicks StartMoving StopMovingOrSizing SetAutoFocus SetMaxLetters ClearFocus SetFocus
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
function widget:GetFontString()
    self.fontString = self.fontString or self:CreateTexture()
    return self.fontString
end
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
function widget:SetBackdrop(value) self.backdrop = value end
function widget:SetText(value) self.text = value end
function widget:GetText() return self.text or "" end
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
local cursorX, cursorY = 800, 400
local function drag(row, target, before, marker)
    target.y, cursorY = 450, before and 454 or 446
    row:fire("OnDragStart")
    row:fire("OnUpdate", 0.1)
    assert(marker:IsShown() and marker.point[2] == target)
    assert(marker.point[3] == (before and "TOPRIGHT" or "BOTTOMRIGHT"))
    row:fire("OnDragStop")
    assert(not marker:IsShown())
    target.y, cursorY = nil, 400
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
function GetCursorPosition() return cursorX, cursorY end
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
local function tooltipLines(button)
    button:fire("OnEnter")
    assert(GameTooltip.text:find(version, 1, true))
    button:fire("OnLeave")
    return GameTooltip.lines[1], GameTooltip.lines[2]
end
local function suggestedTooltip(button)
    return select(2, tooltipLines(button))
end
local function checkTab(settings, active)
    for _, page in ipairs({ settings.rulesTab, settings.biomesTab, settings.quickSetsTab }) do
        assert(page.parent == settings and page:IsShown() == (page == active))
        assert(page.tab.selected == (page == active) and page.tab.point[5] == (page == active and -1 or 0))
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

-- 1.2.1 settings migrate to rule columns, biome sets and an imported group.
local db = {
    enabled = true, zone = "Travel", zoneName = "Old Zone",
    forestZones = " Other, Old Zone, ", wastelandZones = "Old Zone, Elwynn Forest",
    buttonX = 15, buttonY = -26, default = "Dunes", suggestChangesByRule = { default = true },
    ruleOrder = { "default", "zone", "swimming", "mounted", "primarySpec", "secondarySpec" },
}
local events = loadAddon(db)
assert(db.biomeOverrides["Old Zone"].custom and db.biomeOverrides.Other.forest)
assert(db.biomeOverrides["Old Zone"].forest and db.biomeOverrides["Old Zone"].wasteland)
assert(db.biomeOverrides["Elwynn Forest"].forest and db.biomeOverrides["Elwynn Forest"].wasteland)
assert(not db.zoneName and not db.forestZones and not db.wastelandZones)
assert(not db.default and db.suggestChangesByRule.default == nil)
assert(table.concat(db.ruleOrder, ",") == "zone,swimming,mounted" and db.schemaVersion == 3)
assert(db.biomeSets.custom == "Travel" and not db.zone and db.zoneEnabled[1] and db.zoneEnabled[2])
assert(not next(db.ruleSets.swimming) and not next(db.ruleSets.fallback))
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
local equippedLine, suggestedLine = tooltipLines(gear)
assert(equippedLine:find("Dunes") and equippedLine:find("The Desert Rose") and
    equippedLine:find("Tanaris (Desert)", 1, true))
assert(suggestedLine:find("Dunes") and suggestedLine:find("already equipped"))
gear:fire("OnDragStart")
gear:fire("OnUpdate", 0.1)
gear:fire("OnDragStop")
assert(gear.point[4] == 83 and gear.point[5] == 0)
gear:click("RightButton")
local settings = ForeverGearSwitcherWindow
checkTab(settings, settings.rulesTab)
assert(settings.equipped.text == equippedLine and settings.suggested.text == suggestedLine)
assert(settings.rows.zone.label.text:find("Specific biomes") and settings.fallbackRow.label.text == "Default gear")
assert(settings.rows.zone.cells[1].text == "Biome sets" and settings.zones.text == "Edit biome sets (1)")
settings.quickSetsTab.tab:click()
checkTab(settings, settings.quickSetsTab)
gear:click("LeftButton")
local quick = find("itemName", "Dunes")
assert(quick.parent.backdrop.edgeFile and quick.parent.backdrop.edgeSize == 1)
for _, frame in ipairs(frames) do assert(frame.itemName ~= "Settings") end
assert(quick.icon.shown and not quick.label.shown)
quick:click()
assert(not quick.parent:IsShown() and not settings.keepSetListOpen.checked)
gear:click("LeftButton")
settings.buttonDisplay:click()
choices["Names only"]()
assert(not quick.icon.shown and quick.label.text == "Dunes")
settings.floatingButton:click(true)
assert(gear:IsShown() and ForeverGearSwitcherFloatingButton:IsShown())
local mapGear = gear
gear = ForeverGearSwitcherFloatingButton
assert(gear.point[2] == UIParent and gear.point[4] == 15 and gear.point[5] == -26)
assert(not gear.border and not gear.normal.mask and not gear.pushed.mask)
mapGear:click("LeftButton")
assert(quick.parent.point[2] == mapGear)
gear:click("LeftButton")
assert(quick.parent:IsShown() and quick.parent.point[2] == gear)
settings.minimapButton:click(false)
assert(not mapGear:IsShown() and gear:IsShown() and quick.parent:IsShown())
equippedLine, suggestedLine = tooltipLines(gear)
assert(equippedLine == settings.equipped.text and suggestedLine == settings.suggested.text)
assert(not gear.resize:IsShown())
gear:click("MiddleButton")
assert(not settings.buttonLocked.checked and not db.buttonLocked and gear.resize:IsShown())
gear.resize:fire("OnDragStart")
cursorX, cursorY = 810, 390
gear.resize:fire("OnUpdate")
assert(db.buttonSize == 56 and gear:GetWidth() == 56 and gear:GetHeight() == 56)
cursorX = 1000
gear.resize:fire("OnUpdate")
assert(db.buttonSize == 96)
cursorX = 700
gear.resize:fire("OnUpdate")
assert(db.buttonSize == 24)
cursorX, cursorY = 810, 390
gear.resize:fire("OnUpdate")
gear.resize:fire("OnDragStop")
cursorX, cursorY = 800, 400
gear:fire("OnDragStart")
gear.x, gear.y = 840, 560
gear:fire("OnDragStop")
assert(db.buttonX == 240 and db.buttonY == 160)
gear:click("MiddleButton")
assert(settings.buttonLocked.checked and db.buttonLocked and not gear.resize:IsShown())
settings.floatingButton:click(false)
assert(not gear:IsShown() and not mapGear:IsShown())
settings.minimapButton:click(true)
assert(mapGear:IsShown() and mapGear.parent == Minimap and mapGear.point[4] == 83)
assert(mapGear.border:IsShown() and mapGear.normal.mask and mapGear.pushed.mask)
settings.floatingButton:click(true)
assert(gear:IsShown() and gear.point[4] == 240 and gear.point[5] == 160)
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
-- A manual choice keeps its own reason while the rules still suggest the matching set.
events:fire("OnUpdate", 0.5)
assert(equipped == 3 and settings.equipped.text:find("Travel") and settings.equipped.text:find("quick list"))
assert(settings.suggested.text:find("Dunes") and settings.suggested.text:find("Tanaris (Desert)", 1, true))
quick:click()
assert(equipped == 1 and quick.parent:IsShown())
gear:click("LeftButton")
assert(not quick.parent:IsShown())

settings.rulesTab.tab:click()
settings.zones:click()
local editor = settings.biomesTab
checkTab(settings, editor)
local function biomeRow(key)
    for _, row in ipairs(editor.biomeRows) do
        if row.key == key then return row end
    end
end
local function zoneRow(name)
    for _, row in ipairs(editor.rows) do
        if row.zone == name and row:IsShown() then return row end
    end
end
assert(editor.selectedBiome == "wasteland" and editor.heading.text == "Wasteland")
assert(biomeRow("wasteland").here:IsShown() and biomeRow("desert").here:IsShown())
assert(not biomeRow("forest").here:IsShown() and biomeRow("custom").set.text == "Travel")
assert(editor.rows[1].check.checked and zoneRow("Tanaris").check.checked and zoneRow("Elwynn Forest").check.checked and not zoneRow("Ashenvale").check.checked)
zoneRow("Tanaris").check:click(false)
biomeRow("desert"):click()
assert(editor.heading.text == "Desert" and editor.setDropdown.text == "None")
zoneRow("Tanaris"):click()
assert(not next(db.biomeOverrides.Tanaris) and ForeverGearSwitcherZoneData.biomeZones.Tanaris.desert)
assert(equipped == 1 and settings.suggested.text:find("No matching set"))
biomeRow("forest"):click()
local tanaris = zoneRow("Tanaris")
assert(not tanaris.check.checked and editor.rows[1].zone ~= "Tanaris")
tanaris.check:click(true)
assert(equipped == 2 and settings.equipped.text:find("Rune of the Guard Captain"))
-- Restoring a biome only resets that biome's memberships.
assert(editor.reset.enabled)
editor.reset:click()
assert(equipped == 2 and not db.biomeOverrides.Tanaris.forest and not db.biomeOverrides.Other)
biomeRow("desert"):click()
editor.reset:click()
assert(equipped == 1 and db.biomeOverrides.Tanaris.desert)
biomeRow("wasteland"):click()
editor.reset:click()
assert(not db.biomeOverrides.Tanaris and not editor.reset.enabled)
biomeRow("desert"):click()
editor.setDropdown:click()
choices["|T2:16:16|t Forest"]()
assert(db.biomeSets.desert == "Forest" and equipped == 2 and biomeRow("desert").set.text == "Forest")
assert(settings.equipped.text:find("Specific biomes: Tanaris (Desert)", 1, true))
gear:click("RightButton")
editor.tab:click()
assert(editor.selectedBiome == "desert" and editor.rows[1].check.checked)
biomeRow("custom"):click()
assert(not editor.reset:IsShown() and editor.setDropdown.text == "Travel")
zoneRow("Tanaris").check:click(true)
assert(equipped == 3 and db.biomeOverrides.Tanaris.custom and db.biomeOverrides["Old Zone"].custom)
assert(settings.equipped.text:find("Travel") and settings.equipped.text:find("Tanaris (Imported locations)", 1, true))
subzone = "Gadgetzan"
events:fire("OnUpdate", 0.5)
assert(settings.status.text == "Equipped: Travel")
subzone = ""
zoneRow("Tanaris").check:click(false)
assert(equipped == 2)
biomeRow("desert"):click()
editor.setDropdown:click()
choices.None()
assert(equipped == 1 and not db.biomeSets.desert)
biomeRow("forest"):click()
zoneRow("Tanaris").check:click(true)
assert(equipped == 1)
local order = settings.quickSetsTab
order.tab:click()
checkTab(settings, order)
order.scroll.hovered = true
drag(order.rows[1], order.rows[3], false, order.dropMarker)
assert(table.concat(db.setOrder, ",") == "Forest,Travel,Dunes" and equipped == 2)
settings.rulesTab.tab:click()
checkTab(settings, settings.rulesTab)
settings.rulesTab.hovered = true
drag(settings.rows.mounted, settings.rows.zone, true, settings.dropMarker)
assert(table.concat(db.ruleOrder, ",") == "mounted,zone,swimming" and settings.rows.mounted.label.text:find("^1%."))
assert(settings.rows.mounted.shared:IsShown() and settings.secondaryHeader:IsShown())
settings.rows.mounted.cells[1]:click()
choices["|T3:16:16|t Travel"]()
assert(db.ruleSets.mounted[1] == "Travel" and not db.ruleSets.mounted[2])
loadAddon(db)
assert(db.biomeOverrides.Tanaris.forest and db.floatingButton and db.buttonDisplay == "BOTH" and db.keepSetListOpen)
assert(db.ruleOrder[1] == "mounted" and db.ruleSets.mounted[1] == "Travel" and db.setOrder[1] == "Forest")
assert(db.biomeSets.custom == "Travel" and db.biomeOverrides["Old Zone"].custom and #db.customBiomes == 1)
assert(db.buttonSize == 56 and ForeverGearSwitcherFloatingButton:GetWidth() == 56 and db.showMinimapButton)
local fresh = {}
loadAddon(fresh)
assert(ForeverGearSwitcherButton.parent == Minimap and not next(fresh.biomeOverrides) and not fresh.keepSetListOpen)
assert(fresh.schemaVersion == 3 and table.concat(fresh.ruleOrder, ",") == "swimming,mounted,zone")
assert(fresh.zoneEnabled[1] and fresh.zoneEnabled[2] and not next(fresh.biomeSets))
assert(not next(fresh.customBiomes) and ForeverGearSwitcherButton:IsShown() and not ForeverGearSwitcherFloatingButton:IsShown())

local specGroup, specCount = 1, 2
C_SpecializationInfo = {
    GetActiveSpecGroup = function() return specGroup end,
    GetNumSpecGroups = function() return specCount end,
}
GetAddOnMetadata, C_AddOns = C_AddOns.GetAddOnMetadata, nil
zone, equipped = "Nowhere", nil
local specs = { enabled = true, primarySpec = "Forest", secondarySpec = "Travel" }
events = loadAddon(specs)
assert(specs.ruleSets.fallback[1] == "Forest" and specs.ruleSets.fallback[2] == "Travel" and not specs.primarySpec)
events:fire("OnUpdate", 0.5)
assert(equipped == 2 and tooltipLines(ForeverGearSwitcherButton):find("Default gear (Primary spec)", 1, true))
specGroup = 2
events:fire("OnEvent", "ACTIVE_TALENT_GROUP_CHANGED", 2, 1)
assert(equipped == 3 and tooltipLines(ForeverGearSwitcherButton):find("Default gear (Secondary spec)", 1, true))
specGroup = 1
events:fire("OnEvent", "ACTIVE_TALENT_GROUP_CHANGED", 1, 2)
assert(equipped == 2)
ForeverGearSwitcherButton:click("RightButton")
settings = ForeverGearSwitcherWindow
local swim = settings.rows.swimming
assert(not swim.cells[2] and not swim.copy and swim.shared:IsShown() and settings.secondaryHeader:IsShown())
assert(settings.fallbackRow.cells[1].text == "Forest" and settings.fallbackRow.cells[2].text == "Travel")
swim.cells[1]:click()
choices["|T1:16:16|t Dunes"]()
assert(specs.ruleSets.swimming[1] == "Dunes" and not specs.ruleSets.swimming[2])
swimming, specGroup = true, 2
events:fire("OnEvent", "ACTIVE_TALENT_GROUP_CHANGED")
assert(equipped == 1 and not settings.equipped.text:find("Secondary spec"))
specGroup = 1
events:fire("OnEvent", "ACTIVE_TALENT_GROUP_CHANGED")
assert(equipped == 1)
swimming = false
events:fire("OnUpdate", 0.5)
settings.rows.zone.cells[2]:click()
choices.Off()
assert(specs.zoneEnabled[2] == false and settings.rows.zone.cells[2].text == "Off")
settings.rows.zone.copy:click()
assert(specs.zoneEnabled[2] == true and settings.rows.zone.cells[2].text == "Biome sets")
-- Without dual specialization, only the primary column is shown.
specCount = 1
events:fire("OnEvent", "PLAYER_TALENT_UPDATE")
assert(swim.cells[1]:IsShown() and not swim.shared:IsShown())
assert(not settings.fallbackRow.cells[2]:IsShown() and not settings.secondaryHeader:IsShown())
assert(settings.equipped.text:find("Default gear") and not settings.equipped.text:find("Primary spec"))
settings:Hide()

-- Zone rules retain their old availability; activity sets now apply to both specs.
specCount = 2
local legacy = {
    enabled = true, swimming = "Forest", mounted = "Travel", zone = "Travel",
    primarySpec = "Forest", secondarySpec = "Dunes",
    ruleOrder = { "swimming", "secondarySpec", "mounted", "zone", "primarySpec" },
    suggestChangesByRule = { primarySpec = false, secondarySpec = true, mounted = true, zone = "bad" },
}
events = loadAddon(legacy)
assert(legacy.ruleSets.swimming[1] == "Forest" and legacy.ruleSets.swimming[2] == nil)
assert(legacy.ruleSets.mounted[1] == "Travel" and legacy.ruleSets.mounted[2] == nil)
assert(legacy.zoneEnabled[1] == true and legacy.zoneEnabled[2] == false)
assert(legacy.ruleSets.fallback[1] == "Forest" and legacy.ruleSets.fallback[2] == "Dunes")
assert(legacy.biomeSets.custom == "Travel" and table.concat(legacy.ruleOrder, ",") == "swimming,mounted,zone")
assert(legacy.suggestChangesByRule.fallback == false and legacy.suggestChangesByRule.mounted == true)
assert(legacy.suggestChangesByRule.zone == nil and legacy.suggestChangesByRule.primarySpec == nil)
assert(not legacy.swimming and not legacy.mounted and not legacy.zone and not legacy.primarySpec)
specGroup, mounted, equipped = 2, true, nil
events:fire("OnUpdate", 0.5)
local legacyPopup = find("text", "Suggested gear change").parent
assert(not equipped and legacyPopup:IsShown() and legacyPopup.message.text == "Equip Travel while mounted?")
specGroup = 1
events:fire("OnUpdate", 0.5)
assert(not equipped and legacyPopup:IsShown() and legacyPopup.message.text == "Equip Travel while mounted?")
find("text", "Dismiss"):click()
specGroup, mounted = 1, false
legacy.ruleSets.mounted[2] = "Dunes"
loadAddon(legacy)
assert(legacy.ruleSets.mounted[2] == nil and legacy.zoneEnabled[2] == false)
specCount = 1

local previous = {
    schemaVersion = 2, floatingButton = true, selectedZones = { ["Alterac Valley"] = true },
    biomeOverrides = { ["Alterac Valley"] = { snowy = true } }, biomeSets = { custom = "Forest" },
    ruleSets = { swimming = { "Forest", "Dunes" }, mounted = { [2] = "Travel" } },
}
loadAddon(previous)
assert(previous.ruleSets.swimming[1] == "Forest" and not previous.ruleSets.swimming[2])
assert(previous.ruleSets.mounted[1] == "Travel" and not previous.ruleSets.mounted[2])
assert(previous.biomeSets.custom == "Forest" and previous.biomeOverrides["Alterac Valley"].custom)
assert(previous.biomeOverrides["Alterac Valley"].battlegrounds and previous.biomeOverrides["Alterac Valley"].alteracValley)
assert(not ForeverGearSwitcherButton:IsShown() and ForeverGearSwitcherFloatingButton:IsShown())

zone, equipped = "Tanaris", nil
local suggestions = { enabled = true, suggestChanges = true, mounted = "Travel", swimming = "Forest" }
events = loadAddon(suggestions)
events:fire("OnUpdate", 0.5)
local popup = find("text", "Suggested gear change").parent
local dismiss, equip = find("text", "Dismiss"), find("text", "Equip")
assert(popup:IsShown() and dismiss.point[1] == "BOTTOMLEFT" and equip.point[1] == "BOTTOMRIGHT")
assert(popup.hint.text:find("Tanaris"))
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
assert(not popup:IsShown() and settings.suggested.text:find("Dunes") and settings.suggested.text:find("The Desert Rose"))
assert(settings.status.text == "")
assert(settings.equipped.text:find("none of your saved sets"))
settings.biomesTab.tab:click()
mounted = true
events:fire("OnUpdate", 0.5)
assert(not popup:IsShown() and not equipped and settings.suggested.text:find("Mounted"))
assert(suggestedTooltip(gear) == settings.suggested.text)
swimming = true
SlashCmdList.FOREVERGEARSWITCHER()
assert(popup:IsShown() and popup.message.text:find("Forest") and popup.message.text:find("swimming"))
combat = true
events:fire("OnEvent", "PLAYER_REGEN_DISABLED")
assert(not popup:IsShown())
combat = false
events:fire("OnEvent", "PLAYER_REGEN_ENABLED")
assert(popup:IsShown() and popup.message.text:find("swimming"))
dismiss:click()
combat = true
events:fire("OnEvent", "PLAYER_REGEN_DISABLED")
combat = false
events:fire("OnEvent", "PLAYER_REGEN_ENABLED")
assert(not popup:IsShown() and not equipped and suggestedTooltip(gear):find("dismissed while in Tanaris"))
swimming = false
SlashCmdList.FOREVERGEARSWITCHER()
assert(settings.suggested.text:find("Mounted"))
swimming = true
events:fire("OnUpdate", 0.5)
assert(settings.suggested.text:find("Swimming") and suggestedTooltip(gear) == settings.suggested.text)
SlashCmdList.FOREVERGEARSWITCHER()
assert(not popup:IsShown() and not equipped)

SlashCmdList.FOREVERGEARSWITCHER()
swimming = false
events:fire("OnUpdate", 0.5)
assert(not popup:IsShown() and settings.suggested.text:find("Travel"))
settings:Hide()
assert(popup:IsShown() and popup.message.text:find("mounted"))
equip:click()
assert(not popup:IsShown() and equipped == 3 and not next(suggestions.autoEquipSets))

mounted, zone, items[1] = false, "Alterac Valley", 17691
events:fire("OnEvent", "ZONE_CHANGED_NEW_AREA")
equippedLine, suggestedLine = tooltipLines(gear)
assert(popup:IsShown() and suggestedLine:find("Stormpike Insignia Rank 1") and equippedLine:find("Travel|r - Mounted", 1, true))
local autoEquip = find("text", "Auto-equip")
mounted = true
autoEquip:click()
assert(equipped == 3 and not next(suggestions.autoEquipSets))
mounted = false
events:fire("OnEvent", "ZONE_CHANGED_NEW_AREA")
autoEquip:click()
assert(not popup:IsShown() and equipped == 1 and suggestions.suggestChangesByRule.zone == false)
assert(not next(suggestions.autoEquipSets))
zone = "Elwynn Forest"
events:fire("OnEvent", "ZONE_CHANGED_NEW_AREA")
assert(not popup:IsShown() and equipped == 2)
gear:click("RightButton")
assert(settings.rows.zone.mode.text == "Override: auto-equip" and settings.rows.mounted.mode.text == "Global behavior")
settings.rows.zone.mode:click()
choices["Override: suggest"]()
assert(settings.rows.zone.mode.text == "Override: suggest")
settings.rows.zone.mode:click()
choices["Global behavior"]()
assert(settings.rows.zone.mode.text == "Global behavior" and suggestions.suggestChangesByRule.zone == nil)
settings.enabled:click(false)
settings:Hide()
assert(not popup:IsShown() and equipped == 2)

suggestions.enabled, suggestions.ruleSets.mounted = true, { "Dunes" }
suggestions.suggestChangesByRule.mounted = true
suggestions.autoEquipSets.Dunes = true -- Existing per-set exceptions remain independent of rule overrides.
swimming, mounted, equipped = false, true, nil
events = loadAddon(suggestions)
events:fire("OnUpdate", 0.5)
assert(equipped == 1 and suggestions.suggestChanges and suggestions.suggestChangesByRule.mounted)
ForeverGearSwitcherButton:click("RightButton")
settings = ForeverGearSwitcherWindow
order = settings.quickSetsTab
order.tab:click()
order.scroll.hovered = true
drag(order.rows[1], order.rows[3], false, order.dropMarker)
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
assert(not next(suggestions.autoEquipSets) and suggestions.suggestChangesByRule.mounted == true
    and settings.status.text:find("Could not equip Dunes"))

-- Dismissing a suggestion lasts until the player leaves the main zone, without hiding other rules.
zone, subzone, mounted, swimming, equipped, items[1] = "Tanaris", "", false, false, nil, 274648
events = loadAddon({ enabled = true, suggestChanges = true, mounted = "Travel" })
events:fire("OnUpdate", 0.5)
popup = find("text", "Suggested gear change").parent
dismiss = find("text", "Dismiss")
assert(popup:IsShown() and popup.message.text:find("Dunes") and popup.hint.text:find("Tanaris"))
dismiss:click()
mounted = true
events:fire("OnUpdate", 0.5)
assert(popup:IsShown() and popup.message.text:find("mounted"))
dismiss:click()
mounted = false
events:fire("OnUpdate", 0.5)
gear = ForeverGearSwitcherButton
assert(not popup:IsShown() and not equipped and suggestedTooltip(gear):find("dismissed while in Tanaris"))
subzone = "Gadgetzan"
events:fire("OnUpdate", 0.5)
assert(popup:IsShown() and popup.message.text:find("Travel"))
dismiss:click()
subzone = ""
events:fire("OnUpdate", 0.5)
subzone = "Gadgetzan"
events:fire("OnUpdate", 0.5)
assert(not popup:IsShown())
subzone, zone = "", "Elwynn Forest"
events:fire("OnEvent", "ZONE_CHANGED_NEW_AREA")
assert(popup:IsShown() and popup.message.text:find("Forest"))
dismiss:click()
zone = "Tanaris"
events:fire("OnEvent", "ZONE_CHANGED_NEW_AREA")
assert(popup:IsShown() and popup.message.text:find("Dunes"))
dismiss:click()
gear:click("RightButton")
settings = ForeverGearSwitcherWindow
assert(settings.suggested.text:find("dismissed while in Tanaris"))
find("text", "Retry"):click()
assert(not settings.suggested.text:find("dismissed"))
settings:Hide()
assert(popup:IsShown() and popup.message.text:find("Dunes"))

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
assert(attempts == 1 and suggestedTooltip(ForeverGearSwitcherButton):find("Insignia of the Horde"))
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

-- A dedicated group takes precedence over the generic battleground group, even in a subzone.
local groups = { schemaVersion = 3, enabled = true, biomeSets = {
    alteracValley = "Dunes", battlegrounds = "Forest", plaguelands = "PvP",
} }
zone, subzone, equipped = "Alterac Valley", "Frostwolf Keep", nil
events = loadAddon(groups)
events:fire("OnEvent", "PLAYER_ENTERING_WORLD")
assert(equipped == 1)
zone, subzone = "Arathi Basin", ""
events:fire("OnEvent", "ZONE_CHANGED_NEW_AREA")
assert(equipped == 2)
for _, location in ipairs({ "Eastern Plaguelands", "Western Plaguelands", "Scholomance", "Stratholme", "Naxxramas" }) do
    zone, equipped = location, nil
    events:fire("OnEvent", "ZONE_CHANGED_NEW_AREA")
    assert(equipped == 3)
end
zone, subzone = "Tanaris", "A Newly Visited Subzone"
events:fire("OnEvent", "ZONE_CHANGED_NEW_AREA")
ForeverGearSwitcherButton:click("RightButton")
settings = ForeverGearSwitcherWindow
editor = settings.biomesTab
editor.tab:click()
find("text", "New location group"):click()
local nameInput = find("text", "")
assert(nameInput.scripts.OnEnterPressed)
nameInput:SetText("  My route  ")
nameInput:fire("OnEnterPressed")
local customKey = groups.customBiomes[1].key
assert(editor.selectedBiome == customKey and editor.heading.text == "My route" and not biomeRow("custom"))
editor.search:SetText("aLtErAc")
editor.search:fire("OnTextChanged")
assert(zoneRow("Alterac Valley").kind.text == "Zone" and not zoneRow("Gadgetzan"))
editor.search:SetText("visited")
editor.search:fire("OnTextChanged")
assert(zoneRow(subzone).kind.text == "Subzone" and not zoneRow("Alterac Valley"))
zoneRow(subzone):click()
editor.setDropdown:click()
choices["|T2:16:16|t Forest"]()
assert(groups.biomeSets[customKey] == "Forest" and equipped == 2)
editor.search:SetText("[not a Lua pattern")
editor.search:fire("OnTextChanged")
assert(editor.empty:IsShown() and not zoneRow(subzone))
zone, subzone, equipped = "Tanaris", "", nil
events:fire("OnEvent", "ZONE_CHANGED_NEW_AREA")
assert(not equipped)
subzone = "A Newly Visited Subzone"
events = loadAddon(groups)
events:fire("OnEvent", "PLAYER_ENTERING_WORLD")
assert(equipped == 2 and groups.customBiomes[1].label == "My route")

print("Gear switcher scenarios passed")
