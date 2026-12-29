ForeverGearSwitcherZoneData = {
    -- Indexed by the creature type ID on clients that return it alongside the localized name.
    targetTypes = {
        "Beast", "Dragonkin", "Demon", "Elemental", "Giant", "Undead", "Humanoid",
        "Critter", "Mechanical", "Not specified", "Totem", "Non-combat Pet", "Gas Cloud",
        "Wild Pet", "Aberration",
    },
    -- Catalogue entries that are subzones, rather than zones or instances in their own right.
    subzones = {
        ["Blackrock Mountain"] = true,
        ["Booty Bay"] = true,
        ["Caer Darrow"] = true,
        ["Everlook"] = true,
        ["Gadgetzan"] = true,
        ["Gates of Ahn'Qiraj"] = true,
        ["Thalanaar"] = true,
    },
    subzoneParents = {
        ["Booty Bay"] = "Stranglethorn Vale",
        ["Caer Darrow"] = "Western Plaguelands",
        ["Everlook"] = "Winterspring",
        ["Gadgetzan"] = "Tanaris",
        ["Gates of Ahn'Qiraj"] = "Silithus",
        ["Thalanaar"] = "Feralas",
    },
    -- https://wowforever.be/fr/guides/biomes/ (client spellings, including straight apostrophes)
    biomes = {
        { key = "forest", label = "Forest and Grassland" },
        { key = "marsh", label = "Marsh and Swamp" },
        { key = "wasteland", label = "Wasteland" },
        { key = "desert", label = "Desert" },
        { key = "snowy", label = "Snowy" },
        { key = "mountainous", label = "Mountainous" },
        { key = "haunted", label = "Haunted" },
        { key = "underground", label = "Cavernous or Underground" },
        { key = "city", label = "Stronghold or City" },
        { key = "volcanic", label = "Volcanic" },
    },
    biomeZones = {
        -- Eastern Kingdoms
        ["Alterac Mountains"] = { snowy = true, mountainous = true },
        ["Arathi Highlands"] = { forest = true, mountainous = true },
        ["Badlands"] = { wasteland = true, desert = true, mountainous = true },
        ["Blackrock Mountain"] = { mountainous = true, city = true },
        ["Blasted Lands"] = { wasteland = true, desert = true },
        ["Booty Bay"] = { forest = true, city = true },
        ["Burning Steppes"] = { wasteland = true, mountainous = true },
        ["Deadwind Pass"] = { wasteland = true, mountainous = true, haunted = true },
        ["Dun Morogh"] = { forest = true, snowy = true, mountainous = true },
        ["Duskwood"] = { forest = true, haunted = true },
        ["Eastern Plaguelands"] = { forest = true, wasteland = true, haunted = true },
        ["Elwynn Forest"] = { forest = true },
        ["Gilneas"] = { forest = true, haunted = true, city = true },
        ["Hillsbrad Foothills"] = { forest = true, mountainous = true },
        ["The Hinterlands"] = { forest = true, mountainous = true },
        ["Ironforge"] = { underground = true, city = true },
        ["Loch Modan"] = { forest = true, mountainous = true },
        ["Redridge Mountains"] = { forest = true, mountainous = true },
        ["Riverglades"] = { forest = true, marsh = true },
        ["Ruins of Gilneas"] = { forest = true, haunted = true, city = true },
        ["Searing Gorge"] = { wasteland = true, mountainous = true },
        ["Silverpine Forest"] = { forest = true, wasteland = true, haunted = true },
        ["Stormwind City"] = { forest = true, city = true },
        ["Stranglethorn Vale"] = { forest = true, mountainous = true },
        ["Swamp of Sorrows"] = { forest = true, marsh = true, haunted = true },
        ["Tirisfal Glades"] = { forest = true, wasteland = true, haunted = true },
        ["Undercity"] = { wasteland = true, haunted = true, underground = true, city = true },
        ["Western Plaguelands"] = { forest = true, wasteland = true, haunted = true },
        ["Westfall"] = { forest = true, wasteland = true },
        ["Wetlands"] = { forest = true, marsh = true },

        -- Kalimdor and Zephras Isle
        ["Ashenvale"] = { forest = true },
        ["Azshara"] = { forest = true, mountainous = true },
        ["The Barrens"] = { wasteland = true, desert = true, mountainous = true },
        ["Darkshore"] = { forest = true, marsh = true },
        ["Darnassus"] = { forest = true, city = true },
        ["Desolace"] = { wasteland = true, desert = true },
        ["Durotar"] = { wasteland = true, desert = true },
        ["Dustwallow Marsh"] = { forest = true, marsh = true },
        ["Everlook"] = { city = true },
        ["Felwood"] = { forest = true, wasteland = true, haunted = true },
        ["Feralas"] = { forest = true, marsh = true },
        ["Gadgetzan"] = { city = true },
        ["Gates of Ahn'Qiraj"] = { desert = true, city = true },
        ["Moonglade"] = { forest = true },
        ["Mount Hyjal"] = { forest = true, mountainous = true },
        ["Mulgore"] = { forest = true, mountainous = true },
        ["Orgrimmar"] = { wasteland = true, desert = true, city = true },
        ["Shen'dralas"] = { forest = true, wasteland = true, haunted = true },
        ["Silithus"] = { wasteland = true, desert = true },
        ["Stonetalon Mountains"] = { forest = true, mountainous = true },
        ["Tanaris"] = { wasteland = true, desert = true },
        ["Teldrassil"] = { forest = true },
        ["Thalanaar"] = { forest = true },
        ["Thousand Needles"] = { desert = true, mountainous = true },
        ["Thunder Bluff"] = { mountainous = true, city = true },
        ["Un'Goro Crater"] = { forest = true, marsh = true },
        ["Winterspring"] = { forest = true, snowy = true, mountainous = true },
        ["Zephras Isle"] = { forest = true, mountainous = true },

        -- Battlegrounds
        ["Alterac Valley"] = { forest = true, snowy = true, mountainous = true },
        ["Arathi Basin"] = { forest = true, mountainous = true },
        ["Darkspear Islands"] = { forest = true },
        ["Warsong Gulch"] = { forest = true, city = true },

        -- Dungeons and raids. The guide hasn't assigned Barrow Deeps or Hyjal Summit yet.
        ["Alcaz Prison"] = { underground = true, city = true },
        ["Barrow Deeps"] = {},
        ["The Barrow Deeps"] = {},
        ["Blackfathom Deeps"] = { city = true },
        ["Blackmaw Hold"] = { forest = true, mountainous = true, underground = true, city = true },
        ["Blackrock Depths"] = { underground = true, city = true },
        ["Blackrock Spire"] = { underground = true, city = true },
        ["Blackwing Lair"] = { underground = true, city = true },
        ["City of Dalaran"] = { city = true },
        ["The Deadmines"] = { underground = true, city = true },
        ["Dire Maul"] = { forest = true, haunted = true, city = true },
        ["The Drowned City"] = { marsh = true, haunted = true, city = true },
        ["Excavation Site: Wetlands"] = { forest = true, marsh = true },
        ["Gnomeregan"] = { underground = true, city = true },
        ["The Hall of Thanes"] = { haunted = true, underground = true, city = true },
        ["Hyjal Summit"] = {},
        ["Krol'dok Stronghold"] = { forest = true, mountainous = true, city = true },
        ["Maraudon"] = { marsh = true, haunted = true, underground = true },
        ["Molten Core"] = { underground = true },
        ["Naxxramas"] = { haunted = true, city = true },
        ["Onyxia's Lair"] = { underground = true },
        ["Ragefire Chasm"] = { underground = true },
        ["Razorfen Downs"] = { wasteland = true, haunted = true, city = true },
        ["Razorfen Kraul"] = { wasteland = true, city = true },
        ["Ruins of Ahn'Qiraj"] = { desert = true, city = true },
        ["Ruins of Lordaeron"] = { wasteland = true, haunted = true, city = true },
        ["Scarlet Monastery"] = { haunted = true, city = true },
        ["Scholomance"] = { haunted = true, city = true },
        ["Shadowfang Keep"] = { forest = true, haunted = true, city = true },
        ["The Shaper's Terrace"] = { forest = true, marsh = true },
        ["The Stockade"] = { underground = true, city = true },
        ["Stratholme"] = { wasteland = true, haunted = true, city = true },
        ["Ahn'Qiraj"] = { desert = true, city = true },
        ["Ahn'Qiraj Temple"] = { desert = true, city = true },
        ["Temple of Ahn'Qiraj"] = { desert = true, city = true },
        ["The Temple of Atal'Hakkar"] = { marsh = true, haunted = true, city = true },
        ["Uldaman"] = { desert = true, underground = true, city = true },
        ["Wailing Caverns"] = { marsh = true, underground = true },
        ["Zul'Farrak"] = { wasteland = true, desert = true, haunted = true, city = true },
        ["Zul'Gurub"] = { forest = true, haunted = true, city = true },
    },
}

