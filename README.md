# NumbersGoUp

A first-person-to-isometric 3D dungeon prototype made in **Godot 4.7.2**. The game
boots into a main menu, loads a persistent character, starts runs from a hub, and
swaps rooms underneath a player-owned camera as you walk through doors.

The project is a playable prototype with a menu, hub, persistent player data,
room generation, melee enemies, and stationary gargoyles that fire projectiles.
It is not a finished game: runs have no final victory state, run progress is not
saved, and several displayed stats still have no gameplay effect.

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
| Interact | `E` | Interacts with pickups/chests and talks to the shopkeeper |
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
| Hub shop, shopkeeper, training dummy | Working; no free hub pickups or generated shop room |
| Player movement, camera, model turning, gravity | Working, with movement aligned to the isometric camera |
| Idle / Move / Dash / Hurt / Death state machine | Working, though hurt stun and dash duration are not what the constants suggest |
| Mouse attack, weapon cooldown, attack hitbox, health damage | Working |
| Bat/ghost chase and melee, gargoyle tracking/static fire, health and death | Implemented; gargoyles use `Fireball3D` |
| Room generation, weighted choices, floor progression and doors | Implemented; the current pool has 16 room resources |
| Room clear detection and loot spawning | Implemented; enemies can be excluded from the clear count and optionally despawn on clear |
| Inventory screen, equipment slots, tooltips, auto-equip | Working; drag/drop only exchanges bag slots, gear slots are click-only |
| Treasure chest choices and hub purchases | Working; cash is spent and purchases save |
| Equipment bonuses for max health, move speed, and attack | Working |
| Save/load of base stats, cash, and equipped/stored item IDs | Working; save schema version 6, one slot, no run checkpoint |
| Settings | Placeholder controls; settings are not fully applied |
| Win condition | Not implemented; the floor cycle continues after each boss and post-boss treasure |
| Run resume and complete kill statistics | Not implemented or not wired |

## What does not work yet

- **No terminal win condition.** The configurable floor schedule sends the run
  through a boss and post-boss treasure, then starts another floor.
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

See [Known problems](docs/known-problems.md) for remaining limitations. The
default generator uses 10 rooms per floor, a treasure trigger every 5 rooms, a
boss at room 10, then a post-boss treasure before the next floor. Combat, elite,
and boss rooms have enemy spawn areas; their encounters can grow with floor and
depth. The treasure room is the main enemy-free room type.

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
| [Enemies](docs/enemies.md) | Bat, ghost, and gargoyle scenes, AI, ranged fire, room-clear options |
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

## Project details

- Engine: Godot 4.7.2, Forward+, Jolt Physics
- Main scene: `Scenes/UI/main_menu.tscn`
- Runtime room pool: 16 `RoomData` resources, including the hub
- Save version: 6 (`user://save_slot_1.tres`)

The documentation index is [docs/README.md](docs/README.md). Where prose and
source disagree, the source is authoritative.
