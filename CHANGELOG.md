## 3.1.0

- Arrange your minimap and floating button lists side by side on **Sets**, without switching between them in a dropdown. Each list keeps its saved order.
- Hidden buttons' lists are grayed out. Show the button on **Buttons** to edit its list again. Checking a set in either list still skips confirmation across all rules.

## 3.0.1

- Fixed a Lua error that could appear when you changed targets while **Targets** rules were active.

## 3.0.0

- Choose exactly what appears on **Rules** with the new **Events** tab. Uncheck an event to stop using it without losing its sets or mode.
- Give individual biomes, location groups and target types or classifications their own priority. For example, put **World boss** above **Mounted** but **Humanoid** below it. Use the same set for as many events as you like.
- Assign sets and choose how to handle each match directly on **Rules**. **Default gear** is optional and always comes last.
- Find ready-to-use groups for all nine raids under **Zones** on **Events**, including Barrow Deeps, Hyjal Summit and Onyxia's Lair.
- Pick a point on the button and a point on the list to join them. Choose **Left**, **Right**, **Up** or **Down** and reverse the set order without moving the list. Arrange each button's sets independently on **Sets**.
- Right-click any set to close the quick list without equipping, even if the list covers its button.
- **Switch icon** now shows the suggested set inside the floating button. The quick list stays put when a suggestion appears or disappears.
- Existing assignments, priorities, per-spec choices and button preferences carry over automatically. Old diagonal flows become up or down.

## 2.0.1

- **Biomes** and **Target** now only suggest or equip sets you assign. Like **Zones**, they no longer pick a set based on its items. Your existing assignments and confirmation settings are kept.

## 2.0.0

- **Zones** now switches only to sets you assign to a location group. It no longer guesses from battleground insignias or other zone items. Existing assignments are kept.
- Add **Caer Darrow** as a built-in location group in Western Plaguelands.
- Drag biome, location group and target rows to decide which assignment wins when more than one matches.
- Assign sets to **Elite**, **Rare**, **Rare elite** and **World boss** targets. They start below creature types, so existing choices keep winning until you reorder them.
- Rename or remove custom location groups. Renaming keeps their sets, mode, and locations.

- Choose a row or column quick-list layout with an example, automatic wrapping and edge handling. Existing characters keep their previous layout until they choose a new one.
- Find button controls on the new **Buttons** tab. Settings for hidden buttons are disabled, and the floating button's lock is alongside its other controls.
- Reorder sets and manage per-set auto-equip on the separate **Sets** tab.
- Scroll quick lists that are too large for the screen; hold Shift to scroll sideways.
- Set a separate suggestion, auto-equip, or ignore mode for each biome, location group, and target type.
- Zones now shows known subzones indented under their parent zones. Checking a subzone does not check the whole zone.
- Assignment dropdowns are labeled by spec. Enable or disable each rule by spec on **Rules** and open its assignments from the same row.

## 1.5.1

- Choose separate equipment sets for each spec in **Biomes**, **Zones** and **Target**. Existing assignments carry over to both specs.
- Open each assignment page directly from its rule, and enable or disable that rule for each spec on the assignment page.
- Show equipped and suggested sets and their reasons at the top of settings, including long descriptions.
- Clear assignments when their equipment set is deleted or renamed.
- Remove the blue outline from the floating button without changing its menu.
- Retry automatic gear changes blocked by casting, channeling, or other temporary problems.
- Choose each quick list's starting side or corner and its flow direction independently.

## 1.5.0

- Split **Specific biomes** into **Zones** and **Biomes**. Each now has its own priority, spec choices and mode. Existing choices carry over to both, with Zones first.
- Add **Target** to choose gear for creature types such as Humanoid and Undead. Open **Biomes, zones & targets** for separate **Biomes**, **Zones** and **Target** tabs. On existing characters, choose **Target sets** on Rules to opt in.
- Choose a **Popup**, a bright **Floating button glow**, or a **Switch icon** beside the floating button. The icon follows the floating list direction. Hidden floating buttons use the popup instead.
- Make the floating button square. Set the list direction, icons or names, and whether the list stays open separately for each button. Both start with your previous preferences.
- Skip dismissed suggestions and continue down the rules. Dismounting can now return you to **Default gear** even after you dismissed a biome suggestion.
- Use **Override: ignore** to skip a rule without losing its assignments.
- Remove the text at the top left of settings. Hover over either gear button to see your equipped and suggested sets.

## 1.4.0