local data = ForeverGearSwitcherZoneData
data.locationGroups = {
    { key = "alteracValley", label = "Alterac Valley" },
    { key = "battlegrounds", label = "Battlegrounds" },
    { key = "plaguelands", label = "Plaguelands and dungeons" },
    { key = "caerDarrow", label = "Caer Darrow" },
}
data.raids = {
    { key = "barrowDeeps", label = "Barrow Deeps", aliases = { "The Barrow Deeps" } },
    { key = "blackwingLair", label = "Blackwing Lair" },
    { key = "hyjalSummit", label = "Hyjal Summit" },
    { key = "moltenCore", label = "Molten Core" },
    { key = "naxxramas", label = "Naxxramas" },
    { key = "onyxiasLair", label = "Onyxia's Lair" },
    { key = "ruinsOfAhnQiraj", label = "Ruins of Ahn'Qiraj" },
    { key = "templeOfAhnQiraj", label = "Temple of Ahn'Qiraj", aliases = { "Ahn'Qiraj", "Ahn'Qiraj Temple" } },
    { key = "zulGurub", label = "Zul'Gurub" },
}
for _, raid in ipairs(data.raids) do
    data.locationGroups[#data.locationGroups + 1] = raid
    data.biomeZones[raid.label][raid.key] = true
    for _, alias in ipairs(raid.aliases or {}) do
        data.biomeZones[alias][raid.key] = true
    end
end
data.defaultLocationGroups = {}
for _, group in ipairs(data.locationGroups) do data.defaultLocationGroups[group.key] = true end
for _, zone in ipairs({ "Alterac Valley", "Arathi Basin", "Darkspear Islands", "Warsong Gulch" }) do
    data.biomeZones[zone].battlegrounds = true
end
data.biomeZones["Alterac Valley"].alteracValley = true
for _, zone in ipairs({ "Eastern Plaguelands", "Western Plaguelands", "Scholomance", "Stratholme", "Naxxramas" }) do
    data.biomeZones[zone].plaguelands = true
end
data.biomeZones["Caer Darrow"] = { caerDarrow = true }
