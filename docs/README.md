# NumbersGoUp documentation

This is the documentation index for **NumbersGoUp**, a Godot 4.7.2 isometric
dungeon prototype. It describes the current scripts, scenes, resources, and
runtime behavior. The project now includes the configurable floor generator,
cash persistence, dynamic bat/ghost/humanoid encounters, the ranged gargoyle
feature, rings and the hub ring shop, weapon unlocks at the hub weapon rack, and
per-instance random item stats on new chest and pickup items.

The project is a prototype, not a finished game. The documentation separates
three things everywhere:

- **Implemented** — the source does this today.
- **Partially implemented / dormant** — the code exists but is unused, hidden,
  or only works in a narrow case.
- **Planned** — a design that is written down but not built. The [stats
  roadmap](stats-plan.md) and [character plan](character-plan.md) are plans, not
  descriptions of current gameplay.

If the source and a document disagree, the source wins. Record the disagreement
in the [issue register](known-problems.md) rather than silently "fixing" the
document.

---

## Read in this order

1. **[Getting started](getting-started.md)** — install, run, controls, project
   settings, autoloads, layers, and a smoke test.
2. **[Architecture](architecture.md)** — scene flow, ownership, autoloads, and a
   map of every significant scene.
3. **[Run generation](run-generation.md)** — how a run starts, how rooms are
   chosen, and how doors, enemies, and loot are wired.
4. **[Player](player.md)** — movement, camera, state machine, attack, death, and
   the save/inventory bridges.
5. **[Combat](combat.md)** — health, weapons, attacks, hit detection, damage,
   death, and hit stop.
6. **[Enemies](enemies.md)** — bat, ghost, humanoid and gargoyle scenes;
    ranged/static firing; room-clear participation; navigation and rewards.
7. **[UI](ui.md)** — menu, HUD, inventory screen, tooltips, pause, interaction,
   shopkeeper, and the debug console.
8. **[Save and stats](save-and-stats.md)** — the stat model, cash ownership,
   save format, version gate, load timing, and exactly what is not saved.
9. **[Inventory](inventory.md)** — item resources, slots, stat strategies,
   stacking, drag/drop, the registry, and the full item catalogue.
10. **[Conventions](conventions.md)** — naming, scene ownership, resource
    identity, layers, pausing, testing, and documentation rules.
11. **[Known problems](known-problems.md)** — the current issue register, with
    stable IDs, severity, evidence, and workarounds.
12. **[Stats roadmap](stats-plan.md)** — the intended item-strategy and weapon
    model. This is a plan, not a description of current behaviour. Its companion,
    the **[Character plan](character-plan.md)**, covers how players, enemies and
    props share stats, health, attacks and the state machine, and the
    **[Rings plan](rings.md)** covers ring levels, slots, the ring shop and the
    rings planned for later.
13. **[Developer notes](kaspers-notes.md)** — the original working notes,
    preserved and checked against the current tree.
14. **[Dialogue](dialogue.md)** — shopkeeper speech: where the lines are and how
    to edit them, the speech component, the ring keeper's tips and the ring box.
15. **[Audio](audio.md)** — the audio manager's sound entries (where every volume
    is set), buses and sliders, and the player's sounds.

## Content and implementation guides

These are task-oriented, step-by-step guides for content and implementation work.
The gargoyle implementation is documented in [Enemies](enemies.md) and
[Combat](combat.md). Treasure chests, the ring shop and the weapon rack are
implemented; the wares shopkeeper is debug-only. The chest/shop runbook is a
historical design document for remaining inventory work, not a current-state
checklist.

- **[Adding a room](guides/adding-rooms.md)** — scene structure, markers,
  navigation, the `RoomData` resource, loot, and testing.
- **[Adding an item](guides/adding-items.md)** — item/equipment/weapon resources,
  IDs, icons, models, random stat ranges, explicit loot tables, the tag pools,
  and save compatibility.
- **[Adding items in the Godot editor](guides/adding-items-in-the-editor.md)** — the same for
  non-programmers: clicks in the editor, stat bonuses, trails and the other strategies.
- **[Item text style](guides/item-text-style.md)** — how to word item effects and condition
  descriptions: trigger tags, exact numbers, one line per trigger.
- **[Chest-first inventory and shop runbook](guides/shop-inventory-and-chest-loot.md)** —
  a historical design runbook; treasure chest, ring shop, weapon rack and the
  debug wares shop are now implemented, while additional inventory changes
  remain proposed.

---

## Current state at a glance

| Area | State |
| --- | --- |
| Main menu, Play/Settings/Quit, animated backdrop | Working |
| Hub ring shop, weapon rack, post-boss reward chest, training dummy | Working; the wares shopkeeper is debug-only, with no free hub item pickups or generated shop room |
| Player movement, fixed isometric camera, dash, attack | Working |
| Player and enemy health, damage, death, cash reward | Working; cash is stored on `PlayerStats` |
| Run generation, combat/elite choices, floors, doors | Working; configurable through `RunGenerationConfig` |
| Room clearing and loot spawning | Working; treasure rooms offer a selectable chest reward, chest/pickup creation rolls per-instance stats where an item defines ranges, and enemies can opt out of the clear count |
| Inventory screen, equipment, tooltips, auto-equip | Working; equipment-focused by default (`backpack_enabled = false`), with click-only gear slots; hats stack |
| Random item stats | Pipeline implemented for chest/pickup; many items define `stat_rolls`, while shop and weapon-rack offers stay unrolled |
| Equipped visuals | Working; armour, hats and held weapons are attached to the player model |
| Stats: max health, move speed, attack, strength, damage percent, attack speed, attack velocity, attack size, crit chance, cash gain, stance | Affect gameplay |
| Stats: windup and recovery time | Enemy AI reads them; player values are 0 |
| Stats: defence, i-frames, life steal | Data only and not read by damage; crit multiplier is read only by a fixed-damage strategy, not the normal weapon crit |
| Save/load of base stats, cash, equipped item IDs and rolls, rings, weapon unlocks | Working, save version 8; no run checkpoint |
| Cash ownership | `PlayerStats.cash` is the persisted source of truth |
| Run save/resume, complete kill statistics | Not implemented or not fully wired |
| Terminal win condition | Not implemented; floors continue after the boss/treasure sequence |
| Unique boss encounter and generated shop room | Not implemented; boss rooms add one Big Guy (the every-fifth-floor big boss is turned off), while the hub ring/weapon shops work |
| Settings | Applied for volume, fullscreen, vsync, render scale and outlines; pixel filter is a no-op |

