-- Run from the repository root with lua5.1 tests/gear_switcher.lua.
local frames, choices = {}, {}
local widget = {}
local function noop() end
for method in ([[
    SetFrameStrata SetFrameLevel SetClampedToScreen SetBackdrop SetBackdropColor SetBackdropBorderColor
    SetNormalTexture SetPushedTexture SetHighlightTexture SetAllPoints SetTextColor SetJustifyH SetWordWrap
    SetColorTexture SetAlpha SetMovable SetUserPlaced SetScrollChild SetVerticalScroll EnableMouse RegisterForDrag
    RegisterForClicks RegisterEvent UnregisterEvent LockHighlight UnlockHighlight StartMoving StopMovingOrSizing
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
widget.GetHighlightTexture = widget.CreateTexture
function widget:SetScript(event, fn) self.scripts[event] = fn end
function widget:SetParent(parent) self.parent = parent end
function widget:fire(event, ...) self.scripts[event](self, ...) end
function widget:SetChecked(value) self.checked = value end
function widget:GetChecked() return self.checked end
function widget:SetEnabled(value) self.enabled = value end
function widget:SetTexture(value) self.texture = value end
function widget:SetText(value) self.text = value end
function widget:SetShown(value) self.shown = value end
function widget:Show() self.shown = true end
function widget:Hide()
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
    for _, frame in ipairs(frames) do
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
assert(gear.point[2] == Minimap)
gear:fire("OnDragStart")
gear:fire("OnUpdate", 0.1)
gear:fire("OnDragStop")
assert(gear.point[4] == 75 and gear.point[5] == 0)
gear:click("RightButton")
local settings = ForeverGearSwitcherWindow
gear:click("LeftButton")
local quick = find("itemName", "Dunes")
for _, frame in ipairs(frames) do assert(frame.itemName ~= "Settings") end
assert(quick.icon.shown and not quick.label.shown)
settings.buttonDisplay:click()
choices["Names only"]()
assert(not quick.icon.shown and quick.label.text == "Dunes")
settings.floatingButton:click(true)
assert(gear.point[2] == UIParent and gear.point[4] == 15 and gear.point[5] == -26)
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
settings.floatingButton:click(true)
assert(gear.point[4] == 240 and gear.point[5] == 160)
settings.buttonDisplay:click()
choices["Icons and names"]()
gear:click("LeftButton")
assert(quick.icon.shown and quick.label.shown and quick.label.text == "Dunes")
combat = true
find("itemName", "Travel"):click()
assert(equipped == 1)
combat = false

settings.zones:click()
local editor = find("zone", "Tanaris").parent.parent.parent
assert(editor.biomes.desert.checked and editor.biomes.wasteland.checked)
editor.biomes.desert:click(false)
editor.biomes.wasteland:click(false)
assert(not next(db.biomeOverrides.Tanaris) and ForeverGearSwitcherZoneData.biomeZones.Tanaris.desert)
editor.biomes.forest:click(true)
assert(equipped == 2)
editor.reset:click()
assert(equipped == 1 and not db.biomeOverrides.Tanaris)
find("zone", "Tanaris").check:click(true)
assert(equipped == 3 and db.selectedZones.Tanaris and db.selectedZones["Old Zone"])
subzone = "Gadgetzan"
events:fire("OnUpdate", 0.5)
assert(settings.status.text == "Equipped: Travel")
subzone = ""
find("zone", "Tanaris").check:click(false)
editor.biomes.forest:click(true)
assert(equipped == 1)
find("text", "Reorder quick set list"):click()
local order = find("value", "Dunes").parent.parent.parent
order.scroll.hovered = true
drag(order.rows[1], order.rows[3])
assert(table.concat(db.setOrder, ",") == "Forest,Travel,Dunes" and equipped == 2)
order:Hide()
drag(settings.rows.secondarySpec, settings.rows.mounted)
assert(table.concat(db.ruleOrder, ",") == "zone,swimming,secondarySpec,mounted,primarySpec")
settings.rows.secondarySpec.dropdown:click()
choices["|T3:16:16|t Travel"]()
assert(db.secondarySpec == "Travel")
loadAddon(db)
assert(db.biomeOverrides.Tanaris.forest and db.floatingButton and db.buttonDisplay == "BOTH")
assert(db.ruleOrder[3] == "secondarySpec" and db.setOrder[1] == "Forest")
local fresh = {}
loadAddon(fresh)
assert(ForeverGearSwitcherButton.parent == Minimap and not next(fresh.biomeOverrides))

local specGroup = 1
C_SpecializationInfo = { GetActiveSpecGroup = function() return specGroup end }
zone, equipped = "Nowhere", nil
events = loadAddon({ enabled = true, primarySpec = "Forest", secondarySpec = "Travel" })
events:fire("OnUpdate", 0.5)
assert(equipped == 2)
specGroup = 2
events:fire("OnEvent", "ACTIVE_TALENT_GROUP_CHANGED", 2, 1)
assert(equipped == 3)
print("Gear switcher scenarios passed")
