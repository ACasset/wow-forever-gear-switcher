# Forever Gear Switcher

**Automatically switch your Blizzard Equipment Manager sets when your situation changes.**

Forever Gear Switcher equips a saved gear set while you swim or mount and can also change gear when you enter selected zones. It gives you one place to set priorities, test your rules, and quickly equip a set without opening the Equipment Manager.

## Features

- Switch equipment sets while swimming or mounted
- Equip gear based on the exact, localized main-zone name
- Create rule priorities with up/down controls
- Return to a default set when no rule matches
- Open a floating gear menu for quick manual switching
- Show equipment set icons in menus
- Keep the floating button position and lock state per character
- Suggest matching gear through a confirmation popup
- Suggest biome gear for selected Forest/Grassland and Wasteland zones

## Quick Start

1. Create your equipment sets in Blizzard's Equipment Manager.
2. Type `/fgs` to open Forever Gear Switcher.
3. Choose an equipment set for swimming, mounting, or a zone.
4. Use **None** to skip a rule.
5. Enable automatic switching.

Rules are checked in displayed order, so the first matching rule wins. You can change rule priority with the up/down arrows.

The addon leaves your current gear unchanged if no rule matches and does not automatically remember or restore previous gear. If a set cannot be equipped, use **Retry** after checking its name and the required items.

## Floating Gear Button

The floating button shows all of your current Equipment Manager sets.

- **Left-click:** Open the gear menu
- **Right-click:** Lock or unlock the button
- **Drag:** Move it while it is unlocked

The button and lock state are saved per character. Add, rename, or delete an Equipment Manager set, then reopen the menu to refresh the list.

## Combat

Gear cannot be changed during combat. Forever Gear Switcher applies the set that currently matches after combat ends. It does not replay outdated changes or queue manual selections made during combat.

## Optional Biome Suggestions

Forever Gear Switcher includes starter gear suggestions for selected Forest/Grassland and Wasteland zones. Enable **Suggest set changes (show a popup)** in `/fgs` to confirm a change before it is equipped.

The popup identifies the trigger and, for biome suggestions, names the matching biome and item. **Equip** applies the suggested set; **Dismiss** leaves your gear unchanged.

Suggestions wait until combat ends. When suggestions are turned off, matching sets are equipped automatically as usual.

## Commands

- `/fgs` - Open the settings window

## Compatibility

Forever Gear Switcher is designed for WoW: Forever and targets interface version `16001`.
