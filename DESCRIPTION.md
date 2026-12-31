# Forever Gear Switcher

**Automatically switch your Blizzard Equipment Manager sets when your situation changes.**

Forever Gear Switcher equips a saved gear set while swimming, mounted, in a particular biome, zone or raid, or targeting a creature. Pick just the events that matter to you and reuse a set for as many rules as you like.

For manual installation, extract the `ForeverGearSwitcher` folder into your WoW Forever client's `Interface/AddOns` folder, then restart the game and enable the addon.

## Features

- Mix activities, biomes, locations, creature types and classifications in one priority list
- Choose one swimming set and one mounted set, shared across specs. Choose separate sets for each learned spec on other rules
- Use ready-made raid and battleground groups or create your own from searchable zones and subzones
- Choose automatic switching, suggestions or ignore for each rule
- See equipped and suggested sets and their reasons at the top of settings or by hovering over either button
- Customize the position, flow, set order and contents of each quick list independently

## Quick Start

1. Create your equipment sets in Blizzard's Equipment Manager.
2. Type `/fgs` to open Forever Gear Switcher.
3. On **Events**, check the situations you want to use. Uncheck one to stop using it without losing its sets or mode.
4. On **Rules**, pick sets for the checked events. On dual-spec characters, click the duplicate icon to copy a primary choice.
5. Drag rule names to set priority, then enable automatic switching.

The first eligible match wins. For example, put **World boss** above **Mounted** and **Humanoid** below it. **Default gear** is optional and always comes last. **None** clears a set; **Off** keeps it but skips that spec.

Your existing assignments become individual rules automatically, keeping their priority, spec choices and modes. Each button keeps its saved set order.

The addon leaves your current gear unchanged if no rule matches and does not automatically remember or restore previous gear. Repeated notifications on battleground entry won't trigger duplicate successful gear requests. Deleted or renamed sets are cleared from assignments. Automatic changes blocked by casting or other temporary problems are retried; check the required items if a problem persists.

## Suggestions

Enable **Suggest set changes** to confirm gear changes by default. Each rule offers **Global behavior**, **Override: suggest**, **Override: auto-equip**, or **Override: ignore**. Ignore skips the rule without removing your choices. Checked sets on **Sets** skip confirmation.

Choose **Popup**, **Floating button glow**, or **Switch icon** on **Rules**. The switch icon shows the suggested set in the top-left corner inside the floating button. It never moves the quick list. If the floating button is hidden, suggestions use a popup. All three methods hide during combat and while settings are open.

Left-click the glowing button or switch icon to **Equip** once. Shift-left-click to **Auto-equip** now and remember that choice for the rule if the switch succeeds. Right-click to **Dismiss**.

**Dismiss** skips that rule's suggestion for the set until you leave the zone or click **Retry**. The next matching rule takes over. For example, after dismissing a biome suggestion, you can return to **Default gear** when you dismount.

## Events

- **Zones** includes **Alterac Valley**, **Battlegrounds**, **Plaguelands and dungeons**, and **Caer Darrow**. Each raid has a pre-filled group: Barrow Deeps, Blackwing Lair, Hyjal Summit, Molten Core, Naxxramas, Onyxia's Lair, Ruins of Ahn'Qiraj, Temple of Ahn'Qiraj and Zul'Gurub.
- **Biomes** lets you pick terrain such as Desert or Snowy and edit which locations belong to it.
- **Targets** includes creature types such as Humanoid, Undead and Beast, plus **Elite**, **Rare**, **Rare elite** and **World boss**. A rare elite also matches Elite and Rare.

On **Zones** or **Biomes**, check a name on the left to add its rule. Click the name to edit its locations on the right. **Restore default zones** resets only that entry. On **Zones**, a whole zone includes its subzones, but checking a subzone does not check its parent. Choose **New location group** to combine several places in one rule. You can rename or remove custom groups.

## Quick Gear Button

Choose which gear buttons to show on **Buttons**. Drag the minimap button around the map, or middle-click the floating button to unlock it, then drag to move it or use its lower-right grip to resize it. Left-click either button to see your sets or right-click to open settings. Hold Ctrl for these shortcuts while the button glows. You can still use `/fgs` if both buttons are hidden. Hidden buttons' settings remain saved but are disabled.

Use the two grids to choose the points that meet. For example, join **Button anchor** bottom right to **List anchor** top right to line up the right edges with the list below. The blue square in the example is the button. If the list covers the button, right-click any set to close it without equipping.

On **Sets**, drag names in the side-by-side **Minimap button** and **Floating button** lists to arrange each independently. A hidden button's list is grayed out until you show it again on **Buttons**. Checking a set in either list skips confirmation across all rules.

Choose **Left**, **Right**, **Up** or **Down** for the flow. Reverse the order on **Buttons** without changing the flow or anchors. Old diagonal flows become up or down. Lists can wrap and flip near screen edges; scroll oversized lists with the mouse wheel, or hold Shift to scroll sideways.

## Combat

Gear cannot be changed during combat. Forever Gear Switcher applies the set that currently matches after combat or casting ends. It does not replay outdated changes or queue manual selections.
