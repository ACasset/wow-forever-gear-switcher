# Forever Gear Switcher

**Automatically switch your Blizzard Equipment Manager sets when your situation changes.**

Forever Gear Switcher equips a saved gear set while swimming or mounted and can also change gear when you enter selected zones or activate a talent group. Choose automatic switching or suggestions for each rule, or switch manually from the minimap.

## Features

- Switch equipment sets while swimming or mounted
- Select multiple locations for the Zone rule and customize their biome memberships
- Drag and drop rules to prioritize them, including Primary spec and Secondary spec
- Choose automatic or confirmation-popup behavior globally or per rule
- Fall back to your active spec's set when nothing else matches
- Use a minimap or floating button for quick manual switching
- Show icons, names, or both and drag sets into your preferred order
- Save button positions, lock state and preferences per character
- Suggest biome and zone-specific gear for selected zones
- Recognize battleground insignias in Alterac Valley, Arathi Basin, Darkspear Islands, and Warsong Gulch

## Quick Start

1. Create your equipment sets in Blizzard's Equipment Manager.
2. Type `/fgs` to open Forever Gear Switcher.
3. Choose an equipment set for swimming, mounting, a zone, or a talent group.
4. Use **None** to skip a rule.
5. Enable automatic switching.

Rules are checked in displayed order, so the first match wins. Drag a rule name onto another row to change priority.

The addon leaves your current gear unchanged if no rule matches and does not automatically remember or restore previous gear. If a set cannot be equipped, use **Retry** after checking its name and the required items.

## Suggestions

Enable **Suggest set changes (show a popup)** to confirm a matching gear change. Rules can inherit this setting or override it individually with **Default**, **Suggest**, or **Auto**. **Equip** applies the suggested set; **Dismiss** leaves your gear unchanged. Suggestions wait until combat ends.

Open **Zones** to check locations for the Zone rule set. Click a location's name to edit or restore its biomes. The picker includes all 97 locations classified in the [WoW Forever guide](https://wowforever.be/fr/guides/biomes/), plus Barrow Deeps and Hyjal Summit. Your previous zone entries are imported automatically.

The selected Zone set takes priority. Otherwise, even with **None** selected, the addon checks saved sets for matching biome and zone items. Recognized subzones such as Booty Bay have their own biomes.

## Quick Gear Button

Drag the button around the minimap or switch to floating mode in `/fgs`. Middle-click the floating button to lock or unlock it; settings update immediately. Left-click either button to see your sets, click a set to equip it, or right-click the button to open settings. Choose icons, names, or both and use **Reorder quick set list** to drag sets into place.

## Combat

Gear cannot be changed during combat. Forever Gear Switcher applies the set that currently matches after combat ends. It does not replay outdated changes or queue manual selections made during combat.

## Compatibility

Forever Gear Switcher is designed for WoW: Forever and targets interface version `16001`.
