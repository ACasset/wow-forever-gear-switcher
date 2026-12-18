# Forever Gear Switcher

**Automatically switch your Blizzard Equipment Manager sets when your situation changes.**

Forever Gear Switcher equips a saved gear set while swimming, mounted, or in a particular biome or zone. Choose automatic switching or suggestions for each rule, or switch manually from the minimap or floating button.

## Features

- Choose one swimming set and one mounted set, shared across specs
- Choose **Default gear** and enable biome matching per spec, and copy primary settings with one click
- Hide the secondary spec column on characters without dual specialization
- Assign sets to biomes, battlegrounds, Alterac Valley, the Plaguelands and associated dungeons, or your own location groups
- Search locations by name and distinguish whole zones from subzones
- Reorder rules and quick sets with a visible insertion line
- Choose automatic or confirmation-popup behavior globally or per rule
- Fall back to your active spec's **Default gear** when nothing else matches
- See the equipped set with its rule and the suggested set under the settings title and in either button's tooltip
- Hover over the round minimap button or floating button for the addon version
- Show icons, names, or both in an outlined quick list and optionally keep it open after equipping
- Show or hide the minimap and floating buttons independently, and move or resize the unlocked floating button
- Suggest sets containing items that match the current zone or biome
- Recognize battleground insignias in Alterac Valley, Arathi Basin, Darkspear Islands, and Warsong Gulch

## Quick Start

1. Create your equipment sets in Blizzard's Equipment Manager.
2. Type `/fgs` to open Forever Gear Switcher.
3. On **Rules**, choose shared sets for swimming and mounting, and **Default gear** for each spec. On dual-spec characters, click the duplicate icon to copy a primary setting.
4. Use **None** to leave a rule without an assigned set for that spec.
5. Click **Edit biome sets** to assign sets to biomes and location groups.
6. Enable automatic switching.

Rules are checked in displayed order, so the first match wins. Drag a rule name to the insertion line to change priority. **Default gear** applies when no other rule matches. Under its title, the settings window shows the equipped set with the rule that selected it and the suggested set on every tab.

Settings from earlier versions migrate automatically. A swimming or mounted rule uses the old primary set if assigned, or the secondary set otherwise. Previous custom zone selections and their set become an **Imported locations** group.

The addon leaves your current gear unchanged if no rule matches and does not automatically remember or restore previous gear. Repeated notifications on battleground entry won't trigger duplicate gear requests. If a set cannot be equipped, use **Retry** after checking its name and the required items.

## Suggestions

Enable **Suggest set changes (show a popup)** to confirm a matching gear change. Each rule offers **Global behavior**, **Override: suggest**, or **Override: auto-equip**. The popup disappears as soon as combat starts or settings open. The addon rechecks the current match once combat ends and settings are closed.

**Dismiss** keeps your gear and suppresses that rule's suggestion for the set until you leave the zone or click **Retry**. Combat can hide an unanswered popup, but won't bring back a dismissed one. **Equip** switches once. **Auto-equip** switches now and, if successful, sets **Override: auto-equip** on the matching rule. Per-set exceptions on **Quick sets** remain separate.

Open **Biomes & zones** to see terrain biomes and the **Alterac Valley**, **Battlegrounds**, and **Plaguelands and dungeons** groups. Use **New location group** to create your own. Select a group to assign an equipment set, then search and check its zones or subzones. **Restore default zones** resets membership for the selected built-in entry.

**Specific biomes** uses the first matching location group's set, then the first matching terrain biome's set. Otherwise, the addon checks saved sets for matching biome and zone items, including Alterac Valley insignias and Argent Dawn trinkets. Set **Specific biomes** to **Off** for a spec to skip it.

## Quick Gear Button

Choose which gear buttons to show on **Quick sets**. Drag the minimap button around the map, or middle-click the floating button to unlock it, then drag to move it or use its lower-right grip to resize it. Left-click either button to see your sets or right-click to open settings. You can still use `/fgs` if both buttons are hidden. **Quick sets** also controls the list order, display, and whether the list stays open after equipping.

## Combat

Gear cannot be changed during combat. Forever Gear Switcher applies the set that currently matches after combat ends. It does not replay outdated changes or queue manual selections made during combat.

## Compatibility

Forever Gear Switcher is designed for WoW: Forever and targets interface version `16001`.

## Release Downloads

When a pull request is merged, the **Tag merged version** workflow reads `## Version` from `ForeverGearSwitcher/ForeverGearSwitcher.toc` and creates the lightweight tag `v<version>` at the merge commit unless that tag already exists. Tags pushed with your own credentials build `ForeverGearSwitcher-<tag>.zip`, containing only the `ForeverGearSwitcher/` addon folder; workflow-created tags do not trigger packaging. Download the ZIP from the **Package addon** GitHub Actions run's artifacts.
