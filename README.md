# Forever Gear Switcher

A lightweight World of Warcraft: Forever addon that switches Blizzard Equipment Manager sets when you swim, mount, or enter a chosen zone.

## Install

Copy the `ForeverGearSwitcher` folder into your Forever client's `Interface/AddOns` folder, so that `ForeverGearSwitcher.toc` is directly inside `Interface/AddOns/ForeverGearSwitcher`. Restart the game and enable the addon on the character selection screen. The addon targets Forever interface version 16001.

## Configure

1. Create equipment sets in the game's Equipment Manager first.
2. Type `/fgs` or right-click the floating gear button to open settings. Use each dropdown to choose an equipment set or **None**.
3. Optionally enter the exact, localized main zone name shown by the game and press Enter. This matches the main zone, not subzones or terrain types.
4. Choose a default set if you want to return to it after leaving a condition, then enable automatic switching.

The first matching rule in the displayed order wins. Use the up/down arrows to change rule priority; the order is saved per character. Each rule can inherit the global Ask/Auto setting or override it individually. **Primary spec** and **Secondary spec** rules use the active talent group and switch (or ask) when that group becomes active. A rule set to **None** is skipped. If no rule matches, current gear is left alone; the addon does not remember or restore your previous gear automatically.

Equipment cannot be switched during combat. The addon applies the currently matching set after combat ends, rather than replaying old changes. If a set is missing or cannot be equipped, check its name and items in your bags, then click **Retry**. Renaming or deleting an equipment set requires selecting it again. The addon checks swimming and mounting at most twice per second and does not continually retry a failed switch.

## Quick gear button

The floating button uses the native Equipment Manager gear icon. Left-click it to fan out the saved set icons in your chosen direction (up, down, left, or right); click a set to equip it or the settings icon to open configuration. Use **Reorder floating set list** in settings to change the addon's displayed order. This does not reorder Blizzard's own Equipment Manager panel. The list refreshes when equipment sets change. Manual selection is unavailable in combat and is not queued. Automatic rules can equip another set when conditions change.

The button starts locked. Middle-click it or use the lock checkbox in settings to unlock or lock it, then drag with the left mouse button while unlocked. Its position, lock state, list direction, and set order are saved per character.

Enable **Show equipment set icons in menus** in `/fgs` to show saved set icons in rule dropdowns. The floating set list always uses each set's saved icon.

## Biome and zone-item suggestions

The addon includes a starter catalogue for Forest/Grassland and Wasteland areas, including Tanaris and Thousand Needles, plus zone-specific items such as Stormpike/Frostwolf Insignias in Alterac Valley and Argent Dawn trinkets in the Plaguelands and related dungeons. PvP Insignias are also recognized in Alterac Valley, Arathi Basin, Darkspear Islands, and Warsong Gulch. It checks item IDs in saved Equipment Manager sets, then recommends a matching set when you enter a supported zone. Biome zone and item data, along with other zone-specific items, are maintained in `ForeverGearSwitcher/ZoneData.lua`.

Use **Suggest set changes (show a popup)** as the default behavior for all rules, then override each rule with its **Default**, **Suggest**, or **Auto** button. The popup identifies the trigger (for example, “Equip [set] while mounted?”); biome and zone-item suggestions name the matching item and zone. Equip applies the suggested set; Dismiss leaves your gear unchanged. Manual choices from the gear button always equip immediately. Suggestions are deferred during combat.

Zone matching uses the exact localized main-zone name returned by the client. Add other biome zone names, separated by commas, in the Forest/Grassland or Wasteland fields. Item detection uses an intentionally small starter item-ID catalogue; it is not a full database of every conditional item. Unknown items and zones aren't guessed, and adding more supported zones or item IDs requires extending `ForeverGearSwitcher/ZoneData.lua`.

## Release packaging and CurseForge publishing

Push a tag to run the **Package and publish addon** GitHub Actions workflow:

```sh
git tag v1.2.3
git push origin v1.2.3
```

Every pushed tag creates a workflow artifact named `ForeverGearSwitcher` containing `ForeverGearSwitcher.zip`. Download and extract the artifact to get the installable ZIP. The package contains only the `ForeverGearSwitcher/` addon folder, with its TOC version set to the exact tag (including a leading `v`, if present). The source TOC and interface version are not changed. Packaging works without CurseForge credentials.

To enable automatic publishing, create a CurseForge project and configure these under the GitHub repository's **Settings > Secrets and variables > Actions**:

| Kind | Name | Value |
| --- | --- | --- |
| Secret | `CURSEFORGE_API_TOKEN` | A CurseForge upload API token with access to the project. |
| Variable | `CURSEFORGE_PROJECT_ID` | The numeric CurseForge project ID. Setting this enables the publish job. |
| Variable | `CURSEFORGE_GAME_VERSIONS` | A JSON array of supported CurseForge game-version IDs, such as `[12345]` (example only; replace with actual IDs). |

Use the [CurseForge Upload API documentation](https://support.curseforge.com/en/support/solutions/articles/9000197321) and its game-versions endpoint (`https://wow.curseforge.com/api/game/versions`) to find valid IDs. These are CurseForge IDs, **not** TOC interface numbers. This addon targets WoW: Forever (`16001`); publishing is only possible if CurseForge accepts the project and has an appropriate supported game version. Do not select an unrelated version just to make the upload succeed.

When enabled, publishing uploads the same ZIP as a CurseForge `release`, using the exact tag as the display name. Every tag, including prerelease-looking tags, is published as a release. Missing or invalid publishing configuration fails the publish job, but the packaged artifact remains available. Leave `CURSEFORGE_PROJECT_ID` unset to keep packaging only. CurseForge moderation may delay public availability.

To build the same ZIP locally with Python 3:

```sh
python3 .github/scripts/package.py v1.2.3 dist/ForeverGearSwitcher.zip
```