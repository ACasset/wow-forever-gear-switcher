# Forever Gear Switcher

A lightweight World of Warcraft: Forever addon that switches Blizzard Equipment Manager sets when you swim, mount, change talent groups, enter a zone or biome, or target a creature.

## Install

Copy the `ForeverGearSwitcher` folder into your Forever client's `Interface/AddOns` folder, so that `ForeverGearSwitcher.toc` is directly inside `Interface/AddOns/ForeverGearSwitcher`. Restart the game and enable the addon on the character selection screen. The addon targets Forever interface version 16001.

## Configure

1. Create equipment sets in the game's Equipment Manager first.
2. Type `/fgs` or right-click either gear button. On **Events**, check only the situations you want to use. **Swimming**, **Mounted** and **Default gear** start checked. Unchecking an event removes its rule from consideration but keeps its sets and mode.
3. On **Rules**, choose a set for each checked event. Reuse a set across as many rules as you like. Swimming and mounting each use one set for both specs. Other rules have separate columns for each learned spec. The duplicate icon copies the primary choice to the secondary column.
4. Drag rule names to the insertion line to set priority. Choose how to handle suggestions, then enable automatic switching.

The first matching rule with a set for your spec wins. You can put **World boss** above **Mounted**, for example, and **Desert** and **Humanoid** below it. **Default gear** is optional and always applies last. **None** clears a choice; **Off** skips it for that spec until you choose a set again. If nothing matches, the addon leaves your current gear alone rather than restoring previous gear.

The top of settings and the gear button tooltips show the equipped and suggested sets and their reasons. Sets chosen from the quick list say so. For sets equipped elsewhere, the first enabled rule assigned to them is shown.

Settings migrate automatically. Assigned biomes, location groups and targets become individual rules at their former category's priority, in their previous order. They retain their effective modes and per-spec choices, including sets that were off for a spec. Unassigned entries are available on **Events**. Older custom zones become **Imported locations**.

Equipment cannot be switched during combat. The addon applies the currently matching set after combat ends, rather than replaying old changes. Automatic changes blocked by casting or channeling are retried when the spell ends. Other failed automatic changes are retried periodically; check your bags if a problem persists. Duplicate notifications during battleground entry or a gear swap do not repeat a successful request. Deleted or renamed sets are cleared from assignments; select a renamed set again. The addon polls swimming and mounting twice per second.

## Quick gear button

Use **Show minimap button** and **Show floating button** on **Buttons** to show either, both, or neither. You can always reopen settings with `/fgs`. Drag the round button around the minimap. Middle-click the square floating button or use **Lock floating button** to unlock it, then drag its body to move it or its lower-right grip to resize it. Visibility, positions, and size are saved per character. A hidden button's settings are disabled until it is shown again.

Left-click either button to toggle its quick list. Configure each button separately on **Buttons**:

- **Button anchor** and **List anchor** choose the two points that meet. For example, pick the button's bottom right and the list's top right to line up their right edges with the list below. The blue square in the example is the button.
- **List flow** fills rows to the left or right, or columns up or down. **Set order** follows the order on **Sets** or reverses it along that flow. Neither choice moves the anchors.
- **List contents** controls icons and names. **After equipping** controls whether the list stays open. **Show set icons in set menus** on **Rules** controls assignment dropdowns separately.

Lists wrap to fit and can flip near screen edges without changing the saved points. Scroll oversized lists with the mouse wheel (hold Shift to scroll sideways). Existing buttons start with their previous side or corner and the opposite point on the list. Old diagonal flows become up or down.

On **Sets**, the minimap and floating button lists appear side by side. Drag a name to the insertion line in its column to change only that button's order. A hidden button's column is grayed out and keeps its saved order. Show the button on **Buttons** to edit it again. The auto-equip checkboxes are shared across both columns.

Left-click a set in the quick list to equip it, or right-click to close the list without equipping. Manual selection is unavailable in combat and is not queued.

## Events

Check an event to add it before **Default gear** on **Rules**. Only the sets you assign are used, never the items a set contains. The tabs help you find events; they don't set priority.

- **Zones** includes **Alterac Valley**, **Battlegrounds**, **Plaguelands and dungeons**, and **Caer Darrow**. Each raid also has a pre-filled group: **Barrow Deeps**, **Blackwing Lair**, **Hyjal Summit**, **Molten Core**, **Naxxramas**, **Onyxia's Lair**, **Ruins of Ahn'Qiraj**, **Temple of Ahn'Qiraj**, and **Zul'Gurub**. Selecting a whole zone covers its subzones.
- **Biomes** matches terrain. Recognized subzones such as Gadgetzan, and subzones you add to a biome, use their own biomes instead of their zone's.
- **Targets** matches creature types such as Humanoid and Undead, as well as **Elite**, **Rare**, **Rare elite** and **World boss**. A rare elite also matches Elite and Rare.

On **Zones** or **Biomes**, click a name to edit its locations. The checkbox beside the name adds the rule; the checkboxes on the right change its membership. **Restore default zones** resets only the selected built-in entry. To cover several places with one rule, click **New location group**, type a name and press Enter. The new group starts checked. Select a custom group to rename or remove it; removing it also clears its assignments.

Use **Search zones** to filter by name. On **Zones**, known subzones appear indented under their parent, even when only the subzone is checked. Legacy names without a known type are marked **Unclassified**. The list includes locations from the [WoW Forever biome guide](https://wowforever.be/fr/guides/biomes/), raids, and locations you visit.

Names must match the client's zone text. The guide uses English names; the picker also includes your current zone and subzone and automatically imports previous zone names and comma-separated additions, including localized names.

## Suggestions

**Suggest set changes** sets the default behavior. Each rule can use **Global behavior**, **Override: suggest**, **Override: auto-equip**, or **Override: ignore**. Ignoring a rule skips it without clearing its settings. A checked set on **Sets** skips prompts across all eligible rules.

Choose a **Suggestion method** on **Rules**. The default **Popup** explains the match. **Floating button glow** lights up the square button. **Switch icon** shows the suggested set's icon in the top-left corner inside the floating button, without moving its quick list. The rest of the button keeps its usual shortcuts. If the floating button is hidden, the popup is used instead.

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
zip -r -X ForeverGearSwitcher-3.1.0.zip ForeverGearSwitcher
```