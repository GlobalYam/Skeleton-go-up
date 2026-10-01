# Documentation index

Documentation for **NumbersGoUp**, split by system. Every claim here was
re-derived from the source at branch `Inventory` / `a38d196` and, where noted,
confirmed by headless Godot 4.7.2 runs. Nothing in this folder is carried
forward from an earlier commit without re-checking it.

## Read in this order if you are new

1. **[Getting started](getting-started.md)** — install, controls, layers, how to
   verify the project still loads.
2. **[Architecture](architecture.md)** — what the scenes are and how a run flows
   through them. Read this before adding a room, a door, or a manager.
3. **[Player](player.md)** — the controller, its state machine, and how gameplay
   code reads player stats.
4. **[Save & stats](save-and-stats.md)** — the stat resource and the save layer.
5. **[Inventory](inventory.md)** — the unfinished equipment system.
6. **[Equipment bonuses](equipment-bonuses.md)** — the specific missing link
   between the inventory and the stat block.
7. **[Fixing saving](fixing-saving.md)** — the step-by-step recipe for repairing
   the save system, if that is your task.

## Reference

| Document | Covers |
| --- | --- |
| [Getting started](getting-started.md) | Requirements, install, input map, physics layers, editor plugins, load verification, asset inventory |
| [Architecture](architecture.md) | Autoloads, scene flow diagram, `GameManager`, run & room generation, `RoomData`, rooms, doors, the hub, devroom |
| [Player](player.md) | `player_script.gd`, the player state machine, Idle/Move/Dash, `PhantomCamera3D`, reading stats from gameplay |
| [Enemies](enemies.md) | The rewritten `NavigationAgent3D`-based enemy AI, its two states, navigation, the placeholder Slime scene, dead code |
| [UI & interaction](ui.md) | Main menu, pause menu, `GameUI` HUD, interact components, shopkeeper dialogue, `DebugUI` |
| [Save & stats](save-and-stats.md) | `SaveGame`, `PlayerStats` (base/bonus/total), `GameData`, `SaveManager`, `SettingsManager`, the duck-typed bridge, adding a stat, the on-disk format |
| [Fixing saving](fixing-saving.md) | The ordered recipe for repairing the save system: restore the bridge, recompute bonuses, version gate, slot isolation, verification |
| [Inventory](inventory.md) | `ItemData`, `EquipmentData`, `EquipmentSlot`, `InventoryManager`, the sword item, what is missing, and an ordered plan to finish it |
| [Equipment bonuses](equipment-bonuses.md) | A step-by-step guide to wiring `PlayerStats.update_equipment_bonuses()` to `InventoryManager`, with the GDScript typing trap that breaks the naive version |
| [Conventions & gotchas](conventions.md) | Scene dependency cycles, pausing, `class_name` vs autoload names, duck-typed contracts, renaming shared properties, case-sensitive paths, resource identity |
| [Known problems](known-problems.md) | The full problem register, resolved items, and regressions |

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

## A note on accuracy

Two earlier documentation passes copied forward stale claims. If you find a
discrepancy between these docs and the source, trust the source and fix the doc.
Where a statement was confirmed by running the game rather than by reading it,
the doc says so explicitly so you know how much weight to put on it.

The most recent pass covered the **enemy AI rewrite**, which deleted seven enemy
scripts and replaced them with five. If you are following a tutorial that
mentions `EnemyFollow`, `AbilityContainer` or `MeleeAttack`, it predates the
rewrite.
