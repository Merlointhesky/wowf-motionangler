# WoW Forever Addon Specification: ForeverMotionAngler

## 1. Project Overview
* **Addon Name:** `ForeverMotionAngler`
* **Target Client:** World of Warcraft Forever v1.60.x (`## Interface: 16001`)
* **Author:** merlointhesky (Merlointhesky)
* **Version:** `1.6.0`
* **Goal:** Provide a complete, combat-safe fishing suite for WoW Forever 1.60.x featuring:
  1. **Draggable Minimap Icon** (`ForeverAltManager` style with a Fishing Rod icon `INV_Fishingpole_02`).
  2. **Bobber Landing Zone Estimator & 3-Way HUD Highlighter (`[POOL]` / `[RIVER]` / `[OPEN]`)** that combines 3D world pool facing-cone alignment (`GetPlayerFacing`), Soft-Target acquisition (`softinteract`), and screen-space Bobber-to-Pool cursor adjacency (`GetCursorPosition`) to highlight whether your bobber landed inside a **Pool**, **River / Inland Water**, or **Open / Coastal Water** (and warns you if your cast angle missed a nearby pool!), plus decorates the landed **Fishing Bobber's mouseover tooltip** with the active landing zone and `% Catch` chance.
  3. **Live Location & Open Water / River Fishing % on HUD** showing your current Zone & Subzone, classified water type (`River`, `Lake / Inland`, `Coastal Water`, or `Open Water / River`), exact `% Catch` rate (`Req X / 100% at Y`), and a live formula readout of your effective Fishing skill (`Base + Rod + Enchanted Gear + Active Lure + Buffs`).
  2. **Pool Mouseover Tooltip Breakdown (`DecoratePoolGameTooltip`)** that automatically injects the **% Chance to Catch**, Pool skill thresholds (`Req` & `100%`), and a full itemized breakdown of your **Base Fishing Skill + Fishing Pole + Enchanted Gear/Gloves/Hat/Boots + Active Lure + Buffs** directly into `GameTooltip` whenever you hover over any Fishing Pool in the 3D world or on the Minimap.
  3. **Fishing Pool Proximity Alert** that detects nearby schools of fish (via Soft-Target, 3D World hover, or Minimap node hover), checks whether your Fishing skill is high enough for that pool, lets you choose which bait to apply from your bags, and offers a 1-click **[Equip Rod + Gear & Fish]** prompt.
  4. **Fishing-Enchanted Bag Gear Scanner & Auto-Swapper** that scans your bags (`0..4`) via itemLink enchant IDs and a hidden tooltip scanner (`FMACacheScanTooltip`) for any armor with **Fishing Enchants or Intrinsic Fishing Bonuses** (e.g., Gloves with `Enchant Gloves - Fishing +2/+5`, *Lucky Fishing Hat* `+5`, *Nat Pagle's Extreme Anglin' Boots* `+5`, or Fishing Poles with *High Test Eternium Fishing Line* `+5`), automatically equips them alongside your Fishing Pole, and snapshots/restores your combat armor when you stop fishing or finish combat.
  5. **Pool & Zone Level Fishability Indicator** comparing your effective Fishing skill (`Base + Rod + Enchanted Gear + Bait`) against the exact minimum and 100% no-getaway thresholds for every Classic/Forever Fishing Pool and Zone.
  6. **Interactive Bait / Lure Picker Menu** scanning your bags for all available baits (`+25` to `+100`) and presenting a clickable list where each row shows your projected skill, exact `% Catch`, and applies the chosen bait in one click.
  7. **Smart Gear Snapshot & Combat Gear Auto-Revert** that remembers your **Main-Hand (`Slot 16`)**, **Off-Hand/Shield (`Slot 17`)**, and **Combat Armor Slots** (`Gloves`, `Head`, `Boots`, etc.), and automatically restores them when stopping Fishing Mode or entering/leaving combat.
  8. **User-Initiated Camera View Lock & 1-Click Fishing** (`BUTTON1` Left-Click to Cast, `BUTTON2` Right-Click to Reel via `INTERACTTARGET`, `ALT-BUTTON1` to apply selected bait, `Shift+Drag` to adjust camera).
  9. **Soft-Target, Auto-Loot & Splash Audio CVar Auto-Tuner** with safe snapshot & restore.

---

## 2. File Structure
```text
ForeverMotionAngler/
├── ForeverMotionAngler.toc
├── Core.lua
├── SecureBindings.lua
├── HUD.lua
├── README.md
└── PLAN.md
```
