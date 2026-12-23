# Forever Gear Switcher

**Automatically switch your Blizzard Equipment Manager sets when your situation changes.**

Forever Gear Switcher equips a saved gear set while swimming, mounted, in a particular biome or zone, or targeting a creature. Choose automatic switching or suggestions for each rule, or switch manually from the minimap or floating button.

For manual installation, extract the `ForeverGearSwitcher` folder into your WoW Forever client's `Interface/AddOns` folder, then restart the game and enable the addon.

## Features

- Choose one swimming set and one mounted set, shared across specs
- Choose **Default gear** and separate **Biomes**, **Zones** and **Target** assignments for each spec
- Hide the secondary spec column on characters without dual specialization
- Assign sets to biomes, battlegrounds, Alterac Valley, the Plaguelands and associated dungeons, or your own location groups
- Choose sets for target types such as Humanoid, Undead, Beast, Demon and Dragonkin, or for Elite, Rare, Rare elite and World boss targets
- Search locations by name and distinguish whole zones from subzones
- Reorder rules and quick sets with a visible insertion line
- Get suggestions in a popup, as a bright glow, or as a switch icon beside the floating button
- Skip ignored rules and dismissed suggestions, falling back to your spec's **Default gear** when nothing else matches
- See equipped and suggested sets and their reasons at the top of settings or by hovering over either button
- Choose where each quick list starts, its row or column layout, what it shows, and whether it stays open
- Show or hide the round minimap button and square floating button independently, and move or resize the unlocked floating button
- Find sets containing items suited to the current biome or target
- Drag biomes, location groups and target entries to decide which assignment wins when several match

## Quick Start

1. Create your equipment sets in Blizzard's Equipment Manager.
2. Type `/fgs` to open Forever Gear Switcher.
3. On **Rules**, choose shared sets for swimming and mounting, and **Default gear** for each spec. On dual-spec characters, click the duplicate icon to copy a primary setting.
4. Enable **Zones**, **Biomes**, and **Target** for the desired specs on **Rules**.
5. Use **Assignments** on a rule's row to choose its sets by spec.
6. Enable automatic switching.

Drag a rule name to the insertion line to change priority. The first eligible match wins. **Default gear** applies last.

Your settings carry over automatically, including existing biome, zone and target sets for both specs. **Zones** and **Biomes** replace **Specific biomes** in that order, keeping your spec choices and mode. On older characters, **Target** starts off so you can opt in. Each button starts with your previous quick list preferences.

The addon leaves your current gear unchanged if no rule matches and does not automatically remember or restore previous gear. Repeated notifications on battleground entry won't trigger duplicate successful gear requests. Deleted or renamed sets are cleared from assignments. Automatic changes blocked by casting or other temporary problems are retried; check the required items if a problem persists.

## Suggestions

Enable **Suggest set changes** to confirm gear changes by default. Each rule offers **Global behavior**, **Override: suggest**, **Override: auto-equip**, or **Override: ignore**. Ignore skips the rule without removing your choices. Checked sets on **Sets** skip confirmation.

Each biome, location group, and target type can inherit its rule's behavior or use its own **Mode** for both specs.

Choose **Popup**, **Floating button glow**, or **Switch icon** on **Rules**. The switch icon appears at the floating list's anchor. If the floating button is hidden, suggestions use a popup. All three methods hide during combat and while settings are open.

Left-click the glowing button or switch icon to **Equip** once. Shift-left-click to **Auto-equip** now and remember that choice for the rule if the switch succeeds. Right-click to **Dismiss**.

**Dismiss** skips that rule's suggestion for the set until you leave the zone or click **Retry**. The next matching rule takes over. For example, after dismissing a biome suggestion, you can return to **Default gear** when you dismount.

## Biomes, zones & targets

- **Biomes** lets you assign terrain sets and choose which zones or subzones belong to each biome.
- **Zones** includes **Alterac Valley**, **Battlegrounds**, **Plaguelands and dungeons**, and **Caer Darrow**. Click **New location group** to create your own. Select a group to assign a set and edit which zones or subzones it includes. Custom groups can also be renamed or removed. **Restore default zones** resets the selected built-in entry.
- **Target** lets you pick a set for each creature type and for **Elite**, **Rare**, **Rare elite** and **World boss** targets. A target can match several rows, for example Humanoid and Elite; drag rows to choose which one wins. A rare elite also matches Elite and Rare. Changing or clearing your target updates the match.

Choose a set for each available spec. **Zones** only uses the sets you assign; it no longer guesses from items such as battleground insignias. **Biomes** and **Target** can still match recognized items, such as Seal of the Dawn against Undead. Set a rule to **Off** for a spec on **Rules** to skip it. Known subzones in **Zones** appear under their parent zone, without automatically checking it.

## Quick Gear Button

Choose which gear buttons to show on **Buttons**. Drag the minimap button around the map, or middle-click the floating button to unlock it, then drag to move it or use its lower-right grip to resize it. Left-click either button to see your sets or right-click to open settings. Hold Ctrl for these shortcuts while the button glows. You can still use `/fgs` if both buttons are hidden. Hidden buttons' settings remain saved but are disabled.

Each button has a **List anchor** grid and a choice of **Row** or **Column** layout, with an example. The list can flip and wrap near screen edges; use the mouse wheel to scroll oversized lists, or hold Shift to scroll sideways. Existing characters keep their previous layout and flow until they choose a new layout. Reorder sets or choose which ones skip confirmation on **Sets**.

## Combat

Gear cannot be changed during combat. Forever Gear Switcher applies the set that currently matches after combat or casting ends. It does not replay outdated changes or queue manual selections.
