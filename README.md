# ForeverMotionAngler

**Version:** 1.8.0  
**Author:** merlointhesky (Merlointhesky)  
**License:** GNU General Public License v3.0 (GPL-3.0)  
**WoW Version:** WoW Forever Beta (v1.60.x / Interface 16001)  
**Repository:** [https://github.com/Merlointhesky/wowf-motionangler](https://github.com/Merlointhesky/wowf-motionangler)

---

## Overview

**ForeverMotionAngler** is an all-in-one Fishing Mode addon designed for **World of Warcraft Forever (1.60.x)**. Its on-screen HUD displays your **Current Location (`Zone (Subzone)`)**, **Open Water / River Catch %** (`Req X / 100% at Y`), and a live formula breakdown of your **Effective Fishing Skill (`Base + Rod + Enchanted Gear + Active Lure + Buffs`)**.

---

## Features

- **Pool Mouseover Tooltip (`% Catch Chance` & Applied Effects Breakdown)**:
  - Hovering over any Fishing Pool / School in the 3D world or on your Minimap ("Find Fish" golden node) appends a live breakdown directly to `GameTooltip`:
    - **Pool Requirement**: Minimum skill to cast and 100% no-getaway threshold (`e.g. Pool Req: 130 (100% at 225)`).
    - **Catch Chance (Current)**: Exact `%` chance to catch fish without getaways using your currently equipped setup (`0%` to `100% (No Getaways)`).
    - **Catch Chance (w/ Bag Rod & Gear)**: If you are still wearing your combat gear, also displays the `%` catch chance you will have as soon as you equip your bagged rod and fishing gear.
    - **Itemized Skill & Effects Breakdown**: Lists your `Base Skill + Total Bonus` and breaks down every active contributor:
      - `• Fishing Pole: Big Iron Fishing Pole (+20)`
      - `• Gloves Enchant/Gear: Rawhide Gloves (+2)`
      - `• Head Enchant/Gear: Lucky Fishing Hat (+5)`
      - `• Applied Lure: +50 Fishing (8m 15s)` (or shows your projected `%` catch with a recommended bait from your bags if no lure is currently active!)
      - `• Active Buffs: +10 Fishing`
- **Fishing-Enchanted Bag Gear Detection & Auto-Swap**:
  - Uses both `itemLink` permanent Enchant ID inspection (`846` `+2 Fishing`, `2603` `+5 Eternium Line`, `3269`/`2657` `+5 Fishing`) and a hidden `GameTooltip` scanner (`FMACacheScanTooltip`) to inspect all equippable items in your bags (`0..4`) for lines like `"Fishing +2"`, `"+5 Fishing"`, or `"Increased Fishing +5"`.
  - Automatically snapshots your combat armor slots (`Gloves`, `Head`, `Boots`, etc.) and equips your highest-bonus Fishing-enchanted gear from your bags alongside your Fishing Pole, restoring your combat armor when you stop fishing or leave combat.
- **Interactive Bait / Lure Picker List**:
  - Click **`Bait (N)▾`** on the HUD (or **`Bait List ▾`** / quick bait pills on the Pool Proximity Alert) to open a menu of every bait in your bags, showing stack counts and the exact projected Fishing skill and `% Catch` each bait provides for the current pool/zone.
  - Because each row in the Bait Picker is a `SecureActionButtonTemplate`, clicking a bait both selects it and immediately applies it to your equipped Fishing Pole.
- **Smart Gear Snapshot & Combat Gear Auto-Revert**:
  - Automatically snapshots your **Main-Hand (`Slot 16`)**, **Off-Hand / Shield (`Slot 17`)**, and any swapped **Combat Armor Slots**, restoring your weapons immediately on stop or combat entry and restoring your combat armor as soon as you stop fishing or leave combat.
- **User-Initiated Camera View Lock & 1-Click Fishing**:
  - When Fishing Mode is engaged, viewport **Left-Click (`BUTTON1`)** casts Fishing and **Right-Click (`BUTTON2`)** reels in the bobber (`INTERACTTARGET`), locking your camera view from accidental mouse-drag rotation. Hold **Shift + Left/Right Drag** at any time for deliberate camera adjustments.
- **"Focus on Bobber" Smooth Camera Pan Animation**:
  - Slowly pans/zooms the camera closer toward the fishing bobber as your fishing cast progresses, and immediately resets back to your exact pre-cast camera distance the moment you retract the fishing line. Can be toggled on/off via the **`[Focus: ON/OFF]`** HUD pill or `/fma focus` (`/fma cam`).

---

## Slash Commands

| Command | Description |
| :--- | :--- |
| `/fma`, `/ecf`, `/easycast` | Toggle Fishing Mode (or Equip Rod + Enchanted Gear & Start) |
| `/fma start` / `/fma stop` | Start Fishing Mode or Stop & Revert to Combat Gear |
| `/fma bait` / `/fma lure` | Open the interactive Bait / Lure Picker menu |
| `/fma focus` / `/fma cam` | Toggle the "Focus on Bobber" smooth camera pan animation |
| `/fma pool` | Toggle Fishing Pool Proximity Alert popup |
| `/fma testalert` | Preview the Fishing Pool Proximity Alert banner |
| `/fma gear` | Toggle Auto-Revert to Combat Gear on stop/combat |
| `/fma autoloot` | Toggle automatic Auto-Loot while Fishing Mode is active |
| `/fma sound` | Toggle the Splash Audio Booster while Fishing Mode is active |
| `/fma show` | Toggle HUD panel even when no Fishing Pole is equipped |
| `/fma reset` | Reset HUD position to top-center and clear override bindings |

---

## License

This project is licensed under the **GNU General Public License v3.0** (GPL-3.0). See the [LICENSE](LICENSE) file for complete details.

