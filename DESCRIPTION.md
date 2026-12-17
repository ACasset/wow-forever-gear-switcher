# Forever Gear Switcher

**Automatically switch your Blizzard Equipment Manager sets when your situation changes.**

Forever Gear Switcher equips a saved gear set while swimming or mounted and can also change gear when you enter selected zones or activate a talent group. Choose automatic switching or suggestions for each rule, or switch manually from the minimap.

## Features

- Switch equipment sets while swimming or mounted
- Select locations for **Specific biomes** and customize their biome types on a dedicated tab
- Drag and drop rules to prioritize them, including Primary spec and Secondary spec
- Choose automatic or confirmation-popup behavior globally or per rule
- Fall back to your active spec's set when nothing else matches
- Hover over the round minimap button or floating button for the addon version and why a set matches
- Show icons, names, or both in a compact quick list and optionally keep it open after equipping
- Save button positions, lock state and preferences per character
- Suggest sets containing items that match the current zone or biome
- Recognize battleground insignias in Alterac Valley, Arathi Basin, Darkspear Islands, and Warsong Gulch

## Quick Start

1. Create your equipment sets in Blizzard's Equipment Manager.
2. Type `/fgs` to open Forever Gear Switcher.
3. On **Rules**, choose an equipment set for swimming, mounting, specific biomes, or a talent group.
4. Use **None** to leave a rule without an assigned set.
5. Enable automatic switching.

Rules are checked in displayed order, so the first match wins. Drag a rule name onto another row to change priority. The top left of the settings window explains the current match on every tab.

The addon leaves your current gear unchanged if no rule matches and does not automatically remember or restore previous gear. Repeated notifications on battleground entry won't trigger duplicate gear requests. If a set cannot be equipped, use **Retry** after checking its name and the required items.

## Suggestions

Enable **Suggest set changes (show a popup)** to confirm a matching gear change. Rules can inherit this setting or override it individually with **Default**, **Suggest**, or **Auto**. The popup disappears as soon as combat starts or settings open. The addon rechecks the current match once combat ends and settings are closed.

**Dismiss** keeps your gear. **Equip** switches once. **Auto-equip** switches now and skips future prompts for that set alone, across all rules on this character. Uncheck the set on **Quick sets** to restore its normal rule behavior.

Click **Edit zones** on the **Specific biomes** row to open **Zones and biomes**. Check locations in the compact list on the left to assign the rule's set. Click a name to edit its biome types on the right, or use **Restore default zone biomes** for that location. The picker includes all 97 locations classified in the [WoW Forever guide](https://wowforever.be/fr/guides/biomes/), plus Barrow Deeps and Hyjal Summit. Your previous zone entries are imported automatically.

The **Specific biomes** set takes priority for checked locations. Otherwise, even with **None** selected, the addon checks saved sets for matching biome and zone items. Recognized subzones such as Booty Bay have their own biomes.

## Quick Gear Button

Drag the button around the minimap or switch to floating mode on the **Quick sets** tab. Middle-click the floating button to lock or unlock it; settings update immediately. Left-click either button to see your sets, click a set to equip it, or right-click the button to open settings. On **Quick sets**, drag sets into your preferred order, choose icons, names, or both, and enable **Keep set list open after equipping** if you want the list to stay open.

## Combat

Gear cannot be changed during combat. Forever Gear Switcher applies the set that currently matches after combat ends. It does not replay outdated changes or queue manual selections made during combat.

## Compatibility

Forever Gear Switcher is designed for WoW: Forever and targets interface version `16001`.

## Release Downloads

Each pushed Git tag builds `ForeverGearSwitcher-<tag>.zip`, containing only the `ForeverGearSwitcher/` addon folder. Download it from the **Package addon** GitHub Actions run's artifacts.
