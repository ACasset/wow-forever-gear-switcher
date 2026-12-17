# Changelog

## Unreleased

- Add a GitHub Actions workflow triggered by pushed tags to package only the `ForeverGearSwitcher/` folder as `ForeverGearSwitcher-<tag>.zip` and upload it as a downloadable artifact.
- Correct release documentation to describe tag-based packaging without CurseForge publishing.

## 1.2.1

- Prevent repeated gear requests when battleground entry or equipment changes send multiple notifications for the same match.
- Replace overlapping settings windows with **Rules**, **Zones and biomes**, and **Quick sets** tabs. Keep the quick list above the settings and suggestion controls.
- Rename the **Zone** rule to **Specific biomes** without changing saved assignments or priorities. Compact the zone list and rename the reset button to **Restore default zone biomes**.
- Make the quick list and set-order rows more compact. Add **Keep set list open after equipping**, off by default.
- Give the minimap button a round icon and border. Both button tooltips show the installed version and the same explanation of the matching set as the settings header.
- Hide **Suggested gear change** immediately when combat starts or settings open. Recheck the current match when combat ends or settings close.
- Move **Dismiss** to the left and **Equip** to the right. Choose **Auto-equip** in the middle to equip now and skip future prompts for that set. Manage these per-character choices on **Quick sets**.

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
