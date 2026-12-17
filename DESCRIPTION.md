# Forever Gear Switcher

**Automatically switch your Blizzard Equipment Manager sets when your situation changes.**

Forever Gear Switcher equips a saved gear set while swimming or mounted and can also change gear in each biome or selected zone, with separate choices for each talent group. Choose automatic switching or suggestions for each rule, or switch manually from the minimap.

## Features

- Switch equipment sets while swimming or mounted
- Choose a set per rule for your **Primary spec** and **Secondary spec** in one table, and copy the primary choice with one click
- Hide the secondary spec column on characters without dual specialization
- Choose a set for each biome and customize its zones on a biome-first tab
- Drag and drop rules to prioritize them
- Choose automatic or confirmation-popup behavior globally or per rule
- Fall back to your active spec's **Default gear** when nothing else matches
- See the equipped set with its rule and the suggested set under the settings title and in the minimap button tooltip
- Hover over the round minimap button or floating button for the addon version
- Show icons, names, or both in a compact quick list and optionally keep it open after equipping
- Save button positions, lock state and preferences per character
- Suggest sets containing items that match the current zone or biome
- Recognize battleground insignias in Alterac Valley, Arathi Basin, Darkspear Islands, and Warsong Gulch

## Quick Start

1. Create your equipment sets in Blizzard's Equipment Manager.
2. Type `/fgs` to open Forever Gear Switcher.
3. On **Rules**, choose equipment sets for swimming, mounting, and **Default gear** in the **Primary spec** column. If the character has dual specialization, fill the **Secondary spec** column or click the duplicate icon to copy the primary choice.
4. Use **None** to leave a rule without an assigned set for that spec.
5. Click **Edit biome sets** to choose a set for each biome.
6. Enable automatic switching.

Rules are checked in displayed order, so the first match wins. Drag a rule name onto another row to change priority. **Default gear** applies when no other rule matches. Under its title, the settings window shows the equipped set with the rule that selected it and the suggested set on every tab.

Settings from earlier versions migrate automatically without changing which set each situation selects.

The addon leaves your current gear unchanged if no rule matches and does not automatically remember or restore previous gear. Repeated notifications on battleground entry won't trigger duplicate gear requests. If a set cannot be equipped, use **Retry** after checking its name and the required items.

## Suggestions

Enable **Suggest set changes (show a popup)** to confirm a matching gear change. Rules can inherit this setting or override it individually with **Default**, **Suggest**, or **Auto**. The popup disappears as soon as combat starts or settings open. The addon rechecks the current match once combat ends and settings are closed.

**Dismiss** keeps your gear. A dismissed **Specific biomes** suggestion stays hidden until you leave the zone; **Retry** brings it back. **Equip** switches once. **Auto-equip** switches now and skips future prompts for that set alone, across all rules on this character. Uncheck the set on **Quick sets** to restore its normal rule behavior.

Open **Biomes** to see the ten biomes and **Custom zones** on the left, with markers for the ones that apply where you are. Select one to choose its suggested set and check or uncheck the zones it contains. **Restore default zones** resets just that biome. The list includes all 97 locations classified in the [WoW Forever guide](https://wowforever.be/fr/guides/biomes/), plus Barrow Deeps, Hyjal Summit, and your current zone and subzone. Your previous zone entries and their set move to **Custom zones** automatically.

**Specific biomes** uses the **Custom zones** set first, then the set of the first matching biome. Otherwise, the addon checks saved sets for matching biome and zone items. Recognized subzones such as Booty Bay have their own biomes. Set **Specific biomes** to **Off** for a spec to skip it.

## Quick Gear Button

Drag the button around the edge of the minimap or switch to floating mode on the **Quick sets** tab. Middle-click the floating button to lock or unlock it; settings update immediately. Left-click either button to see your sets, click a set to equip it, or right-click the button to open settings. On **Quick sets**, drag sets into your preferred order, choose icons, names, or both, and enable **Keep set list open after equipping** if you want the list to stay open.

## Combat

Gear cannot be changed during combat. Forever Gear Switcher applies the set that currently matches after combat ends. It does not replay outdated changes or queue manual selections made during combat.

## Compatibility

Forever Gear Switcher is designed for WoW: Forever and targets interface version `16001`.

## Release Downloads

Each pushed Git tag builds `ForeverGearSwitcher-<tag>.zip`, containing only the `ForeverGearSwitcher/` addon folder. Download it from the **Package addon** GitHub Actions run's artifacts.
