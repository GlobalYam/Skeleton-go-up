# Getting started

## Requirements

| | |
| --- | --- |
| Engine | [Godot 4.7](https://godotengine.org/) or newer (developed and verified on **4.7.2**, standard build — no C# required) |
| Language | GDScript |
| Physics | [Jolt Physics](https://github.com/joltphysics) (`3d/physics_engine="Jolt Physics"`) |
| Renderer | Forward Plus (`rendering_device/driver.windows="d3d12"` on Windows) |
| Window scaling | `canvas_items` stretch mode, `expand` aspect |

## Install and run

1. Open Godot → **Import** → select `project.godot` in this folder.
2. Let the import finish. The first import compiles the addons and can take a
   minute.
3. Press **F5**. The main menu appears; click **Play Game** to enter the world.

`.godot/` is gitignored and must not be committed. If the editor starts
reporting missing resources after a move or rename, delete `.godot/` and
re-import — stale UIDs are the usual cause.

## Controls

Defined in `project.godot` under `[input]`.

| Action | Key | Handled by |
| --- | --- | --- |
| `move_forward` | `W` | `Player.get_input()` |
| `move_backward` | `S` | `Player.get_input()` |
| `move_left` | `A` | `Player.get_input()` |
| `move_right` | `D` | `Player.get_input()` |
| `dash` | `Shift` | `PlayerMove.physics_update()` → `PlayerDash` (requires momentum) |
| `interact` | `E` | `Player._unhandled_input()` → `PlayerInteractComponent.interact()` |
| `pause` | `Esc` | `Player._unhandled_input()` → `PauseMenu.pause()` |
| `reset` | `R` | `Player._unhandled_input()` → `get_tree().reload_current_scene()` |
| `toggle_console` | `` ` `` (backtick; labelled `§` or `` ` `` depending on layout) | `DebugUI._input()` |

Two of these are development-only and ship in a normal build:

- **`R` reloads the current scene.** Not mentioned in any menu, not gated behind
  a debug flag. Because `Player._ready()` re-runs on reload, it also re-triggers
  the save load — see
  [P23 in known problems](known-problems.md#p23--r-reloads-the-scene-in-a-shipped-build).
- **`E` increments `player_stats.base_max_health` by 5** every press, guarded
  only by `if DebugUI.visible:` — which is always true. See
  [P14](known-problems.md#p14--debug-stat-mutation-shipped-in-the-interact-handler).

The dash currently does not change your speed — it writes to a read-only getter
and the value is silently discarded. (Dashing requires momentum, so pressing
`Shift` while stationary doing nothing is intentional.) See
[Player → PlayerDash](player.md#playerdash).

## Physics layers

Named in `project.godot` under `[layer_names]`.

| # | Name | Used by |
| --- | --- | --- |
| 1 | `World` | Static level geometry (floors, walls, cubes) |
| 2 | `Player` | The player `CharacterBody3D` |
| 3 | `Enemy` | **Declared and documented, but nothing sets it** |
| 4 | `NPC` | The shopkeeper |
| 5 | `Interactable` | Reserved |
| 6 | `Loot` | Reserved |
| 7 | `Hazard` | Reserved |

Observed values in the scenes:

- Player body — `collision_layer = 2`, `collision_mask = 125` (everything except
  the Player layer).
- Shopkeeper — `collision_layer = 8`, `collision_mask = 3` (World + Player).
- `Door3D` — `collision_mask = 2` (Player only). It is an `Area3D`, so
  `body_entered` fires for the player body.
- `Slime.tscn` — **sets neither `collision_layer` nor `collision_mask`**, so it
  sits on the engine defaults: layer 1 (`World`) and mask 1.

That last one matters. The player happens to mask layer 1, so the enemy blocks
the player; the reverse is not true, so **the enemy walks through the player**.
Anything you write that queries the `Enemy` layer — an attack hitbox, a homing
projectile, a "find every enemy" query — will find nothing. See
[Enemies → Collision](enemies.md#collision).

## Editor plugins

All under `addons/` and registered in `project.godot` under `[editor_plugins]`.

| Plugin | Purpose |
| --- | --- |
| `GDQuest_GDScript_formatter` | GDScript formatting and linting |
| `Todo_Manager` | Scans for `TODO` / `HACK` / `FIXME` / `NOTE` markers (replaced the old `kanban_tasks` plugin). Config in `addons/Todo_Manager/todo.cfg` |
| `phantom_camera` | Camera system — see [Player → Camera](player.md#camera) |
| `project-time-tracker` | Development time tracking into `project_time_tracker.json` (gitignored) |
| `script-ide` | Script editor enhancements |

## Verifying the project still loads

Two headless checks cover the boot chain. Run both before pushing anything that
adds a scene reference.

```bash
godot --headless --quit-after 120
godot --headless --quit-after 60 res://Scenes/Managers/game_manager.tscn
```

The first covers the main scene plus every autoload. The second is needed
because the main menu only *references* `game_manager.tscn` through an
`@export var game: PackedScene` — the player, enemy, NPC, UI and room scripts are
not parsed until you press Play Game. The second command exercises
`GameManager`, the player, its state machine, and the `SaveManager.load_game(1)`
call in `Player._ready()`.

Both currently exit `0` and are otherwise silent. The only expected warning is
the save-file one on a machine that has never saved:

```
# from the second command, on a machine with no save yet — this is P12
WARNING: Savefile doesnt exist at: user://save_slot_1.tres
     at: push_warning (core/variant/variant_utility.cpp:1033)
     GDScript backtrace (most recent call last):
         [0] load_game (res://Scripts/Managers/save_manager.gd:35)
         [1] _ready (res://Scripts/Characters/Player/player_script.gd:15)
```

The save warning is not harmless in general — it means there is no save file, so
the player runs on the scene's default stats. But it does **not** fail the load
check, and it appears on every boot of a fresh install.

> The two stale-UID warnings about `Slime_fbx.fbx` that used to appear here are
> **gone** — the enemy scene no longer instances the FBX, so it is not loaded.

### Loading devroom surfaces a bug the other two miss

`devroom.tscn` is the only scene with a `NavigationRegion3D`, and loading it
directly shows the enemy AI failing:

```bash
godot --headless --quit-after 40 res://Scenes/Levels/devroom.tscn
```

```
ERROR: Node origin and target are in the same position, look_at() failed.
   at: look_at_from_position (scene/3d/node_3d.cpp:1260)
   GDScript backtrace (most recent call last):
       [0] physics_update (res://Scripts/Characters/Enemies/enemy_combat.gd:20)
SCRIPT ERROR: Invalid access to property or key 'speed' on a base object of type
'CharacterBody3D (Enemy)'.
          at: EnemyCombat.physics_update (res://Scripts/Characters/Enemies/enemy_combat.gd:21)
```

Two errors, repeating every physics frame:

- **`speed` does not exist** on `Enemy` — the enemy never moves. See
  [P38](known-problems.md#p38--enemycombat-throws-twice-per-frame-missing-speed-and-a-degenerate-look_at).
- **`look_at()` fails** because the agent's next path point equals its own
  position. This is a second, separate defect in the same function, and it fires
  even where a navmesh exists. Guard the `look_at` with a distance check.

Neither appears in the other two checks, because the run rooms contain no enemy
until you walk into `01_combat_room` — at which point the first error starts.

### What these checks cannot tell you

A clean run means "it loads", not "it works". They will not catch:

- Anything on the input path — the dash ([P5](known-problems.md#p5--the-dash-writes-to-a-read-only-getter)),
  the debug health mutation ([P14](known-problems.md#p14--debug-stat-mutation-shipped-in-the-interact-handler)),
  or the duplicated input events ([P24](known-problems.md#p24--inputis_action_just_pressed-inside-_unhandled_input-fires-more-than-once)).
- State bugs — the dead-end combat room ([P1](known-problems.md#p1--01_combat_room-is-a-dead-end))
  and the room-enemy race ([P2](known-problems.md#p2--room-enemy-counting-counts-the-room-being-freed)).
- Silent data loss — the save bridge writes nothing ([P3](known-problems.md#p3--the-save-system-never-writes-player-stats)).
- Anything that only happens after walking through a door.

### Why a `--script` harness will not work

`--script` replaces the main loop, so the autoload singletons (`DebugUI`,
`RunManager`, `SaveManager`, `SettingsManager`) do not resolve. Any script that
compiles against them reports a spurious `Identifier not found: SaveManager`, and
anything that `load()`s a script touching them fails to compile entirely. Drive
a real scene instead — which is why every runtime claim in this documentation was
verified by running `game_manager.tscn`, not by a harness.

## Assets

| Path | Contents |
| --- | --- |
| `Assets/Skeleton/` | `skeleton.blend` — the player, and the main-menu backdrop. `GameBoyColor/` and `Variant2/` texture variants |
| `Assets/Skeleton2/` | `skeleton.fbx` — the shopkeeper. Has `License.txt` |
| `Assets/Slime/` | `Slime_fbx.fbx` plus `Slime.blend` / `Slime.glb` sources and `Textures/`. Has `Licence.txt`. **No longer referenced by any scene** — the enemy scene was reduced to a placeholder box, see [P41](known-problems.md#p41--the-slime-scene-is-a-grey-box-placeholder) |
| `Assets/Prototype/kenney_prototype-textures/` | Kenney CC0 prototype textures in six palettes. Has `License.txt` |
| `Assets/Materials/` | `PrototypeDark/Green/Light/Orange/Purple/Red.tres` — the coloured floors |
| `Assets/Easter eggs/` | `Horse.tres` (a material used on the hub platform and the door mesh) plus four images |
| `Assets/2D/UI/` | `InteractButton.png`, `dialogue_box_style.tres` |
| `Assets/KayKit Weapons/gltf/` | KayKit CC0 glTF weapon set. `sword_A.gltf` is now referenced by `Scenes/Items/Weapons/01_sword.tscn` — the first and only asset from this pack in use |
| `Assets/PSX cans/` | Unused art drop. Nested one level deep, so the real path is `Assets/PSX cans/Assets/…` |
| `Assets/Slime/textures/` | **Unreferenced duplicate folder** — see [Conventions → Case-sensitive paths](conventions.md#case-sensitive-paths) |

Two housekeeping notes:

- **No licence file is bundled for KayKit.** Every other asset pack has one next
  to it. KayKit is CC0, but add the attribution file before shipping.
- Three directories are empty and therefore invisible to git: `Scripts/Levels/`,
  `state/`, and `Scenes/Utility/StateMachines/`. They will not survive a fresh
  clone and are safe to delete.