- Show or hide the minimap and floating buttons independently. Resize the unlocked floating button with its lower-right grip.
- Use one swimming set and one mounted set across both specs. Existing profiles keep the primary set if configured, otherwise the secondary set.
- Add searchable zone and subzone lists, built-in groups for Battlegrounds, Alterac Valley, and the Plaguelands and associated dungeons, and a **New location group** button. Existing custom-zone assignments migrate to **Imported locations**.
- Rename rule modes to **Global behavior**, **Override: suggest**, and **Override: auto-equip**. The suggestion popup's **Auto-equip** action now saves the matching rule's override.
- Remove the redundant suggestion status from the settings footer, show an insertion line when reordering rules or quick sets, and outline the quick sets menu.
- Use the supplied addon icon in WoW's AddOns list.
- Keep dismissed suggestions hidden when combat ends. Unanswered suggestions can still return if they match after combat.

## 1.3.0

- Show the equipped set with the rule that selected it, and the suggested set with its rule, under the settings title and in the gear button tooltip.
- Turn **Rules** into a table with **Primary spec** and **Secondary spec** columns, so each rule picks a set per talent group. The new **Default gear** row replaces the Primary spec and Secondary spec rules and always applies last. Characters without dual specialization see only the primary column. A duplicate icon copies the primary value into the secondary cell.
- Replace **Zones and biomes** with a biome-first **Biomes** tab. Select a biome to choose the set suggested there and to check or uncheck its zones. **Restore default zones** resets only the selected biome. **Custom zones** keeps the zones and set previously assigned to **Specific biomes**.
- Biome sets take precedence over item matches. **Specific biomes** can be set to **Biome sets** or **Off** for each spec.
- After you dismiss a **Specific biomes** suggestion, the addon won't suggest that set again until you leave the zone. **Retry** clears these dismissals.
- Restyle the settings tabs so the selected tab connects to its page.
- Move the minimap button slightly further from the minimap center.
- Subzones checked only in **Custom zones** no longer hide their zone's biomes.
- Migrate 1.2 settings automatically without changing which set each situation selects. Spec sets move to **Default gear**. Other rule sets apply to both specs, except where a higher spec rule previously made them unreachable. The Primary spec suggestion mode, or the Secondary spec mode when Primary used **Default**, becomes the **Default gear** mode.
- Add a GitHub Actions workflow triggered by pushed tags to package only the `ForeverGearSwitcher/` folder as `ForeverGearSwitcher-<tag>.zip` and upload it as a downloadable artifact.
- Correct release documentation to describe tag-based packaging without CurseForge publishing.

## 1.2.1

- Prevent repeated gear requests when battleground entry or equipment changes send multiple notifications for the same match.
- Replace overlapping settings windows with **Rules**, **Zones and biomes**, and **Quick sets** tabs. Keep the quick list above the settings and suggestion controls.
- Rename the **Zone** rule to **Specific biomes** without changing saved assignments or priorities. Compact the zone list and rename the reset button to **Restore default zone biomes**.
- Make the quick list and set-order rows more compact. Add **Keep set list open after equipping**, off by default.
- Give the minimap button a round icon and border. Both button tooltips show the installed version and the same explanation of the matching set as the settings header.
- Hide **Suggested gear change** immediately when combat starts or settings open. Recheck the current match when combat ends or settings close.
- Move **Dismiss** to the left and **Equip** to the right. Choose **Auto-equip** in the middle to equip now and skip future prompts for that set. Manage these per-character choices on **Quick sets**.

## 1.2.0

- Attach the gear button to the minimap by default. Switch to floating mode to reuse the saved position and lock state. Middle-clicking now updates the open settings window immediately.
- Show icons, names, or both in the quick set list. Remove its Settings button; right-click the gear button instead.
- Remove the Default rule, which the spec rules made unreachable. Saved Default rule sets are cleared automatically.
- Replace unsupported settings glyphs with native menu controls and textures.
- Drag and drop rules and equipment sets to reorder them.
- Replace the three zone text fields with a zone picker and per-zone biome editor. Existing zone selections and custom biome additions migrate automatically.
- Include all 97 classified locations and the biome item IDs from the [WoW Forever guide](https://wowforever.be/guides/biomes/). Support all ten biomes, overlapping memberships, and recognized subzones.
- Fix **Primary spec** and **Secondary spec** rules never matching in WoW Forever. The client exposes the active spec only through `C_SpecializationInfo.GetActiveSpecGroup()`.

## 1.1.0

- Add desert-zone and battleground gear suggestions, including Darkspear Islands.
- Move biome and zone-specific item catalogues into `ForeverGearSwitcher/ZoneData.lua`.
- Add prioritized Primary spec and Secondary spec rules and per-rule suggestion behavior.
- Add configurable floating gear list controls and set ordering.

## 1.0.0

- Initial release
