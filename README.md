# Forever Gear Switcher

A lightweight World of Warcraft: Forever addon that switches Blizzard Equipment Manager sets when you swim, mount, or enter a chosen zone.

## Install

Copy the `ForeverGearSwitcher` folder into your Forever client's `Interface/AddOns` folder, so that `ForeverGearSwitcher.toc` is directly inside `Interface/AddOns/ForeverGearSwitcher`. Restart the game and enable the addon on the character selection screen. The addon targets Forever interface version 16001.

## Configure

1. Create equipment sets in the game's Equipment Manager first.
2. Type `/fgs` to open the window. Click each set button to cycle through available sets and **None**.
3. Optionally enter the exact, localized main zone name shown by the game and press Enter. This matches the main zone, not subzones or terrain types.
4. Choose a default set if you want to return to it after leaving a condition, then enable automatic switching.

The first configured matching rule wins: swimming, mounted, zone, then default. A rule set to **None** is skipped. If no rule matches, current gear is left alone; the addon does not remember or restore your previous gear automatically. Settings are saved per character.

Equipment cannot be switched during combat. The addon applies the currently matching set after combat ends, rather than replaying old changes. If a set is missing or cannot be equipped, check its name and items in your bags, then click **Retry**. Renaming or deleting an equipment set requires selecting it again. The addon checks swimming and mounting at most twice per second and does not continually retry a failed switch.