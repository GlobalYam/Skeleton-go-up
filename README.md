# NumbersGoUp

A first-person-to-isometric 3D dungeon prototype made in **Godot 4.7.2**. The game
boots into a main menu, loads a persistent character, starts runs from a hub, and
swaps rooms underneath a player-owned camera as you walk through doors.

The combat and inventory foundations exist, but the game is **not yet a complete
numbers-go-up loop**:

- only three of the ten run rooms contain an enemy;
- the boss room is empty and repeats forever;
- death and quitting a run both discard the run;
- most item stats are displayed but do not affect combat;
- the save system stores stats and item IDs, not run progress, health, cash, or
  stack quantities.

This documentation describes the repository as it actually is at branch
`RoomGeneration`, commit `09a7711`. At the time of writing the working tree
contains documentation changes only; no script, scene, or resource was edited.
The old docs were stale in several important places; see
[Corrections](#corrections-to-older-docs).

---

## Quick start

1. Install **Godot 4.7.2** (standard build, no C# required). The project declares
   Forward+ and Jolt Physics.
2. Open Godot, choose **Import**, and select `project.godot`.
3. Let the first import finish. It compiles the editor addons and can take a
   minute.
4. Press **F5**. The main menu appears. Click **Play Game**.

The main scene is `Scenes/UI/main_menu.tscn`. **Play Game** loads
`Scenes/Managers/game_manager.tscn`, which owns the hub, the player, and the room
container.

If resources appear missing after moving or renaming files, close the editor,
delete `.godot/`, and re-import. `.godot/` is generated and gitignored.

---

## Controls

All bindings come from `project.godot`.

| Action | Input | What it does |
| --- | --- | --- |
| Move | `W` `A` `S` `D` | Camera-relative horizontal movement |
| Dash | `Space` | Short speed burst while moving |
| Attack | Left mouse button | Swings the player's weapon toward the cursor |
| Interact | `E` | Picks up loot, talks to the shopkeeper |
| Pause | `Esc` | Opens/closes the pause menu |
| Inventory | `Tab` or `I` | Opens/closes the inventory; pauses the game |
| Debug console | `§` (physical key 167) | Shows/hides the debug log |
| Reset / kill player | `R` | Immediately kills the player and respawns at the hub |

`attack` is bound to mouse button 1 with `device = -1`, so it works on all
pointing devices. It is **not** the broken keyboard binding described in older
versions of the README.

While the debug console is visible, `E` also adds `+1` to `max_health`, and
`E` tells every loaded enemy to die. The console starts **hidden**, so those
debug behaviours are dormant on a normal launch, but they still ship in the
build. See [Known problems](docs/known-problems.md).

---

## What works

| Area | State |
| --- | --- |
| Main menu, animated 3D backdrop, Play and Quit | Working |
| Hub with shopkeeper dialogue and item pickups | Working |
| Player movement, camera, model turning, gravity | Working, with movement aligned to the isometric camera |
| Idle / Move / Dash / Hurt / Death state machine | Working, though hurt stun and dash duration are not what the constants suggest |
| Mouse attack, weapon cooldown, attack hitbox, health damage | Working |
| Enemy chase, windup, attack, hurt, death, cash reward | Working for the bat; the ghost is not placed in any run room |
| Room generation, weighted choices, door spawning, depth tracking | Working, but the pool and depth logic are incomplete |
| Room clear detection and loot spawning | Working, but only combat rooms 04–06 contain enemies |
| Inventory screen, equipment slots, tooltips, auto-equip | Working; drag/drop only exchanges bag slots, gear slots are click-only |
| Equipment bonuses for max health, move speed, and attack | Working |
| Save/load of base stats and equipped/stored item IDs | Working, with a small and lossy format |
| Settings | Not implemented; buttons only write to the debug log |
| Win condition | Not implemented; the boss repeats |
| Run resume, cash persistence, kill statistics | Not implemented or not wired |

## What does not work yet

- **No boss or elite enemies.** Combat rooms 01–03, both elite rooms, the boss
  room, and the treasure room spawn no enemies and therefore clear immediately.
- **No win condition.** `RunManager` sends a boss again after every boss room,
  forever, and `is_final_door` is never read.
- **No run save.** Quitting during a run is warned about, then the run is
  discarded without saving. The pause menu's warning quit path also leaves
  `RunManager.is_run_active` true.
- **Combat statistics.** Defence, crit chance, crit multiplier, i-frames,
  life steal, attack speed, and attack size are surfaced in the UI but not read
  by the damage pipeline.
- **Weapons are mostly cosmetic.** Equipping a weapon changes `total.attack`,
  but the player's `Weapon` component uses one fixed scene and one fixed
  cooldown; `WeaponData` is unused.
- **Equipment visuals.** Equipped models are not attached to the player.

The complete, itemized register is [docs/known-problems.md](docs/known-problems.md).

---

## Documentation

Start at [docs/README.md](docs/README.md).

| Document | Contents |
| --- | --- |
| [Getting started](docs/getting-started.md) | Install, controls, layers, autoloads, editor plugins, headless checks |
| [Architecture](docs/architecture.md) | Scene flow, ownership, autoloads, scene inventory, folder map |
| [Run generation](docs/run-generation.md) | Room pool, depth, weighted choice, `BaseRoom`, doors, spawn markers |
| [Player](docs/player.md) | Controller, state machine, camera, attack, save/inventory hooks |
| [Combat](docs/combat.md) | Health, weapon, attacks, hit detection, damage and death |
| [Enemies](docs/enemies.md) | Enemy scenes, state machine, navigation, animation, rewards |
| [UI](docs/ui.md) | Menu, HUD, inventory screen, pause, interaction, debug console |
| [Save and stats](docs/save-and-stats.md) | `PlayerStats`, `GameData`, save format, version gate, load timing |
| [Inventory](docs/inventory.md) | Item resources, equipment, stacking, manager behaviour, item catalog |
| [Conventions](docs/conventions.md) | Naming, scene ownership, layers, resource identity, testing |
| [Known problems](docs/known-problems.md) | Current issue register with severity and evidence |
| [Stats roadmap](docs/stats-plan.md) | Intended item-effect and weapon model; clearly not implemented |
| [Character plan](docs/character-plan.md) | Planned shared components for players, enemies and props; weapons; chunk order |
| [Developer notes](docs/kaspers-notes.md) | Design ideas and observations kept from the original notes |
| [Adding rooms](docs/guides/adding-rooms.md) | Editor workflow for a complete new room |
| [Adding items](docs/guides/adding-items.md) | Editor workflow for item resources, pickups, and loot |

---

## Repository state

- Branch: `RoomGeneration`
- HEAD: `09a7711` (`Merge branch 'main' into RoomGeneration`)
- Working tree: documentation changes only (uncommitted)
- Engine: Godot 4.7.2, Forward+, Jolt Physics
- Save version: `6` (stats renamed on `StrategySystem`)
- Save slot: `user://save_slot_1.tres` (hardcoded)

The remote is `AverageKasper/skeleton-go-up`, the folder and project name are
`numbers-go-up` / `NumbersGoUp`, and the in-game title is
`Skeleton Go UP!!!!`. Changing `config/name` changes the `user://` directory and
orphans existing saves.

## Corrections to older docs

The previous documentation was not reliable. In particular:

- **Attack works.** It is bound to the left mouse button, not a nonexistent
  keyboard device.
- **The debug console starts hidden,** not visible.
- **`HealthComponent` does damage and both the player and enemies can die.**
- **The inventory UI exists.** Equipment, bag, tooltips, bag-to-bag drag/drop,
  and auto-equip are present; gear slots are click-only.
- **The currently documented branch and save version are wrong.** The project
  is on `RoomGeneration`, save version `5`.
- **All room scenes use `SpawnPoint`.** The old `SpawnPosition` typo and the
  resulting origin spawn are no longer present.
- **Only combat rooms 04, 05, and 06 contain an enemy.** The other seven run
  rooms — combat 01–03, elite 01–02, boss, and treasure — are empty.

Use the source and this documentation together. Where they disagree, the source
wins and the discrepancy belongs in [Known problems](docs/known-problems.md).

*China #1*
