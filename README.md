# Forever Gear Switcher

A lightweight World of Warcraft: Forever addon that switches Blizzard Equipment Manager sets when you swim, mount, change talent groups, enter a zone or biome, or target a creature.

## Install

Copy the `ForeverGearSwitcher` folder into your Forever client's `Interface/AddOns` folder, so that `ForeverGearSwitcher.toc` is directly inside `Interface/AddOns/ForeverGearSwitcher`. Restart the game and enable the addon on the character selection screen. The addon targets Forever interface version 16001.

## Configure

1. Create equipment sets in the game's Equipment Manager first.
2. Type `/fgs` or right-click either gear button to open settings. On **Rules**, choose one set for **Swimming** and one for **Mounted**; each applies to both specs.
3. Choose **Default gear** for each spec. The duplicate icon copies the primary value to the secondary column, which appears after you learn dual specialization.
4. On **Rules**, enable **Zones**, **Biomes**, or **Target** for the desired specs and use the rule's **Assignments** button to choose sets. Choose how to handle suggestions, then enable automatic switching.

The top of settings and the gear button tooltips show the equipped and suggested sets and their reasons. Sets chosen from the quick list say so. For sets equipped elsewhere, the first enabled rule assigned to them is shown.

Drag a rule name to the insertion line to change its priority. The first matching rule wins, skipping ignored rules and dismissed suggestions. **Default gear** always applies last. **None** on Rules skips that assignment. If nothing matches, the addon leaves your current gear alone rather than restoring previous gear.

Settings migrate automatically. Existing biome, zone and target assignments carry over to both specs. **Zones** and **Biomes** replace **Specific biomes** at its old priority, in that order, and inherit its spec choices and mode. **Target** is off for older characters until enabled for a spec. Both quick lists inherit your previous shared settings. Older profiles keep the primary swimming and mounted choices (or secondary if primary was empty), spec rules become **Default gear**, and custom zones become **Imported locations**.

Equipment cannot be switched during combat. The addon applies the currently matching set after combat ends, rather than replaying old changes. Automatic changes blocked by casting or channeling are retried when the spell ends. Other failed automatic changes are retried periodically; check your bags if a problem persists. Duplicate notifications during battleground entry or a gear swap do not repeat a successful request. Deleted or renamed sets are cleared from assignments; select a renamed set again. The addon polls swimming and mounting twice per second.

## Quick gear button

Use **Show minimap button** and **Show floating button** on **Buttons** to show either, both, or neither. You can always reopen settings with `/fgs`. Drag the round button around the minimap. Middle-click the square floating button or use **Lock floating button** to unlock it, then drag its body to move it or its lower-right grip to resize it. Visibility, positions, and size are saved per character. A hidden button's settings are disabled until it is shown again.

Left-click either button to toggle its quick list. On **Buttons**, choose a **List anchor** and a **Row** or **Column** layout for each button. The example shows how the list grows away from the anchor; available screen space determines wrapping. Lists can flip near screen edges, and oversized lists can be scrolled with the mouse wheel (hold Shift to scroll sideways). Existing characters keep **Previous layout**, including their flow direction, until they choose a new layout. Each button also has its own **List contents** and **After equipping** options. **Show set icons in set menus** on **Rules** controls the set dropdowns separately.

Click a set to equip it. Manual selection is unavailable in combat and is not queued. Drag sets to the insertion line on **Sets** to reorder them. This also changes which set wins for matching items, but doesn't reorder Blizzard's Equipment Manager.

## Biomes, zones & targets

Each subtab controls a separate rule. Choose a set under **Primary spec** or **Secondary spec**. **Zones** only uses assigned sets; **Biomes** and **Target** can also look through quick sets for recognized items if no assignment matches. Set a rule to **Off** for a spec on **Rules** to skip it.

- **Biomes** uses the first matching terrain biome with an assigned set. Drag biome rows to change precedence. Recognized subzones such as Gadgetzan, and subzones you add to a biome, use their own biomes instead of their zone's.
- **Zones** uses the first matching group with an assigned set. Drag groups to set precedence. Built-in groups include **Alterac Valley**, **Battlegrounds**, **Plaguelands and dungeons**, and **Caer Darrow**. Selecting a whole zone covers its subzones. If you previously relied on a recommendation from an insignia or other zone item, assign that set to a group.
- **Target** matches the current target's creature type and classification. Assign sets to types such as Humanoid or Undead, or to **Elite**, **Rare**, **Rare elite** and **World boss**. A rare elite also matches Elite and Rare. When several rows match, the highest row with a set for the active spec wins; drag rows to change precedence. Classifications start below creature types, so existing choices keep winning until you reorder them. Without an assigned set, recognized items for the creature type are checked, such as the Rogue's Royal Seal of Eldre'Thalas for Humanoids and Seal of the Dawn for Undead. With no target, or no matching type or classification, this rule is skipped.

