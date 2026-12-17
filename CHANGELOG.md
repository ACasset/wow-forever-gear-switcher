# Changelog

## 1.2.0

- Attach the gear button to the minimap by default. Switch to floating mode to reuse the saved position and lock state. Middle-clicking now updates the open settings window immediately.
- Show icons, names, or both in the quick set list. Remove its Settings button; right-click the gear button instead.
- Remove the Default rule, which the spec rules made unreachable. Saved Default rule sets are cleared automatically.
- Replace unsupported settings glyphs with native menu controls and textures.
- Drag and drop rules and equipment sets to reorder them.
- Replace the three zone text fields with a zone picker and per-zone biome editor. Existing zone selections and custom biome additions migrate automatically.
- Include all 97 classified locations and the biome item IDs from the [WoW Forever guide](https://wowforever.be/fr/guides/biomes/). Support all ten biomes, overlapping memberships, and recognized subzones.
- Fix **Primary spec** and **Secondary spec** rules never matching in WoW Forever. The client exposes the active spec only through `C_SpecializationInfo.GetActiveSpecGroup()`.

## 1.1.0

- Add desert-zone and battleground gear suggestions, including Darkspear Islands.
- Move biome and zone-specific item catalogues into `ForeverGearSwitcher/ZoneData.lua`.
- Add prioritized Primary spec and Secondary spec rules and per-rule suggestion behavior.
- Add configurable floating gear list controls and set ordering.

## 1.0.0

- Initial release
