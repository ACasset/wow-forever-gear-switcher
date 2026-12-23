-- Run from the repository root with lua5.1 tests/gear_switcher.lua.
local frames, choices = {}, {}
local widget = {}
local function noop() end
for method in ([[
    SetFrameStrata SetFrameLevel SetClampedToScreen SetBackdropColor SetBackdropBorderColor
    SetHighlightTexture SetAllPoints SetTextColor SetJustifyH SetVertexColor SetBlendMode SetRotation
    SetColorTexture SetAlpha SetMovable SetUserPlaced SetScrollChild EnableMouse EnableMouseWheel RegisterForDrag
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
function widget:CreateTexture(_, layer)
    local texture = CreateFrame("Texture", nil, self)
    texture.layer = layer
    return texture
end
widget.CreateFontString = widget.CreateTexture
widget.CreateMaskTexture = widget.CreateTexture
widget.GetHighlightTexture = widget.CreateTexture
function widget:SetNormalTexture(path) self.normal = self:CreateTexture(); self.normal:SetTexture(path) end
function widget:SetPushedTexture(path) self.pushed = self:CreateTexture(); self.pushed:SetTexture(path) end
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
function widget:SetVerticalScroll(value) self.verticalScroll = value end
function widget:GetVerticalScroll() return self.verticalScroll or 0 end
function widget:SetHorizontalScroll(value) self.horizontalScroll = value end
function widget:GetHorizontalScroll() return self.horizontalScroll or 0 end
function widget:SetTexture(value) self.texture = value end
function widget:SetBackdrop(value) self.backdrop = value end
function widget:SetText(value) self.text = value end
function widget:SetWordWrap(value) self.wordWrap = value end
function widget:GetStringHeight()
    if not self.text or self.text == "" then return 0 end
    local lines = 0
    for line in (self.text .. "\n"):gmatch("(.-)\n") do
        lines = lines + math.max(1, math.ceil(#line / ((self.w or 600) / 6)))
    end
    return 12 * lines
end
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
    if self.enabled == false then return end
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
            CreateButton = function(_, name, select) choices[name] = select end,
            CreateRadio = function(_, name, _, select) choices[name] = select end,
        })
    end,
}
local zone, subzone, equipped, combat = "Tanaris", "", nil, false
local swimming, mounted = false, false
local creature, creatureID
local shift, control = false, false
function UnitCreatureType(unit)
    assert(unit == "target")
    return creature, creatureID
end
function IsShiftKeyDown() return shift end
function IsControlKeyDown() return control end
function GetTime() return 1 end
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
    for _, page in ipairs(settings.pages) do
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
assert(table.concat(db.ruleOrder, ",") == "zone,biome,swimming,mounted,target" and db.schemaVersion == 7)
assert(db.biomeSets.custom[1] == "Travel" and not db.zone and db.zoneEnabled[1] and db.zoneEnabled[2])
assert(not next(db.ruleSets.swimming) and not next(db.ruleSets.fallback))
local gear = ForeverGearSwitcherButton
equipped = 2
events:fire("OnUpdate", 0.5)
assert(equipped == 2 and suggestedTooltip(gear):find("No matching set"),
    "An item in an unassigned set must not trigger a biome switch")
db.biomeSets.desert, db.biomeSets.city, db.biomeSets.forest = { "Dunes" }, { "Travel" }, { "Forest" }
events:fire("OnUpdate", 0.5)
assert(equipped == 1)
subzone = "Gadgetzan"
events:fire("OnUpdate", 0.5)
assert(equipped == 3)
subzone = ""
events:fire("OnUpdate", 0.5)
assert(equipped == 1)

assert(gear.point[2] == Minimap and gear.border:IsShown() and gear.normal.mask and gear.pushed.mask)
local equippedLine, suggestedLine = tooltipLines(gear)
assert(equippedLine:find("Dunes") and equippedLine:find("Biomes:") and
    equippedLine:find("Tanaris (Desert)", 1, true))
assert(suggestedLine:find("Dunes") and suggestedLine:find("already equipped"))
gear:fire("OnDragStart")
gear:fire("OnUpdate", 0.1)
gear:fire("OnDragStop")
assert(gear.point[4] == 83 and gear.point[5] == 0)
gear:click("RightButton")
local settings = ForeverGearSwitcherWindow
checkTab(settings, settings.rulesTab)
assert(not settings.title and not settings.equipped and not settings.suggested)
assert(settings.rows.zone.label.text:find("Zones") and settings.rows.biome.label.text:find("Biomes"))
assert(settings.rows.zone.link and settings.rows.biome.link and settings.rows.target.link)
assert(not settings.rows.zone.cells[1] and settings.fallbackRow.label.text == "Default gear")
assert(not settings.assignments)
settings.buttonsTab.tab:click()
checkTab(settings, settings.buttonsTab)
gear:click("LeftButton")
local quick = find("itemName", "Dunes")
assert(quick.parent.backdrop.edgeFile and quick.parent.backdrop.edgeSize == 1)
for _, frame in ipairs(frames) do assert(frame.itemName ~= "Settings") end
assert(quick.icon.shown and not quick.label.shown)
quick:click()
assert(not quick.parent:IsShown() and settings.minimapMenu.keepOpen.text == "Close list")
gear:click("LeftButton")
settings.minimapMenu.display:click()
choices["Names only"]()
assert(not quick.icon.shown and quick.label.text == "Dunes")
settings.minimapMenu.anchor.LEFT:click()
settings.minimapMenu.direction.LEFT:click()
assert(quick.parent.point[1] == "RIGHT" and quick.parent.point[3] == "LEFT")
settings.floatingButton:click(true)
assert(gear:IsShown() and ForeverGearSwitcherFloatingButton:IsShown())
local mapGear = gear
gear = ForeverGearSwitcherFloatingButton
assert(gear.point[2] == UIParent and gear.point[4] == 15 and gear.point[5] == -26)
assert(not gear.border and not gear.normal.mask and not gear.pushed.mask)
assert(gear.normal.texture ~= mapGear.normal.texture and gear.pushed.texture == gear.normal.texture)
mapGear:click("LeftButton")
assert(quick.parent.point[2] == mapGear)
gear:click("LeftButton")
assert(quick.parent:IsShown() and quick.parent.point[2] == gear)
assert(quick.parent.point[1] == "TOP" and quick.icon.shown and not quick.label.shown)
settings.minimapButton:click(false)
assert(not mapGear:IsShown() and gear:IsShown() and quick.parent:IsShown())
assert(tooltipLines(gear) == equippedLine and suggestedTooltip(gear) == suggestedLine)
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
settings.floatingMenu.display:click()
choices["Icons and names"]()
settings.floatingMenu.anchor.UP:click()
settings.floatingMenu.direction.UP:click()
gear:click("LeftButton")
assert(quick.parent.point[1] == "BOTTOM" and quick.icon.shown and quick.label.shown and quick.label.text == "Dunes")
combat = true
find("itemName", "Travel"):click()
assert(equipped == 1 and not quick.parent:IsShown())
combat = false
settings.floatingMenu.keepOpen:click()
choices["Keep list open"]()
gear:click("LeftButton")
find("itemName", "Travel"):click()
assert(equipped == 3 and quick.parent:IsShown())
-- A manual choice keeps its own reason while the rules still suggest the matching set.
events:fire("OnUpdate", 0.5)
equippedLine, suggestedLine = tooltipLines(gear)
assert(equipped == 3 and equippedLine:find("Travel") and equippedLine:find("quick list"))
assert(suggestedLine:find("Dunes") and suggestedLine:find("Tanaris (Desert)", 1, true))
quick:click()
assert(equipped == 1 and quick.parent:IsShown())
gear:click("LeftButton")
assert(not quick.parent:IsShown())
mapGear:click("LeftButton")
assert(quick.parent.point[1] == "RIGHT" and not quick.icon.shown and quick.label.shown)
quick:click()
assert(not quick.parent:IsShown())

settings.rulesTab.tab:click()
settings.assignmentsTab.tab:click()
local assignments = settings.assignmentsTab
local editor = assignments.biomes
checkTab(settings, assignments)
checkTab(assignments, editor)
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
assert(editor.selectedBiome == "desert" and editor.heading.text == "Desert")
assert(biomeRow("wasteland").here:IsShown() and biomeRow("desert").here:IsShown())
assert(not biomeRow("forest").here:IsShown() and not biomeRow("custom"))
biomeRow("wasteland"):click()
assert(editor.rows[1].check.checked and zoneRow("Tanaris").check.checked and zoneRow("Elwynn Forest").check.checked and not zoneRow("Ashenvale").check.checked)
zoneRow("Tanaris").check:click(false)
biomeRow("desert"):click()
assert(editor.heading.text == "Desert" and editor.setDropdowns[1].text == "Dunes")
zoneRow("Tanaris"):click()
assert(not next(db.biomeOverrides.Tanaris) and ForeverGearSwitcherZoneData.biomeZones.Tanaris.desert)
assert(equipped == 1 and suggestedTooltip(gear):find("No matching set"))
biomeRow("forest"):click()
local tanaris = zoneRow("Tanaris")
assert(not tanaris.check.checked and editor.rows[1].zone ~= "Tanaris")
tanaris.check:click(true)
assert(equipped == 2 and tooltipLines(gear):find("Biomes: Tanaris (Forest and Grassland)", 1, true))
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
editor.setDropdowns[1]:click()
choices["|T2:16:16|t Forest"]()
assert(db.biomeSets.desert[1] == "Forest" and equipped == 2 and biomeRow("desert").set.text == "Forest")
assert(tooltipLines(gear):find("Biomes: Tanaris (Desert)", 1, true))
gear:click("RightButton")
assignments.tab:click()
assert(editor.selectedBiome == "desert" and editor.rows[1].check.checked)
editor = assignments.zones
editor.tab:click()
checkTab(assignments, editor)
assert(not biomeRow("desert") and biomeRow("custom").set.text == "Travel")
biomeRow("custom"):click()
assert(not editor.reset:IsShown() and editor.setDropdowns[1].text == "Travel")
zoneRow("Tanaris").check:click(true)
assert(equipped == 3 and db.biomeOverrides.Tanaris.custom and db.biomeOverrides["Old Zone"].custom)
equippedLine = tooltipLines(gear)
assert(equippedLine:find("Travel") and equippedLine:find("Zones: Tanaris (Imported locations)", 1, true))
settings.rulesTab.tab:click()
settings.rulesTab.hovered = true
drag(settings.rows.biome, settings.rows.zone, true, settings.dropMarker)
assert(equipped == 2)
drag(settings.rows.zone, settings.rows.biome, true, settings.dropMarker)
assert(equipped == 3)
assignments.tab:click()
subzone = "Gadgetzan"
events:fire("OnUpdate", 0.5)
assert(settings.status.text == "Equipped: Travel")
subzone = ""
zoneRow("Tanaris").check:click(false)
assert(equipped == 2)
editor = assignments.biomes
editor.tab:click()
biomeRow("desert"):click()
editor.setDropdowns[1]:click()
choices.None()
assert(equipped == 2 and not db.biomeSets.desert and suggestedTooltip(gear):find("No matching set"))
biomeRow("forest"):click()
zoneRow("Tanaris").check:click(true)
assert(equipped == 2)
local order = settings.setsTab
order.tab:click()
checkTab(settings, order)
order.scroll.hovered = true
drag(order.rows[1], order.rows[3], false, order.dropMarker)
assert(table.concat(db.setOrder, ",") == "Forest,Travel,Dunes" and equipped == 2)
settings.rulesTab.tab:click()
checkTab(settings, settings.rulesTab)
settings.rulesTab.hovered = true
drag(settings.rows.mounted, settings.rows.zone, true, settings.dropMarker)
assert(table.concat(db.ruleOrder, ",") == "mounted,zone,biome,swimming,target" and settings.rows.mounted.label.text:find("^1%."))
assert(settings.rows.mounted.shared:IsShown() and settings.secondaryHeader:IsShown())
settings.rows.mounted.cells[1]:click()
choices["|T3:16:16|t Travel"]()
assert(db.ruleSets.mounted[1] == "Travel" and not db.ruleSets.mounted[2])
loadAddon(db)
assert(db.biomeOverrides.Tanaris.forest and db.floatingButton)
assert(db.floatingMenu.display == "BOTH" and db.floatingMenu.direction == "UP" and db.floatingMenu.keepOpen)
assert(db.minimapMenu.display == "NAMES" and db.minimapMenu.direction == "LEFT" and not db.minimapMenu.keepOpen)
assert(db.ruleOrder[1] == "mounted" and db.ruleSets.mounted[1] == "Travel" and db.setOrder[1] == "Forest")
assert(db.biomeSets.custom[1] == "Travel" and db.biomeOverrides["Old Zone"].custom and #db.customBiomes == 1)
assert(db.buttonSize == 56 and ForeverGearSwitcherFloatingButton:GetWidth() == 56 and db.showMinimapButton)
local fresh = {}
loadAddon(fresh)
assert(ForeverGearSwitcherButton.parent == Minimap and not next(fresh.biomeOverrides) and not fresh.minimapMenu.keepOpen)
assert(fresh.schemaVersion == 7 and table.concat(fresh.ruleOrder, ",") == "swimming,mounted,zone,biome,target")
assert(fresh.minimapMenu.layout == "ROW" and fresh.floatingMenu.layout == "ROW")
assert(fresh.zoneEnabled[1] and fresh.biomeEnabled[2] and fresh.targetEnabled[1] and not next(fresh.biomeSets))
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
assert(equipped == 1 and not tooltipLines(ForeverGearSwitcherButton):find("Secondary spec"))
specGroup = 1
events:fire("OnEvent", "ACTIVE_TALENT_GROUP_CHANGED")
assert(equipped == 1)
swimming = false
events:fire("OnUpdate", 0.5)
settings.rows.zone.link:click()
assert(settings.activePage == settings.assignmentsTab and settings.assignmentsTab.activePage == settings.assignmentsTab.zones)
settings.rulesTab.tab:click()
settings.rows.zone.specToggles[2]:click()
assert(specs.zoneEnabled[2] == false and specs.biomeEnabled[2])
settings.rows.zone.specToggles[2]:click()
assert(specs.zoneEnabled[2] == true)
-- Without dual specialization, only the primary column is shown.
specCount = 1
events:fire("OnEvent", "PLAYER_TALENT_UPDATE")
assert(swim.cells[1]:IsShown() and not swim.shared:IsShown())
assert(not settings.fallbackRow.cells[2]:IsShown() and not settings.secondaryHeader:IsShown())
equippedLine = tooltipLines(ForeverGearSwitcherButton)
assert(equippedLine:find("Default gear") and not equippedLine:find("Primary spec"))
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
assert(legacy.biomeEnabled[1] == true and legacy.biomeEnabled[2] == false)
assert(legacy.ruleSets.fallback[1] == "Forest" and legacy.ruleSets.fallback[2] == "Dunes")
assert(legacy.biomeSets.custom[1] == "Travel" and table.concat(legacy.ruleOrder, ",") == "swimming,mounted,zone,biome,target")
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
assert(previous.biomeSets.custom[1] == "Forest" and previous.biomeOverrides["Alterac Valley"].custom)
assert(previous.biomeOverrides["Alterac Valley"].battlegrounds and previous.biomeOverrides["Alterac Valley"].alteracValley)
assert(not ForeverGearSwitcherButton:IsShown() and ForeverGearSwitcherFloatingButton:IsShown())

-- Splitting a 1.4 profile preserves both spec choices, an explicit false mode, and edited groups.
local split = {
    schemaVersion = 3, ruleOrder = { "swimming", "zone", "mounted" }, zoneEnabled = { false, true },
    suggestChangesByRule = { zone = false }, biomeOverrides = { ["Alterac Valley"] = { forest = true } },
    buttonDirection = "RIGHT", buttonDisplay = "BOTH", keepSetListOpen = true,
}
loadAddon(split)
assert(table.concat(split.ruleOrder, ",") == "swimming,zone,biome,mounted,target")
assert(not split.biomeEnabled[1] and split.biomeEnabled[2] and not split.targetEnabled[1])
assert(split.suggestChangesByRule.zone == false and split.suggestChangesByRule.biome == false)
assert(not split.biomeOverrides["Alterac Valley"].battlegrounds)
for _, menu in ipairs({ split.minimapMenu, split.floatingMenu }) do
    assert(menu.direction == "RIGHT" and menu.display == "BOTH" and menu.keepOpen)
end
split.biomeEnabled[1], split.floatingMenu.direction = true, "UP"
loadAddon(split)
assert(not split.zoneEnabled[1] and split.biomeEnabled[1])
assert(split.minimapMenu.direction == "RIGHT" and split.floatingMenu.direction == "UP")

zone, equipped = "Tanaris", nil
local suggestions = {
    schemaVersion = 7, enabled = true, suggestChanges = true,
    ruleSets = { mounted = { "Travel" }, swimming = { "Forest" } },
    biomeSets = { desert = { "Dunes" }, forest = { "Forest" } },
}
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
mounted, suggestions.biomeSets.desert = false, nil
events:fire("OnUpdate", 0.5)
gear = ForeverGearSwitcherButton
assert(not popup:IsShown() and suggestedTooltip(gear):find("No matching set"),
    "An item in an unassigned set must not trigger a biome suggestion")
gear:click("RightButton")
settings = ForeverGearSwitcherWindow
equippedLine, suggestedLine = tooltipLines(gear)
assert(not popup:IsShown() and suggestedLine:find("No matching set"))
assert(settings.status.text:find("No matching set"))
assert(equippedLine:find("none of your saved sets"))
settings.assignmentsTab.tab:click()
mounted = true
events:fire("OnUpdate", 0.5)
assert(not popup:IsShown() and not equipped and suggestedTooltip(gear):find("Mounted"))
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
assert(popup:IsShown() and popup.message.text:find("mounted"))
combat = true
events:fire("OnEvent", "PLAYER_REGEN_DISABLED")
combat = false
events:fire("OnEvent", "PLAYER_REGEN_ENABLED")
assert(popup:IsShown() and not equipped and suggestedTooltip(gear):find("Mounted"))
swimming = false
SlashCmdList.FOREVERGEARSWITCHER()
assert(suggestedTooltip(gear):find("Mounted"))
swimming = true
events:fire("OnUpdate", 0.5)
assert(suggestedTooltip(gear):find("Mounted"))
SlashCmdList.FOREVERGEARSWITCHER()
assert(popup:IsShown() and popup.message.text:find("mounted") and not equipped)

SlashCmdList.FOREVERGEARSWITCHER()
swimming = false
events:fire("OnUpdate", 0.5)
assert(not popup:IsShown() and suggestedTooltip(gear):find("Travel"))
settings:Hide()
assert(popup:IsShown() and popup.message.text:find("mounted"))
equip:click()
assert(not popup:IsShown() and equipped == 3 and not next(suggestions.autoEquipSets))

mounted, zone, items[1] = false, "Alterac Valley", 17691
suggestions.biomeEnabled[1] = false
events:fire("OnEvent", "ZONE_CHANGED_NEW_AREA")
assert(not popup:IsShown() and equipped == 3)
suggestions.biomeSets.alteracValley = { "Dunes" }
events:fire("OnEvent", "ZONE_CHANGED_NEW_AREA")
equippedLine, suggestedLine = tooltipLines(gear)
assert(popup:IsShown() and suggestedLine:find("Zones: Alterac Valley") and equippedLine:find("Travel|r - Mounted", 1, true))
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
suggestions.biomeEnabled[1] = true
events:fire("OnEvent", "ZONE_CHANGED_NEW_AREA")
assert(popup:IsShown() and popup.message.text:find("Forest") and equipped == 1)
equip:click()
assert(not popup:IsShown() and equipped == 2)
gear:click("RightButton")
assert(settings.rows.zone.mode.text == "Override: auto-equip" and settings.rows.biome.mode.text == "Global behavior")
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
order = settings.setsTab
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
zone, subzone, mounted, swimming, equipped = "Tanaris", "", false, false, nil
events = loadAddon({
    schemaVersion = 7, enabled = true, suggestChanges = true, ruleSets = { mounted = { "Travel" } },
    biomeSets = { desert = { "Dunes" }, city = { "Travel" }, forest = { "Forest" } },
})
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
assert(suggestedTooltip(gear):find("dismissed while in Tanaris"))
find("text", "Retry"):click()
assert(not suggestedTooltip(gear):find("dismissed"))
settings:Hide()
assert(popup:IsShown() and popup.message.text:find("Dunes"))

-- After dismissing an assigned biome set, dismounting can suggest or equip the default.
local riding = {
    schemaVersion = 3, enabled = true, suggestChanges = true, suggestChangesByRule = { mounted = false },
    biomeSets = { desert = "Dunes" }, ruleSets = { mounted = { "Travel" }, fallback = { "Forest" } },
}
events = loadAddon(riding)
events:fire("OnUpdate", 0.5)
popup = find("text", "Suggested gear change").parent
assert(popup.message.text:find("Tanaris (Desert)", 1, true))
find("text", "Dismiss"):click()
assert(popup:IsShown() and popup.message.text:find("default gear"))
mounted = true
events:fire("OnUpdate", 0.5)
assert(equipped == 3 and not popup:IsShown())
mounted = false
events:fire("OnUpdate", 0.5)
assert(popup:IsShown() and popup.message.text:find("Forest") and equipped == 3)
find("text", "Auto-equip"):click()
mounted = true
events:fire("OnUpdate", 0.5)
assert(equipped == 3)
mounted = false
events:fire("OnUpdate", 0.5)
assert(equipped == 2 and not popup:IsShown())

-- Both floating methods share the popup's actions and visibility rules.
zone, equipped, mounted = "Nowhere", nil, true
local prompts = { schemaVersion = 4, enabled = true, suggestChanges = true, floatingButton = true,
    ruleSets = { mounted = { "Travel" }, fallback = { "Forest" } } }
events = loadAddon(prompts)
events:fire("OnUpdate", 0.5)
popup = find("text", "Suggested gear change").parent
zone = "New zone"
find("text", "Dismiss"):click()
assert(popup:IsShown() and popup.hint.text:find("New zone"))
gear, mapGear = ForeverGearSwitcherFloatingButton, ForeverGearSwitcherButton
mapGear:click("RightButton")
settings = ForeverGearSwitcherWindow
settings.suggestionMethod:click()
choices["Floating button glow"]()
settings:Hide()
assert(gear.glow:IsShown() and not gear.switch:IsShown() and not popup:IsShown())
gear.glow:fire("OnUpdate")
control = true
gear:click("LeftButton")
assert(find("itemName", "Travel").parent:IsShown() and not equipped)
gear:click("RightButton")
control = false
assert(settings:IsShown() and not gear.glow:IsShown())
settings:Hide()
combat = true
events:fire("OnEvent", "PLAYER_REGEN_DISABLED")
assert(not gear.glow:IsShown() and not popup:IsShown())
combat = false
events:fire("OnEvent", "PLAYER_REGEN_ENABLED")
assert(gear.glow:IsShown() and suggestedTooltip(gear):find("Travel"))
gear:click("RightButton")
assert(gear.glow:IsShown() and suggestedTooltip(gear):find("Forest"))
gear:click("LeftButton")
assert(equipped == 2 and not gear.glow:IsShown() and not next(prompts.suggestChangesByRule))
mapGear:click("RightButton")
settings.suggestionMethod:click()
choices["Switch icon"]()
find("text", "Retry"):click()
local switch = gear.switch
for _, flow in ipairs({ { "UP", "TOP" }, { "DOWN", "BOTTOM" }, { "LEFT", "LEFT" }, { "RIGHT", "RIGHT" } }) do
    settings.buttonsTab.tab:click()
    settings.floatingMenu.anchor[flow[1]]:click()
    settings.floatingMenu.direction[flow[1]]:click()
    settings:Hide()
    assert(switch:IsShown() and switch.point[2] == gear and switch.point[3] == flow[2])
    assert(not gear.glow:IsShown() and not popup:IsShown())
    gear:click("RightButton")
    assert(not switch:IsShown())
end
gear.x = 1190
settings:Hide()
assert(switch.point[3] == "LEFT")
gear:click("LeftButton")
assert(find("itemName", "Travel").parent.point[4] < -switch:GetWidth())
gear:click("LeftButton")
shift = true
switch:click("LeftButton")
shift = false
assert(equipped == 3 and prompts.suggestChangesByRule.mounted == false and not switch:IsShown())
mounted = false
events:fire("OnUpdate", 0.5)
assert(switch:IsShown())
gear:click("RightButton")
settings.buttonsTab.tab:click()
settings.floatingButton:click(false)
settings:Hide()
assert(popup:IsShown() and popup.message.text:find("Forest") and not switch:IsShown())
mapGear:click("LeftButton")
find("itemName", "Forest"):click()
assert(equipped == 2 and not popup:IsShown())

-- Targets use assigned sets or fall through to Default gear. Combat does not replay old target changes.
zone, equipped, items[1], items[2], specCount = "Nowhere", nil, 18465, 13209, 2
local targets = { schemaVersion = 3, enabled = true, ruleSets = { fallback = { "Travel", "Dunes" } } }
events = loadAddon(targets)
creature = "Humanoid"
events:fire("OnEvent", "PLAYER_TARGET_CHANGED")
assert(equipped == 3)
gear = ForeverGearSwitcherButton
gear:click("RightButton")
settings = ForeverGearSwitcherWindow
settings.rows.target.specToggles[1]:click()
settings.rows.target.link:click()
assert(equipped == 3 and tooltipLines(gear):find("Default gear"),
    "An item in an unassigned set must not override configured gear for a target")
assignments = settings.assignmentsTab
assignments.target.tab:click()
checkTab(assignments, assignments.target)
local humanoid = assignments.target.rows.Humanoid
assert(humanoid.current:IsShown())
humanoid.setDropdowns[1]:click()
-- A newly discovered, alphabetically earlier type must not redirect an open dropdown.
creature = "Additional type"
events:fire("OnEvent", "PLAYER_TARGET_CHANGED")
choices["|T1:16:16|t Dunes"]()
creature = "Humanoid"
events:fire("OnEvent", "PLAYER_TARGET_CHANGED")
assert(equipped == 1 and targets.targetSets.Humanoid[1] == "Dunes" and tooltipLines(gear):find("Target: Humanoid"))
creature, creatureID = "Mort-vivant", 6
events:fire("OnEvent", "PLAYER_TARGET_CHANGED")
assert(equipped == 3 and tooltipLines(gear):find("Default gear"))
assert(not humanoid.current:IsShown() and assignments.target.rows.Undead.current:IsShown())
assignments.target.rows.Undead.setDropdowns[1]:click()
choices["|T2:16:16|t Forest"]()
assert(equipped == 2 and tooltipLines(gear):find("Target: Undead"))
combat = true
events:fire("OnEvent", "PLAYER_REGEN_DISABLED")
creature, creatureID = "Humanoid", nil
events:fire("OnEvent", "PLAYER_TARGET_CHANGED")
assert(equipped == 2 and suggestedTooltip(gear):find("after combat"))
creature = "Undead"
events:fire("OnEvent", "PLAYER_TARGET_CHANGED")
combat = false
events:fire("OnEvent", "PLAYER_REGEN_ENABLED")
assert(equipped == 2)
creature = nil
events:fire("OnEvent", "PLAYER_TARGET_CHANGED")
assert(equipped == 3 and tooltipLines(gear):find("Default gear"))
creature, specGroup = "Humanoid", 2
events:fire("OnEvent", "ACTIVE_TALENT_GROUP_CHANGED")
assert(equipped == 1)
settings.rulesTab.tab:click()
settings.rows.target.specToggles[2]:click()
settings.rows.target.link:click()
assert(equipped == 1 and humanoid.setDropdowns[2].text == "None")
humanoid.setDropdowns[2]:click()
choices["|T3:16:16|t Travel"]()
assert(equipped == 3)
settings.rows.target.mode:click()
choices["Override: ignore"]()
assert(equipped == 1 and settings.rows.target.mode.text == "Override: ignore")
settings.fallbackRow.mode:click()
choices["Override: ignore"]()
assert(suggestedTooltip(gear):find("No matching set"))
equipped = nil
events = loadAddon(targets)
events:fire("OnEvent", "PLAYER_ENTERING_WORLD")
assert(not equipped and targets.targetSets.Humanoid[1] == "Dunes" and targets.targetEnabled[2])
creature, specGroup, specCount = nil, 1, 1

-- Set notifications may arrive before the client reports the swap as complete.
zone, mounted, equipped = "Nowhere", false, nil
events = loadAddon({
    schemaVersion = 7, enabled = true, biomeSets = { battlegrounds = { "Dunes" } },
    ruleSets = { fallback = { "Forest" } },
})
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
assert(attempts == 1 and suggestedTooltip(ForeverGearSwitcherButton):find("Battlegrounds"))
C_EquipmentSet.UseEquipmentSet = function()
    attempts = attempts + 1
    return false
end
ForeverGearSwitcherButton:click("RightButton")
find("text", "Retry"):click()
entryBurst()
assert(attempts == 2 and ForeverGearSwitcherWindow.status.text:find("Could not equip Dunes"))
C_EquipmentSet.UseEquipmentSet = useSet
ForeverGearSwitcherDB.biomeSets.battlegrounds = nil
events:fire("OnEvent", "EQUIPMENT_SETS_CHANGED")
assert(equipped == 2)

-- Combat changes recheck the current match; missing assignments are cleared.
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
assert(equipped == 2 and not ForeverGearSwitcherDB.biomeSets.custom)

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
settings.assignmentsTab.tab:click()
editor = settings.assignmentsTab.zones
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
editor.search:SetText("Gadgetzan")
editor.search:fire("OnTextChanged")
assert(zoneRow("Gadgetzan").point[2] > zoneRow("Tanaris").point[2])
assert(zoneRow("Tanaris").point[3] - zoneRow("Gadgetzan").point[3] == 20)
editor.search:SetText("visited")
editor.search:fire("OnTextChanged")
assert(zoneRow(subzone).kind.text == "Subzone" and not zoneRow("Alterac Valley"))
zoneRow(subzone):click()
assert(not zoneRow("Tanaris").check:GetChecked() and zoneRow(subzone).check:GetChecked())
assert(zoneRow("Tanaris").point[2] == 0 and zoneRow(subzone).point[2] > 0)
assert(zoneRow("Tanaris").point[3] - zoneRow(subzone).point[3] == 20)
editor.setDropdowns[1]:click()
choices["|T2:16:16|t Forest"]()
assert(groups.biomeSets[customKey][1] == "Forest" and equipped == 2)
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

-- Existing assignments carry over to both specs without replaying older migrations.
local migrated = {
    schemaVersion = 4, enabled = true, biomeSets = { desert = "Dunes", alteracValley = "Forest" },
    targetSets = { Humanoid = "PvP" }, ruleSets = { mounted = { "Forest" }, fallback = { "PvP", "Dunes" } },
    floatingMenu = { direction = "RIGHT", display = "NAMES", keepOpen = true },
}
zone, subzone, creature, specGroup, specCount, equipped = "Tanaris", "", nil, 1, 2, nil
events = loadAddon(migrated)
assert(migrated.biomeSets.desert[1] == "Dunes" and migrated.biomeSets.desert[2] == "Dunes")
assert(migrated.targetSets.Humanoid[1] == "PvP" and migrated.targetSets.Humanoid[2] == "PvP")
assert(migrated.floatingMenu.direction == "RIGHT" and migrated.floatingMenu.keepOpen)
ForeverGearSwitcherButton:click("RightButton")
settings = ForeverGearSwitcherWindow
settings.rows.biome.link:click()
assert(settings.assignmentsTab.activePage == settings.assignmentsTab.biomes)
editor = settings.assignmentsTab.biomes
biomeRow("desert"):click()
assert(editor.setDropdowns[1].text == "Dunes" and editor.setDropdowns[2].text == "Dunes")
editor.setDropdowns[2]:click()
choices["|T2:16:16|t Forest"]()
assert(migrated.biomeSets.desert[1] == "Dunes" and migrated.biomeSets.desert[2] == "Forest")
specGroup = 2
events:fire("OnEvent", "ACTIVE_TALENT_GROUP_CHANGED")
assert(equipped == 2)
specCount, specGroup = 1, 1
events:fire("OnEvent", "PLAYER_TALENT_UPDATE")
assert(not editor.setDropdowns[2]:IsShown() and not editor.specHeaders[2]:IsShown() and not editor.specEnabled)
specCount, specGroup = 2, 1
settings.rulesTab.tab:click()
settings.rows.zone.link:click()
assert(settings.assignmentsTab.activePage == settings.assignmentsTab.zones)
settings.rulesTab.tab:click()
settings.rows.target.link:click()
assert(settings.assignmentsTab.activePage == settings.assignmentsTab.target)
assert(settings.assignmentsTab.target.rows.Humanoid.setDropdowns[2].text == "PvP")

-- A deleted set is removed from every spec and rule, even when the editor is open.
migrated.targetSets.Humanoid[2] = "Dunes"
migrated.ruleSets.mounted[1] = "Dunes"
local oldIDs = C_EquipmentSet.GetEquipmentSetIDs
C_EquipmentSet.GetEquipmentSetIDs = function() return nil end
events:fire("OnEvent", "EQUIPMENT_SETS_CHANGED")
assert(migrated.biomeSets.desert[1] == "Dunes")
C_EquipmentSet.GetEquipmentSetIDs = function() return { 2, 3 } end
events:fire("OnEvent", "EQUIPMENT_SETS_CHANGED")
assert(not migrated.biomeSets.desert[1] and migrated.biomeSets.desert[2] == "Forest")
assert(not migrated.ruleSets.fallback[2] and migrated.ruleSets.fallback[1] == "PvP")
assert(not migrated.ruleSets.mounted[1] and not migrated.targetSets.Humanoid[2])
assert(settings.assignmentsTab.target.rows.Humanoid.setDropdowns[2].text == "None")
settings.rows.biome.link:click()
editor = settings.assignmentsTab.biomes
biomeRow("desert"):click()
assert(editor.setDropdowns[1].text == "None" and editor.setDropdowns[2].text == "Forest")
C_EquipmentSet.GetEquipmentSetIDs = oldIDs

-- Long and multiline status text expands the header rather than covering the tabs.
settings.rulesTab.tab:click()
local previousHeight = settings:GetHeight()
zone = string.rep("Long zone ", 40) .. "\nsecond line"
migrated.biomeOverrides[zone] = { desert = true }
migrated.biomeSets.desert[1] = "Forest"
events:fire("OnUpdate", 0.5)
assert(settings.equippedStatus.wordWrap and settings.suggestedStatus.wordWrap)
assert(settings.suggestedStatus.text:find(zone, 1, true))
assert(settings.equippedStatus.point[1] == "TOPLEFT" and settings.status.point[1] == "TOPLEFT")
-- The floating icon has no background outline; the quick-list backdrop remains separate.
for _, frame in ipairs(frames) do
    assert(not (frame.parent == ForeverGearSwitcherFloatingButton and frame.layer == "BACKGROUND"))
end
assert(settings:GetHeight() > previousHeight)

local onlyTargets = { schemaVersion = 4, targetSets = { Undead = "Forest" } }
loadAddon(onlyTargets)
assert(onlyTargets.targetSets.Undead[1] == "Forest" and onlyTargets.targetSets.Undead[2] == "Forest")

do
    local casting, channeling, calls = false, false, {}
    UnitCastingInfo = function(unit) assert(unit == "player"); return casting and "Cast" end
    UnitChannelInfo = function(unit) assert(unit == "player"); return channeling and "Channel" end
    local originalUseSet = C_EquipmentSet.UseEquipmentSet
    C_EquipmentSet.UseEquipmentSet = function(id)
        calls[#calls + 1] = id
        equipped = id
        return true
    end
    zone, subzone, creature, specGroup, mounted, equipped = "Nowhere", "", nil, 1, true, nil
    local retryProfile = { schemaVersion = 5, enabled = true,
        ruleSets = { mounted = { "Dunes" }, fallback = { "Forest" } } }
    events = loadAddon(retryProfile)
    events:fire("OnEvent", "PLAYER_ENTERING_WORLD")
    assert(equipped == 1 and #calls == 1)

    -- Dismounting during a cast waits without issuing an equip request.
    mounted, casting = false, true
    events:fire("OnUpdate", 0.5)
    ForeverGearSwitcherButton:click("RightButton")
    settings = ForeverGearSwitcherWindow
    assert(equipped == 1 and #calls == 1 and settings.status.text:find("Waiting until casting"))
    events:fire("OnEvent", "UNIT_SPELLCAST_STOP", "target")
    events:fire("OnEvent", "UNIT_SPELLCAST_STOP", "player")
    assert(#calls == 1)
    casting, channeling = false, true
    events:fire("OnEvent", "UNIT_SPELLCAST_STOP", "player")
    assert(#calls == 1)
    channeling = false
    events:fire("OnEvent", "UNIT_SPELLCAST_CHANNEL_STOP", "player")
    assert(equipped == 2 and #calls == 2)

    mounted, casting = true, true
    events:fire("OnUpdate", 0.5)
    mounted = false
    events:fire("OnUpdate", 0.5)
    casting = false
    events:fire("OnEvent", "UNIT_SPELLCAST_INTERRUPTED", "player")
    assert(equipped == 2 and #calls == 2)

    -- A cast that is still reported in its stop event is retried on the next poll.
    mounted, casting = true, true
    events:fire("OnUpdate", 0.5)
    events:fire("OnEvent", "UNIT_SPELLCAST_STOP", "player")
    casting = false
    events:fire("OnUpdate", 0.5)
    assert(equipped == 1 and #calls == 3)

    -- Failed automatic requests are throttled, and obsolete requests are discarded.
    local fail = true
    C_EquipmentSet.UseEquipmentSet = function(id)
        calls[#calls + 1] = id
        if fail then return false end
        equipped = id
        return true
    end
    mounted = false
    events:fire("OnUpdate", 0.5)
    assert(#calls == 4 and settings.status.text:find("Retrying automatically"))
    events:fire("OnEvent", "ZONE_CHANGED_NEW_AREA")
    events:fire("OnUpdate", 1.5)
    assert(#calls == 4)
    mounted = true
    events:fire("OnUpdate", 0.5)
    events:fire("OnUpdate", 3)
    assert(#calls == 4 and equipped == 1)
    mounted = false
    events:fire("OnUpdate", 0.5)
    assert(#calls == 5)
    fail = false
    events:fire("OnUpdate", 2)
    assert(#calls == 6 and equipped == 2)
    events:fire("OnUpdate", 4)
    assert(#calls == 6)

    -- The equipment manager can report a failed swap during an otherwise successful call.
    C_EquipmentSet.UseEquipmentSet = function(id)
        calls[#calls + 1] = id
        events:fire("OnEvent", "EQUIPMENT_SWAP_FINISHED", false, id)
        return true
    end
    mounted = true
    events:fire("OnUpdate", 0.5)
    assert(#calls == 7 and equipped == 2 and settings.status.text:find("Retrying automatically"))
    C_EquipmentSet.UseEquipmentSet = function(id)
        calls[#calls + 1] = id
        equipped = id
        return true
    end
    events:fire("OnUpdate", 2)
    assert(#calls == 8 and equipped == 1)

    C_EquipmentSet.UseEquipmentSet = function(id)
        calls[#calls + 1] = id
        return false
    end
    mounted = false
    events:fire("OnUpdate", 0.5)
    assert(#calls == 9)
    settings.suggestChanges:click(true)
    events:fire("OnUpdate", 4)
    assert(#calls == 9 and equipped == 1)

    C_EquipmentSet.UseEquipmentSet = originalUseSet
    UnitCastingInfo, UnitChannelInfo = nil, nil
end

do
    local menus = { schemaVersion = 5, floatingButton = true,
        minimapMenu = { direction = "RIGHT" }, floatingMenu = { direction = "UP" } }
    loadAddon(menus)
    assert(menus.minimapMenu.anchor == "RIGHT" and menus.floatingMenu.anchor == "UP")
    local minimap, floating = ForeverGearSwitcherButton, ForeverGearSwitcherFloatingButton
    minimap:click("RightButton")
    settings = ForeverGearSwitcherWindow
    settings.buttonsTab.tab:click()
    local mapOptions, floatingOptions = settings.minimapMenu, settings.floatingMenu
    mapOptions.anchor.UP:click()
    minimap:click("LeftButton")
    local first, second, third = find("itemName", "Dunes"), find("itemName", "Forest"), find("itemName", "PvP")
    local menu = first.parent
    assert(menu.point[2] == minimap and menu.point[3] == "TOP")
    assert(second.point[2] > first.point[2] and second.point[3] == first.point[3])
    assert(mapOptions.anchor.UP.selected:IsShown() and not mapOptions.anchor.RIGHT.selected:IsShown())

    -- Changing flow while the menu is open keeps its anchor and repositions the tiles.
    mapOptions.direction.LEFT:click()
    assert(menu:IsShown() and menu.point[3] == "TOP" and second.point[2] < first.point[2])
    assert(menus.floatingMenu.anchor == "UP" and menus.floatingMenu.direction == "UP")
    floatingOptions.anchor.DOWNLEFT:click()
    floatingOptions.direction.DOWNRIGHT:click()
    floating:click("LeftButton")
    assert(menu.point[2] == floating and menu.point[3] == "BOTTOMLEFT")
    assert(second.point[2] > first.point[2] and second.point[3] < first.point[3])

    -- A diagonal flow near an edge wraps without stacking tiles.
    floating.x = 1190
    floatingOptions.display:click()
    choices["Icons and names"]()
    assert(menu.point[3] == "BOTTOMLEFT")
    for _, pair in ipairs({ { first, second }, { first, third }, { second, third } }) do
        assert(pair[1].point[2] ~= pair[2].point[2] or pair[1].point[3] ~= pair[2].point[3])
    end
    loadAddon(menus)
    assert(menus.minimapMenu.anchor == "UP" and menus.minimapMenu.direction == "LEFT")
    assert(menus.floatingMenu.anchor == "DOWNLEFT" and menus.floatingMenu.direction == "DOWNRIGHT")
    assert(menus.minimapMenu.layout == "LEGACY" and menus.floatingMenu.layout == "LEGACY")
end

do
    local profile = { schemaVersion = 5, floatingButton = true, showMinimapButton = false,
        floatingMenu = { anchor = "UPRIGHT", direction = "DOWNLEFT" } }
    loadAddon(profile)
    local floating = ForeverGearSwitcherFloatingButton
    floating:click("RightButton")
    settings = ForeverGearSwitcherWindow
    settings.buttonsTab.tab:click()
    local options = settings.floatingMenu
    assert(options.layout.text == "Previous layout" and not settings.minimapMenu.anchor.UP.enabled)
    settings.minimapMenu.anchor.UP:click()
    assert(profile.minimapMenu.anchor == "DOWN")
    options.layout:click()
    choices.Row()
    assert(profile.floatingMenu.layout == "ROW" and not options.direction.UP:IsShown())
    floating:click("LeftButton")
    local first, second, third = find("itemName", "Dunes"), find("itemName", "Forest"), find("itemName", "PvP")
    local menu = first.parent
    assert(menu.point[3] == "TOPRIGHT" and second.point[2] > first.point[2] and second.point[3] == first.point[3])
    options.layout:click()
    choices.Column()
    assert(second.point[2] == first.point[2] and second.point[3] > first.point[3])
    options.layout:click()
    choices.Row()
    for _, anchor in ipairs({
        { "UPLEFT", "TOPLEFT" }, { "UP", "TOP" }, { "UPRIGHT", "TOPRIGHT" },
        { "LEFT", "LEFT" }, { "RIGHT", "RIGHT" },
        { "DOWNLEFT", "BOTTOMLEFT" }, { "DOWN", "BOTTOM" }, { "DOWNRIGHT", "BOTTOMRIGHT" },
    }) do
        options.anchor[anchor[1]]:click()
        assert(menu.point[3] == anchor[2])
        assert(first.point[2] ~= second.point[2] or first.point[3] ~= second.point[3])
    end
    options.anchor.UPRIGHT:click()
    floating.x, floating.y = 1145, 400
    options.display:click()
    choices["Icons only"]()
    assert(second.point[2] == first.point[2] and second.point[3] > first.point[3])
    floating.x = 1190
    options.display:click()
    choices["Icons only"]()
    assert(menu.point[3] == "TOPLEFT")
    settings.floatingButton:click(false)
    assert(not options.anchor.UP.enabled and not options.layout.enabled and not settings.buttonLocked.enabled)
    options.anchor.DOWN:click()
    assert(profile.floatingMenu.anchor == "UPRIGHT")
    settings.floatingButton:click(true)
    assert(options.anchor.UP.enabled and options.layout.enabled and settings.buttonLocked.enabled)
    loadAddon(profile)
    assert(profile.floatingMenu.layout == "ROW" and profile.floatingMenu.anchor == "UPRIGHT")

    floating = ForeverGearSwitcherFloatingButton
    floating.x, floating.y = 50, 30
    UIParent:SetSize(100, 60)
    floating:click("RightButton")
    settings = ForeverGearSwitcherWindow
    settings.buttonsTab.tab:click()
    settings.floatingMenu.display:click()
    choices["Names only"]()
    floating:click("LeftButton")
    first = find("itemName", "Dunes")
    menu = first.parent.parent.parent
    assert(menu.scroll:IsShown() and menu:GetWidth() <= 100 and menu:GetHeight() <= 60)
    assert(menu.scroll.maxX > 0 and menu.scroll.maxY > 0)
    local initialVertical = menu.scroll:GetVerticalScroll()
    menu.scroll:fire("OnMouseWheel", initialVertical > 0 and 1 or -1)
    assert(menu.scroll:GetVerticalScroll() ~= initialVertical)
    shift = true
    local initialHorizontal = menu.scroll:GetHorizontalScroll()
    menu.scroll:fire("OnMouseWheel", initialHorizontal > 0 and 1 or -1)
    shift = false
    assert(menu.scroll:GetHorizontalScroll() ~= initialHorizontal)
    UIParent:SetSize(1200, 800)
end

do
    zone, subzone, creature, specGroup, equipped = "Tanaris", "", "Humanoid", 1, nil
    local profile = {
        schemaVersion = 6, enabled = true, ruleOrder = { "target", "zone", "biome" },
        ruleSets = { fallback = { "PvP" } }, biomeSets = { desert = { "Dunes" }, user1 = { "Forest" } },
        targetSets = { Humanoid = { "Dunes" } },
        customBiomes = { { key = "user1", label = "Test route" } }, biomeOverrides = { Tanaris = { desert = true, user1 = true } },
        suggestChangesByRule = { target = false, biome = true },
    }
    events = loadAddon(profile)
    gear = ForeverGearSwitcherButton
    gear:click("RightButton")
    settings = ForeverGearSwitcherWindow
    settings.rows.target.link:click()
    local target = settings.assignmentsTab.target
    events:fire("OnEvent", "PLAYER_TARGET_CHANGED")
    assert(equipped == 1 and not target.specEnabled)
    equipped = nil
    target.rows.Humanoid.mode:click()
    choices["Override: suggest"]()
    assert(not equipped and settings.suggestedStatus.text:find("Humanoid"))
    target.rows.Humanoid.mode:click()
    choices["Override: ignore"]()
    assert(equipped == 2 and profile.entryModes.target.Humanoid == "ignore")
    settings.assignmentsTab.zones.tab:click()
    editor = settings.assignmentsTab.zones
    biomeRow("user1"):click()
    editor.mode:click()
    choices["Override: ignore"]()
    assert(equipped == 2 and settings.suggestedStatus.text:find("Desert"))
    settings.assignmentsTab.biomes.tab:click()
    editor = settings.assignmentsTab.biomes
    biomeRow("desert"):click()
    editor.mode:click()
    choices["Override: auto-equip"]()
    assert(equipped == 1 and profile.entryModes.biome.desert == false)
    editor.mode:click()
    choices["Override: ignore"]()
    assert(equipped == 3)
    editor.mode:click()
    choices["Rule behavior"]()
    assert(profile.entryModes.biome.desert == nil and settings.suggestedStatus.text:find("Desert"))
    loadAddon(profile)
    assert(profile.entryModes.target.Humanoid == "ignore" and profile.entryModes.zone.user1 == "ignore")
    assert(profile.suggestChangesByRule.target == false and profile.suggestChangesByRule.biome == true)
end

do
    zone, subzone, creature, specGroup, equipped = "Western Plaguelands", "Caer Darrow", nil, 1, nil
    local profile = {
        schemaVersion = 6, enabled = true, ruleOrder = { "zone", "biome" },
        biomeSets = { plaguelands = { "Forest" }, forest = { "Forest" }, desert = { "Dunes" }, user2 = { "PvP" } },
        biomeOverrides = { ["Caer Darrow"] = { forest = true, desert = true, user2 = true } },
        customBiomes = { { key = "user2", label = "My group" } },
        entryModes = { zone = { user2 = false } },
    }
    events = loadAddon(profile)
    gear = ForeverGearSwitcherButton
    gear:click("RightButton")
    settings = ForeverGearSwitcherWindow
    settings.rows.zone.link:click()
    editor = settings.assignmentsTab.zones
    local caerDarrow = biomeRow("caerDarrow")
    caerDarrow:click()
    assert(zoneRow("Caer Darrow").check:GetChecked() and not zoneRow("Western Plaguelands").check:GetChecked())
    assert(editor.setDropdowns[1].text == "None" and not editor.removeGroup:IsShown())
    editor.setDropdowns[1]:click()
    choices["|T1:16:16|t Dunes"]()
    assert(equipped == 3)
    editor.biomeList.scroll.hovered = true
    drag(caerDarrow, biomeRow("user2"), true, editor.biomeList.dropMarker)
    assert(equipped == 1 and profile.zoneOrder[1] == "caerDarrow")
    biomeRow("user2"):click()
    editor.editGroup:click()
    local input
    for _, widget in ipairs(frames) do
        if widget.parent == editor and widget.scripts.OnEnterPressed and widget.text == "My group" then input = widget end
    end
    input:SetText("Renamed route")
    input:fire("OnEnterPressed")
    assert(profile.customBiomes[1].label == "Renamed route" and profile.biomeSets.user2[1] == "PvP")
    assert(profile.biomeOverrides["Caer Darrow"].user2 and profile.entryModes.zone.user2 == false)
    editor.removeGroup:click()
    choices["Remove Renamed route"]()
    assert(#profile.customBiomes == 0 and not profile.biomeSets.user2 and profile.entryModes.zone.user2 == nil)
    assert(not profile.biomeOverrides["Caer Darrow"].user2 and not biomeRow("user2"))
    assert(profile.zoneOrder[2] == "alteracValley")

    settings.rows.zone.specToggles[1]:click()
    settings.assignmentsTab.biomes.tab:click()
    editor = settings.assignmentsTab.biomes
    assert(equipped == 2)
    editor.biomeList.scroll.hovered = true
    drag(biomeRow("desert"), biomeRow("forest"), true, editor.biomeList.dropMarker)
    assert(equipped == 1 and profile.biomeOrder[1] == "desert")
    local target = settings.assignmentsTab.target
    target.tab:click()
    target.scroll.hovered = true
    drag(target.rows.Undead, target.rows.Beast, true, target.dropMarker)
    assert(profile.targetOrder[2] == "Undead" and profile.targetOrder[3] == "Beast")
    loadAddon(profile)
    assert(profile.biomeOrder[1] == "desert" and profile.zoneOrder[1] == "caerDarrow")
    assert(profile.targetOrder[2] == "Undead" and profile.biomeOverrides["Caer Darrow"].caerDarrow)
end

-- Classifications overlap with creature types; the Target drag order decides which assignment wins.
do
    local classification = "rareelite"
    UnitClassification = function(unit) assert(unit == "target"); return classification end
    zone, subzone, creature, creatureID, specGroup, equipped = "Nowhere", "", "Humanoid", nil, 1, nil
    local profile = { schemaVersion = 7, enabled = true, ruleOrder = { "target" },
        targetSets = { Humanoid = { "Dunes" }, Rare = { "Forest" } }, targetOrder = { "Beast", "Humanoid" } }
    events = loadAddon(profile)
    events:fire("OnEvent", "PLAYER_TARGET_CHANGED")
    assert(equipped == 1)
    local elite = profile.targetOrder
    assert(elite[#elite] == "Rare" and elite[#elite - 1] == "Elite" and elite[#elite - 3] == "World boss")
    ForeverGearSwitcherButton:click("RightButton")
    settings = ForeverGearSwitcherWindow
    local target = settings.assignmentsTab.target
    settings.rows.target.link:click()
    assert(target.current.text == "Current target: Humanoid, Rare elite, Elite, Rare")
    assert(target.rows.Rare.current:IsShown() and target.rows.Elite.current:IsShown())
    assert(not target.rows["World boss"].current:IsShown() and not target.rows.Beast.current:IsShown())
    target.scroll.hovered = true
    drag(target.rows.Rare, target.rows.Humanoid, true, target.dropMarker)
    assert(equipped == 2 and settings.suggestedStatus.text:find("Target: Rare"))
    target.rows.Rare.mode:click()
    choices["Override: ignore"]()
    assert(equipped == 1)
    target.rows.Rare.mode:click()
    choices["Rule behavior"]()
    assert(equipped == 2)
    classification = "normal"
    events:fire("OnEvent", "PLAYER_TARGET_CHANGED")
    assert(equipped == 1 and not target.rows.Rare.current:IsShown())
    classification, creature = "elite", nil
    profile.targetSets.Elite = { "PvP" }
    events:fire("OnEvent", "PLAYER_TARGET_CHANGED")
    assert(equipped == 3 and target.current.text == "Current target: Elite")
    loadAddon(profile)
    assert(profile.targetOrder[1] == "Beast" and profile.targetOrder[2] == "Rare")
    UnitClassification, creature = nil, nil
end

print("Gear switcher scenarios passed")
