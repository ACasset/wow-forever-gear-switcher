# Forever Gear Switcher

A lightweight World of Warcraft: Forever addon that switches Blizzard Equipment Manager sets when you swim, mount, change talent groups, or enter a zone or biome.

## Install

Copy the `ForeverGearSwitcher` folder into your Forever client's `Interface/AddOns` folder, so that `ForeverGearSwitcher.toc` is directly inside `Interface/AddOns/ForeverGearSwitcher`. Restart the game and enable the addon on the character selection screen. The addon targets Forever interface version 16001.

## Configure

1. Create equipment sets in the game's Equipment Manager first.
2. Type `/fgs` or right-click the gear button to open settings. On **Rules**, use each dropdown to choose an equipment set or **None**.
3. Click **Edit zones** on the **Specific biomes** row to open the **Zones and biomes** tab. Check the locations where you want that set. Click a location's name to edit its biome types separately.
4. Choose sets for **Primary spec** and **Secondary spec** to cover everyday play, then enable automatic switching.

The top left of every tab shows which set matches and why. The first matching rule wins. Drag a rule name onto another row to change its priority. Each rule can inherit the global suggestion setting or override it. **Primary spec** and **Secondary spec** use the active talent group, so one of them applies whenever no earlier rule matches. **None** skips a configured set, but **Specific biomes** can still match items. If no rule matches, the addon leaves your current gear alone rather than restoring previous gear.

Equipment cannot be switched during combat. The addon applies the currently matching set after combat ends, rather than replaying old changes. Duplicate notifications during battleground entry or a gear swap do not repeat the same request. If a set is missing or cannot be equipped, check its name and items in your bags, then click **Retry**. Renaming or deleting an equipment set requires selecting it again. The addon polls swimming and mounting twice per second.

## Quick gear button

Drag the round gear button around the minimap, or enable **Use floating button instead of minimap** on the **Quick sets** tab. Hover over either button for the installed addon version and the reason for the current set match. The floating button starts locked. Middle-click it or use **Lock floating button** to change the lock state, then drag while unlocked. The checkbox updates immediately. Both positions and your settings are saved per character.

Left-click either button to open or close the compact quick list. On **Quick sets**, choose **Icons only**, **Names only**, or **Icons and names** and a preferred direction. The list flips or wraps near screen edges. **Show set icons in rule menus** on **Rules** controls the rule dropdowns separately.

Click a set to equip it. The list closes by default; enable **Keep set list open after equipping** to leave it open. Manual selection is unavailable in combat and is not queued. Drag sets on **Quick sets** to reorder them. This also changes which matching set wins for biome and zone items, but doesn't reorder Blizzard's Equipment Manager.

## Biome and zone-item suggestions

**Zones and biomes** includes all 97 locations classified by the [WoW Forever biome guide](https://wowforever.be/fr/guides/biomes/), plus Barrow Deeps and Hyjal Summit, which have no published assignments yet. Any location can have zero or more of the ten biomes, including Volcanic. For example, Westfall starts with both Forest and Grassland and Wasteland. Changes apply immediately. **Restore default zone biomes** resets just the displayed location.

The configured **Specific biomes** set takes precedence for checked locations. Otherwise, the addon checks item IDs in saved sets, using the recognized subzone's biomes (for example, Gadgetzan) or the main zone's biomes. It also recognizes zone-specific items such as Alterac Valley insignias and Argent Dawn trinkets. Unchecking a zone only removes its explicit set assignment.

Use **Suggest set changes (show a popup)** as the default behavior for all rules, then override each rule with its **Default**, **Suggest**, or **Auto** button. The popup identifies the trigger (for example, “Equip [set] while mounted?”). For item matches, it names the item, location, and applicable biome.

**Dismiss** leaves your gear unchanged. **Equip** switches once. **Auto-equip** switches now and, if successful, skips future prompts for that set on this character, even when a rule says **Suggest**. Other sets still follow their rules. On **Quick sets**, check a set to skip prompts or uncheck it to use the normal rule again.

Entering combat or opening settings immediately hides the popup. When combat ends and settings are closed, the addon rechecks which set matches before prompting. Manual choices from the gear button always equip immediately outside combat.

Names must match the client's zone text. The guide uses English names; the picker also includes your current main zone and automatically imports previous zone names and comma-separated additions, including localized names. The catalogue in `ForeverGearSwitcher/ZoneData.lua` uses the guide's linked biome item IDs, not every possible item variant.

## Local checks

Run `lua5.1 tests/gear_switcher.lua` from the repository root to exercise the addon with mocked game APIs.

## Release packaging and CurseForge publishing

Push a tag to run the **Package and publish addon** GitHub Actions workflow:

```sh
git tag v1.2.1
git push origin v1.2.1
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

To build an installable ZIP locally using the checked-in TOC version, run this from the repository root:

```sh
zip -r -X ForeverGearSwitcher-1.2.1.zip ForeverGearSwitcher
```