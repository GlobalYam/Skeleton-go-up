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
| `toggle_console` | `` ` `` / `~` | `DebugUI._input()` |

`toggle_console` is bound to `physical_keycode: 167`, which is
`KEY_QUOTELEFT` — the backtick / tilde key. Godot reports the key's *name* as
`"Section"` on a US layout, which is confusing if you are reading
`project.godot` and cross-checking against the docs. It is the same physical key.

### The debug console is a toggle, not a permanent fixture

**The debug log is not always on screen.** `DebugUI` is a `CanvasLayer` and the
`toggle_console` action flips its `visible` property:

```gdscript
func _input(event: InputEvent) -> void:
    if event.is_action_pressed("toggle_console"):
        toggle_visibility()
```

It **starts visible**, so on a fresh boot the log is on screen and `~` hides it.
This matters beyond aesthetics, because `DebugUI.visible` is the guard on two
debug behaviours that ship in a normal build:

- `E` adds `+5` to `base_max_health`, permanently. See
  [P14](known-problems.md#p14--debug-stat-mutation-shipped-in-the-interact-handler).
- `E` kills **every enemy in the room**, with no range check. See
  [P19](known-problems.md#p19--nothing-can-kill-anything-and-no-run-room-has-an-enemy-left).

Both guards evaluate to `true` from the first frame, so hiding the console does
**not** disable them — it only hides the log output. Deleting the code is the only
fix.

Three of these controls are development-only and ship in a release build:

- **`~` toggles the debug log.** Harmless, but undocumented in-game.
- **`R` reloads the current scene.** Not mentioned in any menu, not gated behind
  a debug flag. Because `Player._ready()` re-runs on reload, it also re-triggers
  the save load, so it silently discards unsaved changes. See
  [P23](known-problems.md#p23--r-reloads-the-scene-in-a-shipped-build).
- **`E` mutates a stat**, as above.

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

Note that rooms no longer count enemies by the `enemy` **group** — they count
`Enemy` **class** descendants with `find_children("*", "Enemy", true, false)`. The
group on `Slime.tscn` is now vestigial.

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

Both currently exit `0` and are otherwise silent. On a machine with a save, the
second prints:

```
loaded player stats
Game loaded succefully from user://save_slot_1.tres
```

(the typo is in the source). On a machine with no save, you get the warning
instead:

```
WARNING: No save at: user://save_slot_1.tres
     at: push_warning (core/variant/variant_utility.cpp:1033)
     GDScript backtrace (most recent call last):
         [0] load_game (res://Scripts/Managers/save_manager.gd:30)
         [1] _ready (res://Scripts/Characters/Player/player_script.gd:19)
```

A version mismatch produces a third message, and is worth recognising because it
means the player's save was refused and will be overwritten on the next quit:

```
WARNING: Save at user://save_slot_1.tres is version 3, expected 4 — discarding
```

Both exit `0` regardless. See
[Save & stats → Version gate](save-and-stats.md#version-gate-and-what-it-does-to-your-players).

> The two stale-UID warnings about `Slime_fbx.fbx` that used to appear here are
> **gone** — the enemy scene no longer instances the FBX, so it is not loaded.

### Loading devroom surfaces a bug the other two miss

`devroom.tscn` is the only scene with a `NavigationRegion3D`, and it is the only
scene that still contains a `Slime`, so loading it directly exercises the enemy
AI:

```bash
godot --headless --quit-after 40 res://Scenes/Levels/devroom.tscn
```

```
ERROR: Node origin and target are in the same position, look_at() failed.
   at: look_at_from_position (scene/3d/node_3d.cpp:1260)
   GDScript backtrace (most recent call last):
       [0] physics_update (res://Scripts/Characters/Enemies/enemy_combat.gd:20)
       [1] _physics_process (res://Scripts/Characters/Enemies/enemy_state_machine.gd:30)
```

repeating every physics frame. The `speed` error that used to accompany it is
fixed; this one is not. See
[P38](known-problems.md#p38--enemycombat-throws-every-physics-frame-degenerate-look_at).

Neither check surfaces it, because no run room contains an enemy any more.

### What these checks cannot tell you

A clean run means "it loads", not "it works". They will not catch:

- Anything on the input path — the dash ([P5](known-problems.md#p5--the-dash-writes-to-a-read-only-getter)),
  the debug health mutation ([P14](known-problems.md#p14--debug-stat-mutation-shipped-in-the-interact-handler)),
  or the duplicated input events ([P24](known-problems.md#p24--inputis_action_just_pressed-inside-_unhandled_input-fires-more-than-once)).
- Data bugs — `add_item()` appending past its own capacity
  ([P30a](known-problems.md#p30a--add_item-appends-past-the-backpack-so-max_storage_slots-means-nothing)),
  or equipment not being saved
  ([P17](known-problems.md#p17--equipment-is-not-saved)).
- State bugs — room progress and the fact that quitting mid-run does not save the
  run ([P18](known-problems.md#p18--run-progress-is-not-part-of-the-save)).
- Anything that only happens after walking through a door.

### Why a `--script` harness will not work

`--script` replaces the main loop, so the autoload singletons (`DebugUI`,
`RunManager`, `SaveManager`, `SettingsManager`) do not resolve. Any script that
compiles against them reports a spurious `Identifier not found: SaveManager`, and
anything that `load()`s a script touching them fails to compile entirely. Drive a
real scene instead — which is why every runtime claim in this documentation was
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