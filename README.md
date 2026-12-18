# Forever Gear Switcher

A lightweight World of Warcraft: Forever addon that switches Blizzard Equipment Manager sets when you swim, mount, change talent groups, or enter a zone or biome.

## Install

Copy the `ForeverGearSwitcher` folder into your Forever client's `Interface/AddOns` folder, so that `ForeverGearSwitcher.toc` is directly inside `Interface/AddOns/ForeverGearSwitcher`. Restart the game and enable the addon on the character selection screen. The addon targets Forever interface version 16001.

## Configure

1. Create equipment sets in the game's Equipment Manager first.
2. Type `/fgs` or right-click either gear button to open settings. On **Rules**, choose one set for **Swimming** and one for **Mounted**; each applies to both specs. **Default gear** and **Specific biomes** still have separate spec settings. Click the duplicate icon to copy the primary value to the secondary column, which is hidden until the character learns dual specialization.
3. Choose **Default gear** for each spec to cover everyday play, then enable automatic switching.
4. Click **Edit biome sets** to open **Biomes & zones** and assign sets to biomes or location groups.

Under the title, every tab shows the equipped set with the rule that selected it, and the suggested set with its rule. Sets chosen from the quick list say so. For sets equipped elsewhere, the line shows the first rule assigned to them. The gear button's tooltip shows the same two lines.

The first matching rule wins. Drag a rule name to the insertion line to change its priority. **Default gear** always applies last, when no rule above it matches. **None** skips the rule or spec setting. Set **Specific biomes** to **Biome sets** or **Off** for each spec. If nothing matches, the addon leaves your current gear alone rather than restoring previous gear.

Settings migrate automatically. If you had different swimming or mounted sets per spec, the primary choice becomes the shared set; if the primary choice was empty, the secondary choice is used. Old spec rules become **Default gear**, and existing custom-zone selections and their set become an **Imported locations** group.

Equipment cannot be switched during combat. The addon applies the currently matching set after combat ends, rather than replaying old changes. Duplicate notifications during battleground entry or a gear swap do not repeat the same request. If a set is missing or cannot be equipped, check its name and items in your bags, then click **Retry**. Renaming or deleting an equipment set requires selecting it again. The addon polls swimming and mounting twice per second.

## Quick gear button

Use **Show minimap button** and **Show floating button** on **Quick sets** to show either, both, or neither. You can always reopen settings with `/fgs`. Drag the round button around the minimap. Middle-click the floating button or use **Lock floating button** to unlock it, then drag its body to move it or its lower-right grip to resize it. Visibility, positions, and size are saved per character. Existing profiles keep the button they previously used. Hover over either button for the addon version and the equipped and suggested sets.

Left-click either button to open or close the outlined quick list. On **Quick sets**, choose **Icons only**, **Names only**, or **Icons and names** and a preferred direction. The list flips or wraps near screen edges. **Show set icons in set menus** on **Rules** controls the set dropdowns separately.

Click a set to equip it. The list closes by default; enable **Keep set list open after equipping** to leave it open. Manual selection is unavailable in combat and is not queued. Drag sets to the insertion line on **Quick sets** to reorder them. This also changes which matching set wins for biome and zone items, but doesn't reorder Blizzard's Equipment Manager.

## Biome and zone-item suggestions

**Biomes & zones** lists the ten terrain biomes and three built-in location groups: **Alterac Valley** (for its faction insignias), **Battlegrounds**, and **Plaguelands and dungeons** (Eastern and Western Plaguelands, Scholomance, Stratholme, and Naxxramas, for Argent Dawn trinkets). Each entry shows its equipment set and whether it applies where you are.

Click **New location group**, type a name, and press Enter. Choose an **Equipment set**, then check the zones or subzones it should cover. Use **Search zones** to filter by name. Rows label whole zones (including instances) and subzones separately; legacy names without a known type are marked **Unclassified**. The list includes locations from the [WoW Forever biome guide](https://wowforever.be/fr/guides/biomes/), Barrow Deeps, Hyjal Summit, and locations you visit. **Restore default zones** resets membership for the selected built-in entry.

**Specific biomes** picks the first of these that applies:

1. The first matching location group's set. Custom groups come first, then Alterac Valley, Battlegrounds, and Plaguelands and dungeons. Selecting a whole zone covers its subzones.
2. The set of the first matching terrain biome.
3. A saved set containing an item for your location's biomes, or a zone-specific item such as an Alterac Valley insignia or an Argent Dawn trinket.

Recognized subzones such as Gadgetzan, and subzones you add to a biome, use their own biomes instead of their zone's.

Use **Suggest set changes (show a popup)** as the default behavior, then choose **Global behavior**, **Override: suggest**, or **Override: auto-equip** for each rule. The popup identifies the trigger and, for item matches, names the item, location, and applicable biome.

**Dismiss** leaves your gear unchanged and suppresses that set's suggestion for the matching rule until you leave the zone or click **Retry**. Other suggestions can still appear. **Equip** switches once. **Auto-equip** switches now and, if successful, sets **Override: auto-equip** on the matching rule. This applies to future matches for that rule, even if they select a different set. Separately, a checked set on **Quick sets** skips prompts across all rules.

Entering combat or opening settings immediately hides the popup. An unanswered suggestion can return after combat if it still matches, but a dismissed suggestion stays hidden. Manual choices from the gear button always equip immediately outside combat.

Names must match the client's zone text. The guide uses English names; the picker also includes your current zone and subzone and automatically imports previous zone names and comma-separated additions, including localized names. The catalogue in `ForeverGearSwitcher/ZoneData.lua` uses the guide's linked biome item IDs, not every possible item variant.

## Local checks

Run `lua5.1 tests/gear_switcher.lua` from the repository root to exercise the addon with mocked game APIs.

## Release packaging

Push a tag to run the **Package addon** GitHub Actions workflow:

```sh
git tag v1.4.0
git push origin v1.4.0
```

When a pull request is merged, the **Tag merged version** workflow reads `## Version` from `ForeverGearSwitcher/ForeverGearSwitcher.toc` and creates the lightweight tag `v<version>` at the merge commit. If that tag already exists, it is left unchanged. Tags created by this workflow's `GITHUB_TOKEN` do not trigger the packaging workflow; push a tag using your own credentials to run it.

Tags pushed with your own credentials create a workflow artifact named `ForeverGearSwitcher-<tag>` containing `ForeverGearSwitcher-<tag>.zip`. For example, `v1.4.0` produces `ForeverGearSwitcher-v1.4.0.zip`. Download the installable ZIP from the workflow run's artifacts. It contains only the `ForeverGearSwitcher/` addon folder. No publishing credentials are required. Tags containing `/` cannot be used as ZIP filenames.

To build an installable ZIP locally using the checked-in TOC version, run this from the repository root:

```sh
zip -r -X ForeverGearSwitcher-1.4.0.zip ForeverGearSwitcher
```