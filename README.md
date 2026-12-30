# SkeletonGoUp (Originally NumbersGoUp)

A first-person-to-isometric 3D dungeon prototype made in **Godot 4.7.2**. The game
boots into a main menu, loads a persistent character, starts runs from a hub, and
swaps rooms underneath a player-owned camera as you walk through doors.

The project is a playable prototype with a menu, hub, persistent player data,
room generation, melee enemies, and stationary gargoyles that fire projectiles.
It is not a finished game: runs have no final victory state, run progress is not
saved, and some displayed stats still have no gameplay effect.

---

## Quick start

1. Install **Godot 4.7.2** (standard build, no C# required). The project declares
   Forward+ and Jolt Physics.
2. Open Godot, choose **Import**, and select `project.godot`.
3. Let the first import finish. It compiles the editor addons and can take a
   minute.
4. Press **F5**. The main menu appears. Click **Play Game**; the loading overlay
   loads the game and warms its on-demand effects and item models before the hub
   appears.

The main scene is `Scenes/UI/main_menu.tscn`. **Play Game** hands off to the
`LoadingScreen` autoload, which loads `Scenes/Managers/game_manager.tscn`. The
game manager owns the hub, the player, and the room container.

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
| Interact | `E` | Interacts with pickups, chests, the ring shop, weapon rack, and NPCs |
| Pause | `Esc` | Opens/closes the pause menu |
| Inventory | `Tab` or `I` | Opens/closes the inventory; pauses the game |
| Debug console | `0` (physical key 48) | Shows/hides the debug log |
| Reset / kill player | `R` (debug console open only) | Kills the player; the death flow returns to the hub |

`attack` is bound to mouse button 1 with `device = -1`, so it works on all
pointing devices. It is **not** the broken keyboard binding described in older
versions of the README.

The debug console starts **hidden**. While it is visible, `N` skips the current
room, `E` (the interact key) kills every loaded enemy, `P` deletes the save and
reloads, `C` grants 9999 cash, `L` opens the room picker, `+`/`-` zoom the camera,
and `,`/`.` change the pixelation size. `R` kills the player (outside an open
chest, where it rerolls the chest offers). These behaviours ship in normal builds.
See [Known problems](docs/known-problems.md).

---

## What works

| Area | State |
| --- | --- |
| Main menu, animated 3D backdrop, Play, Settings and Quit | Working |
| Hub ring shop, weapon rack, training dummy, and post-boss reward chest | Working; the wares shopkeeper is debug-only, and there are no free item pickups or generated shop room |
| Player movement, camera, model turning, gravity | Working, with movement aligned to the isometric camera |
| Idle / Move / Dash / Hurt / Death state machine | Working, though hurt stun is not what the constant suggests |
| Mouse attack, equipped weapon, cooldown, hitbox, health damage | Working; the held `WeaponData` supplies damage, reach, cooldown and swing |
| Bat/ghost chase and melee, humanoid lil-guy variants, gargoyle tracking/static fire, health and death | Implemented; regular rooms spawn bats, wizards, knights and rogues, elite rooms add ghosts/walking gargoyles, and gargoyles use `Fireball3D` |
| Room generation, combat/elite choices, floor progression and doors | Implemented; the current pool has 18 room resources, including the hub and debug gallery |
| Room clear detection and loot spawning | Implemented; enemies can be excluded from the clear count and optionally despawn on clear |
| Inventory screen, equipment slots, tooltips, auto-equip | Working; equipment-focused by default (`backpack_enabled = false`), with click-only gear slots; hats stack |
| Treasure chest choices, hub shop, ring shop, and weapon rack purchases | Working; cash is spent and purchases save |
| Equipment bonuses and ring effects | Working for max health, move speed, attack, strength, attack speed, attack velocity, attack size, crit chance, cash gain, and stance |
| Equipped visuals | Working; armour, hats, and held weapons are attached to the player model |
| Save/load of base stats, cash, equipped item IDs and rolls, rings, and weapon unlocks | Working; save schema version 8, one slot, no run checkpoint |
| Settings | Applied for volume, fullscreen, vsync, render scale and outlines; the pixel filter setting is still a no-op |
| Win condition | Not implemented; the floor cycle continues after each boss and post-boss treasure |
| Run resume and complete kill statistics | Not implemented or not wired |

## What does not work yet

- **No terminal win condition.** The configurable floor schedule sends the run
  through a boss and post-boss treasure, then starts another floor. The big boss
  that appears every five floors is a scaled placeholder, not a unique fight or
  an ending.
- **No run save.** Quitting during a run is warned about, then the run is
  discarded without saving.
- **Some combat statistics are inert.** Defence, i-frames, and life steal are
  stored in the save but are not read by the damage pipeline. The normal weapon
  crit path doubles damage instead of using `crit_multi`; that stat is only read
  by a fixed-damage strategy.
- **Backpack storage is off.** `InventoryManager.backpack_enabled` is false by
  default, so new equipment auto-equips (swapping and dropping the old item),
  non-equippable loot is rejected, and the bag/storage is not saved.
- **The wares shop is debug-only.** `Shopkeeper` is behind a `DebugOnly` node,
  so it is available only while the debug console is open. The ring shop and
  weapon rack are the normal hub shops. No generated `SHOP` room exists.
- **Pixel filter.** The setting is saved and shown but `SettingsManager` does not
  apply it.

See [Known problems](docs/known-problems.md) for remaining limitations. The
default generator uses 10 rooms per floor, one boss at room 10, one post-boss
treasure, and then the next floor; periodic treasure is disabled in the current
config. Most non-boss clears offer a combat and an elite door; near the boss
depth the next choice can be the boss alone. An elite room skips three depths.
Combat, elite, and boss rooms have enemy spawn areas; their encounters grow with
floor and depth. The treasure room is the main enemy-free room type.

---

## Documentation

Start at [docs/README.md](docs/README.md).

| Document | Contents |
| --- | --- |
| [Getting started](docs/getting-started.md) | Install, controls, layers, autoloads, editor plugins, headless checks |
| [Architecture](docs/architecture.md) | Scene flow, ownership, autoloads, scene inventory, folder map |
| [Run generation](docs/run-generation.md) | Room pool, depth, combat/elite choices, `BaseRoom`, doors, spawn markers |
| [Player](docs/player.md) | Controller, state machine, camera, attack, save/inventory hooks |
| [Combat](docs/combat.md) | Health, weapon, attacks, hit detection, damage and death |
| [Enemies](docs/enemies.md) | Bat, ghost, humanoid, and gargoyle scenes, AI, ranged fire, room-clear options |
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
- Runtime room pool: 18 `RoomData` resources, including the hub and debug gallery
- Item registry: 55 items in 8 loot tags
- Save version: 8 (`user://save_slot_1.tres`)

The documentation index is [docs/README.md](docs/README.md). Where prose and
source disagree, the source is authoritative.