The runtime room pool contains 18 resources, including the hub and the
debug-only enemy gallery. Combat, elite, and boss scenes have enemy spawn areas;
`BaseRoom` creates regular enemies (bats, wizards, knights and rogues) based on
current floor and depth, and elite rooms also add ghosts or walking gargoyles.
Boss rooms add one Big Guy; the every-fifth-floor big boss is turned off. Several rooms
contain authored gargoyles, with per-instance firing and room-clear settings.
The treasure room is enemy-free and spawns a chest with three item choices by
default; each offer is created through `ItemFactory` and rolls per-instance
stats when the item defines a range. The hub's ring shop and weapon rack sell
and upgrade for saved cash; the wares shopkeeper is debug-only. The post-boss hub
chest opens only after a run cleared a boss. The default floor cycle is ten
rooms, a boss, one post-boss treasure, then the next floor; periodic treasure is
disabled and there is no final win screen.

---

## Documentation map

| Document | Answers |
| --- | --- |
| [Getting started](getting-started.md) | How do I open and verify the project? |
| [Architecture](architecture.md) | Which scene owns what, and how does a run flow? |
| [Run generation](run-generation.md) | Why did this room and these doors appear? |
| [Player](player.md) | Why does the player move, dash, attack, or die like that? |
| [Combat](combat.md) | Where does damage come from and what is ignored? |
| [Conditions](conditions.md) | How do timed effects work: buffs, bleeds, auras? |
| [Enemies](enemies.md) | How do bat/ghost/humanoid/gargoyle AI and the room-clear toggles work? |
| [UI](ui.md) | Which panel handles which input, and what is a placeholder? |
| [Save and stats](save-and-stats.md) | What is in the save file and when is it written? |
| [Inventory](inventory.md) | How do items, slots, bonuses, and IDs work? |
| [Conventions](conventions.md) | What rules should new content follow? |
| [Known problems](known-problems.md) | What is broken, missing, or misleading? |
| [Stats roadmap](stats-plan.md) | What is the intended item/weapon design? |
| [Character plan](character-plan.md) | How will players, enemies and props share stats, health and weapons? |
| [Rings plan](rings.md) | How rings level up, get equipped and are sold in the hub; later sections are plans |
| [Developer notes](kaspers-notes.md) | What did the original author observe? |
| [Adding a room](guides/adding-rooms.md) | How do I add a complete new room? |
| [Adding an item](guides/adding-items.md) | How do I add an item and make it obtainable? |
| [Item text style](guides/item-text-style.md) | How do I word an item's effects or a condition's description? |
| [Adding items in the Godot editor](guides/adding-items-in-the-editor.md) | I don't program: how do I add an item? |
| [Chest and shop runbook](guides/shop-inventory-and-chest-loot.md) | How do I implement chests, pickups, equipment-only inventory, and the shop? |

---

## Terms used in these docs

- **Run** — the sequence of rooms started by walking into the hub door.
- **Depth** — `RunManager.current_depth`; starts at 1 and advances by 1 for a
  combat door, by `elite_skip` for an elite door, or to the boss depth for a
  boss door.
- **Room pool** — every `RoomData` resource found by recursively scanning
  `res://Resources/Rooms/` at startup.
- **Clear** — `BaseRoom.on_room_cleared()`; called when the room has no remaining
  counted enemies. Uncounted enemies can remain or despawn according to their
  room-clear settings.
- **Choice** — a `RoomData` returned by `RunManager.get_next_choices()` and
  attached to a spawned door.
- **Base stats** — `stats.base`, the starting `CharacterStats` sheet; the
  player's is a `PlayerStats` and is saved to disk.
- **Total stats** — `stats.total`, the base after every stat strategy ran; what
  gameplay reads. Rebuilt when equipment or rings change (and for enemies when
  run scaling is applied); not saved.
- **Bonus** — `total` minus `base` for one stat, shown in the inventory sheet.
- **Roll** — a per-instance stat value created by `ItemFactory` from an item's
  `stat_rolls`; stored on `InventoryItem.rolled_stats` and saved in
  `PlayerStats.item_rolls`.
- **Cash** — `PlayerStats.cash`, a save-only field on the player's base sheet,
  not a `CharacterStats` stat. Read it through `Player.get_cash()`.
- **Dormant** — code or UI that exists but is not reached in normal play.

---

## Accuracy notes

- The chest/shop runbook and the stats/character plans are proposals. Consult
  the source and the system pages before treating any proposed step as current
  behavior.
- Cash is stored on `PlayerStats`, not as a `CharacterStats` stat, so it does
  not appear in the generic stat list or item stat-strategy fields.
- The headless smoke test currently loads 18 rooms and 55 item resources in 8
  loot tags. These counts change when content is added. The registry prints its
  misspelled autoload name: `ItemRegistery`.
- If a page disagrees with the current source, update that page rather than
  carrying forward an old branch/commit snapshot.

*China #1*