Click **New location group**, type a name, and press Enter. Choose the sets for your specs, then check the zones or subzones it should cover. Select a custom group to rename or remove it; removing it also clears its assignments. Use **Search zones** to filter by name. On **Zones**, known subzones appear indented under their parent, even when only the subzone is checked. Legacy names without a known type are marked **Unclassified**. The list includes locations from the [WoW Forever biome guide](https://wowforever.be/fr/guides/biomes/), Barrow Deeps, Hyjal Summit, and locations you visit. **Restore default zones** resets membership for the selected built-in entry.

Names must match the client's zone text. The guide uses English names; the picker also includes your current zone and subzone and automatically imports previous zone names and comma-separated additions, including localized names. The catalogue in `ForeverGearSwitcher/ZoneData.lua` covers selected items, not every possible variant.

## Suggestions

**Suggest set changes** sets the default behavior. Each rule can use **Global behavior**, **Override: suggest**, **Override: auto-equip**, or **Override: ignore**. Ignoring a rule skips it without clearing its settings. A checked set on **Sets** skips prompts across all eligible rules.

Each biome, location group, and target type also has a **Mode**. **Rule behavior** inherits its rule's setting; other choices override it for that entry, for both specs. An ignored rule or a rule that is off for the active spec still cannot match.

Choose a **Suggestion method** on **Rules**. The default **Popup** explains the match. **Floating button glow** lights up the square button; **Switch icon** shows a separate button at the floating list's anchor. If the floating button is hidden, the popup is used instead.

On the glowing button or switch icon, left-click to **Equip** once, right-click to **Dismiss**, or Shift-left-click to **Auto-equip** now and save the rule's auto-equip override if successful. While the button glows, Ctrl-left-click opens the quick list and Ctrl-right-click opens settings.

**Dismiss** skips that rule's match for that set until you leave the zone or click **Retry**. The next eligible rule can suggest or equip its set. For example, dismissing a biome suggestion lets **Default gear** apply when you dismount if nothing else matches.

Combat and settings hide all suggestions. Unanswered suggestions can return if they still match when combat ends or settings close.

## Local checks

Run `lua5.1 tests/gear_switcher.lua` from the repository root to exercise the addon with mocked game APIs. Run `ruby tests/package.rb` to check tagging, the artifact layout, and CurseForge upload preparation without contacting CurseForge.

## Releases

The **Release addon** workflow runs automatically when `main` is updated, including after a pull request merges. For a new release, update `## Version` in `ForeverGearSwitcher/ForeverGearSwitcher.toc` and add a matching `## <version>` heading with release notes in `CHANGELOG.md`. The workflow creates the version tag if needed, packages that tag, and publishes it to CurseForge if configured. If the tag already points to a different commit, the workflow packages the existing tag without republishing it.

You can still push a tag manually to build a GitHub artifact without publishing to CurseForge:

```sh
git tag package-preview
git push origin package-preview
```

Download `ForeverGearSwitcher-<tag>` from the workflow run's artifacts. Its ZIP directly contains the `ForeverGearSwitcher/` addon folder, with no nested ZIP. Tags containing `/` cannot be used as artifact names.

### Manual runs

To start a release manually, open **Actions → Release addon → Run workflow**, then choose a branch or tag and fill in these inputs:

- **version**: A `major.minor.patch` version. Leave it empty to use the TOC version from the selected ref.
- **create_tag** (on by default): Creates the version tag at the selected commit. The version must match that commit's TOC. The run fails if the tag already exists at another commit. If the tag already exists at the selected commit, the run continues without changing it. When this option is off, the run packages the existing tag instead and fails if the tag is missing.
- **deploy_curseforge** (off by default): Uploads the package to CurseForge. If CurseForge publishing is not configured, the run fails.

### Enable CurseForge publishing

In the repository's **Settings → Secrets and variables → Actions**, add the numeric project ID as a repository variable named `CURSEFORGE_PROJECT_ID` and a [CurseForge author upload token](https://support.curseforge.com/en/support/solutions/articles/9000197321) as a repository secret named `CURSEFORGE_API_TOKEN`. Do not paste the token into chat or commit it. If the project needs explicit game versions, set `CURSEFORGE_GAME_VERSION_IDS` to a comma-separated list of CurseForge version IDs (not TOC interface numbers). Leave both the project ID and token unset for GitHub-only packaging.

The workflow creates an installable `ForeverGearSwitcher-<version>.zip` for every package, and uploads it to CurseForge under that name with the complete changelog when publishing is enabled. The changelog must also contain a nonempty section for the selected version. CurseForge can still review the upload. If a run failed during upload, check the CurseForge project for the file before rerunning to avoid duplicate uploads.

To build an installable ZIP locally using the checked-in TOC version, run this from the repository root:

```sh
zip -r -X ForeverGearSwitcher-1.5.1.zip ForeverGearSwitcher
```