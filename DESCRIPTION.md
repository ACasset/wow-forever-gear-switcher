# Forever Gear Switcher

**Automatically switch your Blizzard Equipment Manager sets when your situation changes.**

Forever Gear Switcher equips a saved gear set while swimming or mounted and can also change gear when you enter selected zones or activate a talent group. It provides rule priorities, per-rule automatic or suggested switching, and a floating gear menu for quick manual switching.

## Features

- Switch equipment sets while swimming or mounted
- Equip gear based on the exact, localized main-zone name
- Create prioritized rules, including Primary spec and Secondary spec
- Choose automatic or confirmation-popup behavior globally or per rule
- Return to a default set when no rule matches
- Open a floating gear menu for quick manual switching
- Show equipment set icons in menus and customize the floating set list
- Keep the floating button position and lock state per character
- Suggest biome and zone-specific gear for selected zones
- Recognize battleground insignias in Alterac Valley, Arathi Basin, Darkspear Islands, and Warsong Gulch

## Quick Start

1. Create your equipment sets in Blizzard's Equipment Manager.
2. Type `/fgs` to open Forever Gear Switcher.
3. Choose an equipment set for swimming, mounting, a zone, or a talent group.
4. Use **None** to skip a rule.
5. Enable automatic switching.

Rules are checked in displayed order, so the first matching rule wins. You can change rule priority with the up/down arrows.

The addon leaves your current gear unchanged if no rule matches and does not automatically remember or restore previous gear. If a set cannot be equipped, use **Retry** after checking its name and the required items.

## Suggestions

Enable **Suggest set changes (show a popup)** to confirm a matching gear change. Rules can inherit this setting or override it individually with **Default**, **Suggest**, or **Auto**. **Equip** applies the suggested set; **Dismiss** leaves your gear unchanged. Suggestions wait until combat ends.

Zone matching uses the exact localized main-zone name returned by the client. The starter item catalogue is maintained in `ForeverGearSwitcher/ZoneData.lua`.

## Floating Gear Button

The floating button displays your Equipment Manager sets. Left-click to open the set list, click a set to equip it, or use the settings icon to configure the addon. The button and lock state are saved per character.

## Combat

Gear cannot be changed during combat. Forever Gear Switcher applies the set that currently matches after combat ends. It does not replay outdated changes or queue manual selections made during combat.

## Compatibility

Forever Gear Switcher is designed for WoW: Forever and targets interface version `16001`.
