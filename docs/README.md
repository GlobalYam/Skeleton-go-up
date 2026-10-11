# Documentation index

Documentation for **NumbersGoUp**, split by system.

Every claim here was re-derived from the source at branch `Inventory`, HEAD
`db7773e`, plus the one uncommitted `inventory_manager.gd` change in the working
tree. Where a statement was confirmed by running Godot 4.7.2 headlessly rather
than by reading it, the doc says so explicitly so you know how much weight to put
on it.

---

## Read in this order if you are new

1. **[Getting started](getting-started.md)** — install, controls, layers, how to
   verify the project still loads.
2. **[Architecture](architecture.md)** — what the scenes are and how a run flows
   through them. Read this before adding a room, a door, or a manager.
3. **[Player](player.md)** — the controller, its state machine, and how gameplay
   code reads player stats.
4. **[Combat](combat.md)** — health, weapons and attacks, and why none of it is
   reachable yet.
5. **[Save & stats](save-and-stats.md)** — the stat resource and the save layer.
6. **[Inventory](inventory.md)** — the equipment reference: the data model,
   `InventoryManager`, and the save design.
7. **[Item drops, inventory UI, and weapon visuals](item-drops-and-inventory-ui.md)** —
   the build order for pickups, a screen, and a weapon in the player's hand.

[Run generation](run-generation.md) and [Enemies](enemies.md) are reference
material; read them when you touch those systems.

---

## Reference

| Document | Covers |
| --- | --- |
| [Getting started](getting-started.md) | Requirements, install, input map, physics layers, editor plugins, load verification, asset inventory |
| [Architecture](architecture.md) | Autoloads, scene flow, `GameManager`, the hub, `devroom`, every scene, which scenes are unreferenced |
| [Run generation](run-generation.md) | `RunManager`, `RoomData`, `BaseRoom`, `Door3D`, depth progression, room scenes, generation defects |
| [Player](player.md) | `player_script.gd`, the player state machine, Idle/Move/Dash, `PhantomCamera3D`, reading stats from gameplay |
| [Combat](combat.md) | `HealthComponent`, `Weapon`, `Attack`, the hit pipeline, what is missing for a real fight |
| [Enemies](enemies.md) | The `NavigationAgent3D`-based enemy AI, its three states, navigation, the placeholder Slime scene, dead code |
| [UI & interaction](ui.md) | Main menu, pause menu, `GameUI` HUD, interact components, shopkeeper dialogue, `DebugUI` |
| [Save & stats](save-and-stats.md) | `SaveGame`, `PlayerStats` (base/bonus/total), `GameData`, `SaveManager`, `SettingsManager`, the duck-typed bridge, adding a stat, the on-disk format |
| [Stats, items and weapons: the plan](stats-plan.md) | Where each number lives, item effects as strategies, weapons as items, the steps to get there |
| [Inventory](inventory.md) | `ItemData`, `EquipmentData`, `EquipmentSlot`, `InventoryManager`, the sword, the id-registry save design, what is left |
| [Item drops, inventory UI, and weapon visuals](item-drops-and-inventory-ui.md) | Pickup scenes, physics layers, room and enemy drops, the inventory panel, icons, the hand socket, and saving it all |
| [Conventions & gotchas](conventions.md) | Scene dependency cycles, pausing, `class_name` vs autoload names, duck-typed contracts, renaming shared properties, path casing |
| [Known problems](known-problems.md) | The full problem register, resolved items, regressions |

---

## Conventions

- **Filenames are snake_case and match the `class_name`** (`save_game.gd` →
  `SaveGame`). The only exceptions are autoloads, where the node name is the
  script's identity (`save_manager.gd` → `SaveManager`).
- **Paths and type names are case-sensitive in GDScript.** `PlayerStats` is not
  `Playerstats`.
- **Comments describe intent; problems are documented, not worked around in
  code.** Where the code and this documentation disagree, the code is wrong and
  the disagreement is a bug worth filing — see
  [Known problems](known-problems.md).

---

## Two decisions worth knowing before you read further

- **There is exactly one save slot.** `user://save_slot_1.tres`, hardcoded in
  both `Player._ready()` and the pause menu's Quit button. Multiple saves are
  not implemented and are not planned right now — the format already carries a
  slot index in its path template, so converting later is a matter of adding a
  picker. See [Save & stats](save-and-stats.md#one-slot-by-design).
- **A version mismatch destroys the save.** `SaveGame.CURRENT_VERSION` is `4`.
  Bump it and every existing file is refused on load, and the next save overwrites
  it with a fresh snapshot of the defaults. There is no migration path. See
  [Version gate](save-and-stats.md#version-gate-and-what-it-does-to-your-players).

---

## A note on accuracy

Earlier documentation passes copied stale claims forward — most damagingly, the
dash and the inventory capacity were both described as broken for several passes
after they were fixed, and the entire combat layer was never documented at all.

If you find a discrepancy between these docs and the source, **trust the source
and fix the doc.** Where a statement was confirmed by running the game rather
than by reading it, the doc says so explicitly.

Two documents that used to be here have been **removed because the work they
described is done**: `fixing-saving.md` (the save bridge, the version gate and
the per-save snapshot all landed in `01bbb2b`) and `equipment-bonuses.md` (the
`InventoryManager` → `PlayerStats` wiring landed in `5659325`). Their content now
lives in [Save & stats](save-and-stats.md) and
[Inventory](inventory.md) as descriptions of what the code does,
rather than as recipes for changing it.

The inventory material is split in two: [Inventory](inventory.md) is the
reference for what the data model, the manager and the save layer *are*, and
[Item drops, inventory UI, and weapon visuals](item-drops-and-inventory-ui.md)
is the build order for the parts that do not exist yet. The second document
assumes three settled decisions — **no stacking**, the **save carries the whole
inventory**, and **items are identified by `id` through a registry**.

[Run generation](run-generation.md) and [Combat](combat.md) are new: the first
because run generation had outgrown its section inside `architecture.md`, the
second because the combat layer had no documentation at all.