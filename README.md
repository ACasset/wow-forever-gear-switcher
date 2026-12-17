# Forever Gear Switcher

A lightweight World of Warcraft: Forever addon that switches Blizzard Equipment Manager sets when you swim, mount, change talent groups, or enter a zone or biome.

## Install

Copy the `ForeverGearSwitcher` folder into your Forever client's `Interface/AddOns` folder, so that `ForeverGearSwitcher.toc` is directly inside `Interface/AddOns/ForeverGearSwitcher`. Restart the game and enable the addon on the character selection screen. The addon targets Forever interface version 16001.

## Configure

1. Create equipment sets in the game's Equipment Manager first.
2. Type `/fgs` or right-click the gear button to open settings. On **Rules**, each rule has a **Primary spec** and a **Secondary spec** cell. Use each dropdown to choose an equipment set or **None**. Click the duplicate icon in a secondary cell to copy the primary value. The secondary column is hidden until the character learns dual specialization.
3. Choose **Default gear** for each spec to cover everyday play, then enable automatic switching.
4. Click **Edit biome sets** to open the **Biomes** tab and choose a set for each biome.

Under the title, every tab shows the equipped set with the rule that selected it, and the suggested set with its rule. Sets chosen from the quick list say so. For sets equipped elsewhere, the line shows the first rule assigned to them. The gear button's tooltip shows the same two lines.

The first matching rule wins. Drag a rule name onto another row to change its priority. **Default gear** always applies last, when no rule above it matches. Each rule can inherit the global suggestion setting or override it. **None** skips a rule for that spec. Set **Specific biomes** to **Biome sets** or **Off** for each spec. If nothing matches, the addon leaves your current gear alone rather than restoring previous gear.

Settings from 1.2 migrate automatically without changing which set each situation selects. Primary spec and Secondary spec sets move to **Default gear**. Other rule sets apply to both specs, unless a higher spec rule previously made them unreachable. The **Specific biomes** set and its checked zones move to **Custom zones**.

Equipment cannot be switched during combat. The addon applies the currently matching set after combat ends, rather than replaying old changes. Duplicate notifications during battleground entry or a gear swap do not repeat the same request. If a set is missing or cannot be equipped, check its name and items in your bags, then click **Retry**. Renaming or deleting an equipment set requires selecting it again. The addon polls swimming and mounting twice per second.

## Quick gear button

Drag the round gear button around the outside edge of the minimap, or enable **Use floating button instead of minimap** on the **Quick sets** tab. Hover over either button for the installed addon version and the equipped and suggested sets. The floating button starts locked. Middle-click it or use **Lock floating button** to change the lock state, then drag while unlocked. The checkbox updates immediately. Both positions and your settings are saved per character.

Left-click either button to open or close the compact quick list. On **Quick sets**, choose **Icons only**, **Names only**, or **Icons and names** and a preferred direction. The list flips or wraps near screen edges. **Show set icons in set menus** on **Rules** controls the set dropdowns separately.

Click a set to equip it. The list closes by default; enable **Keep set list open after equipping** to leave it open. Manual selection is unavailable in combat and is not queued. Drag sets on **Quick sets** to reorder them. This also changes which matching set wins for biome and zone items, but doesn't reorder Blizzard's Equipment Manager.

## Biome and zone-item suggestions

**Biomes** lists the ten biomes and **Custom zones** on the left. Each entry shows its set and marks the ones that apply where you are. Select an entry to choose its **Suggested set** and see its zones. Zones in the biome are checked at the top, followed by **Other zones**. Check or uncheck a zone to customize the biome; rows stay in place until you select another entry. **Restore default zones** resets just the selected biome. Changes apply immediately.

The zone list includes all 97 locations classified by the [WoW Forever biome guide](https://wowforever.be/fr/guides/biomes/), plus Barrow Deeps and Hyjal Summit, which have no published assignments yet, and your current zone and subzone. Any location can have zero or more of the ten biomes, including Volcanic. For example, Westfall starts in both Forest and Grassland and Wasteland.

**Specific biomes** picks the first of these that applies:

1. The **Custom zones** set, when your zone or subzone is checked there.
2. The set of the first biome in the list that contains your location.
3. A saved set containing an item for your location's biomes, or a zone-specific item such as an Alterac Valley insignia or an Argent Dawn trinket.

Recognized subzones such as Gadgetzan, and subzones you add to a biome, use their own biomes instead of their zone's.

Use **Suggest set changes (show a popup)** as the default behavior for all rules, then override each rule with its **Default**, **Suggest**, or **Auto** button. The popup identifies the trigger (for example, “Equip [set] while mounted?”). For item matches, it names the item, location, and applicable biome.

**Dismiss** leaves your gear unchanged. If you dismiss a **Specific biomes** suggestion, the addon won't suggest that set again until you leave the zone, even when you move between its subzones or mount and dismount. Other sets can still be suggested there. **Retry** shows dismissed suggestions again. **Equip** switches once. **Auto-equip** switches now and, if successful, skips future prompts for that set on this character, even when a rule says **Suggest**. Other sets still follow their rules. On **Quick sets**, check a set to skip prompts or uncheck it to use the normal rule again.

Entering combat or opening settings immediately hides the popup. When combat ends and settings are closed, the addon rechecks which set matches before prompting. Manual choices from the gear button always equip immediately outside combat.

Names must match the client's zone text. The guide uses English names; the picker also includes your current zone and subzone and automatically imports previous zone names and comma-separated additions, including localized names. The catalogue in `ForeverGearSwitcher/ZoneData.lua` uses the guide's linked biome item IDs, not every possible item variant.

## Local checks

Run `lua5.1 tests/gear_switcher.lua` from the repository root to exercise the addon with mocked game APIs.

## Release packaging

Push a tag to run the **Package addon** GitHub Actions workflow:

```sh
git tag v1.3.0
git push origin v1.3.0
```

Every pushed tag creates a workflow artifact named `ForeverGearSwitcher-<tag>` containing `ForeverGearSwitcher-<tag>.zip`. For example, `v1.3.0` produces `ForeverGearSwitcher-v1.3.0.zip`. Download the artifact from the workflow run's summary and extract it to get the installable ZIP. The package contains only the unchanged `ForeverGearSwitcher/` addon folder; repository documentation and tests are excluded. No publishing credentials are required. Tags containing `/` fail explicitly because they cannot be used as a ZIP filename.

To build an installable ZIP locally using the checked-in TOC version, run this from the repository root:

```sh
zip -r -X ForeverGearSwitcher-1.3.0.zip ForeverGearSwitcher
```