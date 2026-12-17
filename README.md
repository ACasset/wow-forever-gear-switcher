# Forever Gear Switcher

A lightweight World of Warcraft: Forever addon that switches Blizzard Equipment Manager sets when you swim, mount, or enter a chosen zone.

## Install

Copy the `ForeverGearSwitcher` folder into your Forever client's `Interface/AddOns` folder, so that `ForeverGearSwitcher.toc` is directly inside `Interface/AddOns/ForeverGearSwitcher`. Restart the game and enable the addon on the character selection screen. The addon targets Forever interface version 16001.

## Configure

1. Create equipment sets in the game's Equipment Manager first.
2. Type `/fgs` to open the window. Use each dropdown to choose an equipment set or **None**.
3. Optionally enter the exact, localized main zone name shown by the game and press Enter. This matches the main zone, not subzones or terrain types.
4. Choose a default set if you want to return to it after leaving a condition, then enable automatic switching.

The first matching rule in the displayed order wins. Use the up/down arrows to change rule priority; the order is saved per character. A rule set to **None** is skipped. If no rule matches, current gear is left alone; the addon does not remember or restore your previous gear automatically.

Equipment cannot be switched during combat. The addon applies the currently matching set after combat ends, rather than replaying old changes. If a set is missing or cannot be equipped, check its name and items in your bags, then click **Retry**. Renaming or deleting an equipment set requires selecting it again. The addon checks swimming and mounting at most twice per second and does not continually retry a failed switch.

## Quick gear button

The floating button uses the native Equipment Manager gear icon. Left-click it to show all current Equipment Manager sets; select one to equip it. Open the menu again after adding, renaming, or deleting a set to refresh the list. Manual selection is unavailable in combat and is not queued. Automatic rules can equip another set when conditions change.

The button starts locked. Right-click it to unlock or lock it, and drag it with the left mouse button while unlocked. Its position and lock state are saved per character.

Enable **Show equipment set icons in menus** in `/fgs` to show saved set icons in both the rule dropdowns and floating button menu.

## Biome gear suggestions

The addon includes a small starter catalogue for Forest/Grassland and Wasteland areas. It checks the item IDs in saved Equipment Manager sets, then recommends a set containing a matching item when you enter a seeded zone. The starter trinkets are Rune of the Guard Captain (19120) and Jewel of the Guard Captain (270225) for Forest/Grassland, and Wastewanderer Rations (277950) for Wasteland. Seeded zones include Elwynn Forest, Ashenvale, Mulgore, Westfall, Redridge Mountains, Badlands, Blasted Lands, Desolace, Durotar, and Silithus.

In `/fgs`, enable **Suggest set changes (show a popup)** to confirm a matching gear change instead of having automatic rules equip it immediately. The popup identifies the trigger (for example, “Equip [set] while mounted?”); biome suggestions name the matching biome and item. Equip applies the suggested set; Dismiss leaves your gear unchanged. The setting affects automatic and biome-driven changes, not manual choices from the gear button. Suggestions are deferred during combat. With suggestions off, matching sets are equipped automatically as usual.

Zone matching uses the exact localized main-zone name returned by the client. Add other zone names, separated by commas, in the Forest/Grassland or Wasteland fields. Item detection uses an intentionally small starter item-ID catalogue; it is not a full database of every conditional item. Unknown items and zones aren't guessed, and adding more item IDs/biome tags requires extending that catalogue.