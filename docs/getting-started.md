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

---

## Controls

Defined in `project.godot` under `[input]`.

| Action | Key | Bound device | Handled by | Works? |
| --- | --- | --- | --- | --- |
| `move_forward` | `W` | all | `Player.get_input()` | ✅ |
| `move_backward` | `S` | all | `Player.get_input()` | ✅ |
| `move_left` | `A` | all | `Player.get_input()` | ✅ |
| `move_right` | `D` | all | `Player.get_input()` | ✅ |
| `attack` | `Space` | **`device=16`** | `PlayerIdle` / `PlayerMove` → `Player.attack()` | ❌ **never fires** |
| `dash` | `Shift` | all | `PlayerMove.physics_update()` → `PlayerDash` (requires momentum) | ✅ |
| `interact` | `E` | all | `Player._unhandled_input()` → `PlayerInteractComponent.interact()` | ✅ |
| `pause` | `Esc` | all | `Player._unhandled_input()` → `PauseMenu.pause()` | ✅ |
| `reset` | `R` | all | `Player._unhandled_input()` → `get_tree().reload_current_scene()` | ✅ |
| `toggle_console` | `` ` `` / `~` | all | `DebugUI._input()` | ✅ |

### The attack key is broken and it is a one-character fix

Every other action is bound with `"device":-1`, meaning "all devices". The
`attack` action is bound with `"device":16`:

```ini
attack={
"deadzone": 0.2,
"events": [Object(InputEventKey,"resource_local_to_scene":false,"resource_name":"","device":16, ... "physical_keycode":32 ...)]
}
```

Real keyboard events arrive on device `0`. **Verified** by feeding a synthetic
key event through `Input.parse_input_event()`:

```
move_forward keycode=87  device=-1
attack      keycode=32  device=16
interact    keycode=69  device=-1

is_action_just_pressed('attack')      after Space down = false
is_action_pressed('attack')           after Space down = false
is_action_just_pressed('move_forward') after W down   = true
```

So `PlayerIdle.physics_update()` and `PlayerMove.physics_update()` never see the
action, `Player.attack()` is never called, and the whole
`Weapon` → `Attack` → `HealthComponent` chain is unreachable from input. The code
underneath it is correct — see [Combat](combat.md). See
[P52](known-problems.md#p52--the-attack-input-is-bound-to-a-nonexistent-device).

### `toggle_console` reads as "Section" in `project.godot`

It is bound to `physical_keycode: 167`, which is `KEY_QUOTELEFT` — the backtick /
tilde key. Godot reports the key's *name* as `"Section"` on a US layout, which
is confusing if you are cross-checking `project.godot` against this table. It is
the same physical key.

### Three controls are development-only and ship in a release build

- **`~` toggles the debug log.** Harmless, but undocumented in-game.
- **`R` reloads the current scene.** Not mentioned in any menu, not gated behind
  a debug flag. Because `Player._ready()` re-runs on reload it also re-triggers
  the save load, so it silently discards unsaved changes. See
  [P23](known-problems.md#p23--r-reloads-the-scene-in-a-shipped-build).
- **`E` mutates a stat**, as described in [Debug console](#the-debug-console-is-a-toggle-not-a-permanent-fixture).

### The debug console is a toggle, not a permanent fixture

**The debug log is not always on screen.** `DebugUI` is a `CanvasLayer` and the
`toggle_console` action flips its `visible` property:

```gdscript
func _input(event: InputEvent) -> void:
    if event.is_action_pressed("toggle_console"):
        toggle_visibility()
```

It **starts visible**, so on a fresh boot the log is on screen and `` ` `` hides
it. This matters beyond aesthetics, because `DebugUI.visible` is the guard on two
debug behaviours that ship in a normal build:

- `E` adds `+5` to `base_max_health`, permanently. See
  [P14](known-problems.md#p14--debug-stat-mutation-ships-in-the-interact-handler).
- `E` kills **every enemy in the room**, with no range check. See
  [P19](known-problems.md#p19--the-run-has-no-combat-and-nothing-can-die).

Both guards evaluate to `true` from the first frame, so hiding the console does
**not** disable them — it only hides the log output. Deleting the code is the only
fix.

---

## Physics layers

Named in `project.godot` under `[layer_names]`.

| # | Value | Name | Used by |
| --- | --- | --- | --- |
| 1 | 1 | `World` | Static level geometry, **and the enemy** |
| 2 | 2 | `Player` | The player `CharacterBody3D`, and `Attack` / `Door3D` masks |
| 3 | 4 | `Enemy` | **Declared and documented, but nothing sets it** |
| 4 | 8 | `NPC` | The shopkeeper |
| 5 | 16 | `Interactable` | `InteractComponent` — the player masks it |
| 6 | 32 | `Loot` | Reserved |
| 7 | 64 | `Hazard` | Reserved |
| 8 | 128 | `Components` | `HitboxComponent`, `HurtboxComponent` |

Observed values in the scenes:

| Node | `collision_layer` | `collision_mask` |
| --- | --- | --- |
| `Player` (`skellington.tscn`) | `2` | `125` — World, Enemy, NPC, Interactable, Loot, Hazard |
| `Shopkeeper` | `8` | `3` — World + Player |
| `Slime` (`Slime.tscn`) | *unset* → `1` (World) | *unset* → `1` (World) |
| `Door3D` | *unset* → `1` | `2` (Player only) |
| `Attack` (`Attack.tscn`) | `0` | `31` — World, Player, Enemy, NPC, Interactable |
| `InteractComponent` | `16` (Interactable) | `0` |
| `PlayerInteractComponent` | `0` | `16` (Interactable) |
| `HitboxComponent` | `128` (Components) | `128` |
| `HurtboxComponent` | `128` (Components) | `128` — **and the node cannot instantiate**, see [P58](known-problems.md#p58--hurtboxcomponent-is-an-area2d-script-on-an-area3d-node) |

Two consequences worth understanding before you write any combat code:

- **The enemy is on the `World` layer, not `Enemy`.** `Slime.tscn` sets neither
  `collision_layer` nor `collision_mask`, so it inherits the engine defaults. The
  player happens to mask layer 1, so the enemy blocks the player; the reverse is
  not true, so **the enemy walks through the player**. Any code that queries the
  `Enemy` layer — an attack hitbox, a homing projectile, a "find every enemy"
  query — will find nothing. `Attack`'s mask includes layer 1, which is why player
  attacks happen to reach the slime. See
  [Enemies → Collision](enemies.md#collision) and
  [P32](known-problems.md#p32--the-enemy-is-not-on-the-enemy-physics-layer).
- **`Attack` is on no layer at all** (`collision_layer = 0`). It is a pure sensor.
  That is correct for a hitbox; it means attacks cannot themselves be blocked or
  queried by anything that tests the attack layer.

Rooms count enemies by the `Enemy` **class** with
`find_children("*", "Enemy", true, false)`, not by the `enemy` **group**. The
group on `Slime.tscn` is vestigial.

---

## Editor plugins

All under `addons/` and registered in `project.godot` under `[editor_plugins]`.

| Plugin | Purpose |
| --- | --- |
| `GDQuest_GDScript_formatter` | GDScript formatting and linting |
| `Todo_Manager` | Scans for `TODO` / `HACK` / `FIXME` / `NOTE` markers (replaced the old `kanban_tasks` plugin). Config in `addons/Todo_Manager/todo.cfg` |
| `phantom_camera` | Camera system — see [Player → Camera](player.md#camera) |
| `project-time-tracker` | Development time tracking into `project_time_tracker.json` (gitignored) |
| `script-ide` | Script editor enhancements |

---

## Verifying the project still loads

Two headless checks cover the boot chain. Run both before pushing anything that
adds a scene reference.

```bash
godot --headless --quit-after 120
godot --headless --quit-after 60 res://Scenes/Managers/game_manager.tscn
```

The first covers the main scene plus every autoload. The second is needed because
the main menu only *references* `game_manager.tscn` through an
`@export var game: PackedScene` — the player, enemy, NPC, UI, room and combat
scripts are not parsed until you press Play Game. The second command exercises
`GameManager`, the player, its state machine, the `WeaponComponent`, and the
`SaveManager.load_game(1)` call in `Player._ready()`.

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

repeating every physics frame. Neither of the two checks above surfaces it,
because no run room contains an enemy any more. See
[P38](known-problems.md#p38--enemycombat-throws-every-physics-frame-degenerate-look_at).

### What these checks cannot tell you

A clean run means "it loads", not "it works". They will **not** catch:

- Anything on the input path — including the fact that `attack` never fires
  ([P52](known-problems.md#p52--the-attack-input-is-bound-to-a-nonexistent-device)),
  the dash, the debug health mutation
  ([P14](known-problems.md#p14--debug-stat-mutation-ships-in-the-interact-handler)),
  or the duplicated input events
  ([P24](known-problems.md#p24--inputis_action_just_pressed-inside-_unhandled_input-fires-more-than-once)).
- Data bugs — equipment not being saved
  ([P17](known-problems.md#p17--equipment-is-not-saved)), or `equip_item()`
  destroying items on a failed swap
  ([P51](known-problems.md#p51--equipping-while-the-backpack-is-full-destroys-the-item)).
- State bugs — run progress
  ([P18](known-problems.md#p18--run-progress-is-not-part-of-the-save)) and the
  fact that quitting mid-run does not save
  ([P29](known-problems.md#p29--the-quit-warning-works-but-the-run-is-not-discarded-cleanly)).
- Anything that only happens after walking through a door — which is most of run
  generation, including the depth double-count
  ([P48](known-problems.md#p48--run-depth-increments-twice-per-room-entry)).

### Why a `--script` harness will not work

`--script` replaces the main loop, so the autoload singletons (`DebugUI`,
`RunManager`, `SaveManager`, `SettingsManager`) do not resolve. Any script that
compiles against them reports a spurious `Identifier not found: SaveManager`, and
anything that `load()`s a script touching them fails to compile entirely.

**Drive a real scene instead.** Create a throwaway `.tscn` that instances
`game_manager.tscn` and run it with `godot --headless res://that.tscn`. That is
how every runtime claim in this documentation was verified.

---

## Assets

| Path | Contents |
| --- | --- |
| `Assets/Skeleton/` | `skeleton.blend` — the player, and the main-menu backdrop. `GameBoyColor/` and `Variant2/` texture variants |
| `Assets/Skeleton2/` | `skeleton.fbx` — the shopkeeper |
| `Assets/3D/` | Shared props: `Hub_scenes/` (`arch`, `ring_display_box`, `target_dummy`), `blender_files/` (`hub_walls`, `displaybox`, `training_dummy`), `pillar`, `pot_01`, `coffin_01`, `dungeon_door`, `frog_statue` |
| `Assets/Prototype/kenney_prototype-textures/` | Kenney CC0 prototype textures in six palettes. Has `License.txt` |
| `Assets/Materials/` | `PrototypeDark/Green/Light/Orange/Purple/Red.tres` — the coloured floors |
| `Assets/Easter eggs/` | `Horse.tres` (a material used on the hub platform and the door mesh) plus ten images, most of which are used as **room reward icons** |
| `Assets/2D/UI/` | `InteractButton.png`, `dialogue_box_style.tres` |
| `Assets/KayKit Weapons/gltf/` | KayKit CC0 glTF weapon set. `sword_A.gltf` is the only asset from this pack in use, via `Scenes/Items/Weapons/01_sword.tscn` |
| `Assets/PSX cans/` | Unused art drop. Nested one level deep, so the real path is `Assets/PSX cans/Assets/…` |

### The enemy has no art

There is no `Assets/Slime/` folder. `Slime.tscn` is a **default 1×1×1 grey box**
with a default `BoxShape3D`; the model, its trimesh collision, its
`AnimationPlayer` and its ability container were all deleted in `9bb0f8a`. The
sibling `Assets/3D/Hub_scenes/target_dummy.tscn` exists and could be adapted. See
[P41](known-problems.md#p41--the-slime-scene-is-a-grey-box-placeholder).

### Housekeeping

- **No licence file is bundled for KayKit.** Every other asset pack has one next
  to it. KayKit is CC0, but add the attribution file before shipping.
- Three directories are empty and therefore invisible to git: `Scripts/Levels/`,
  `state/`, and `Scenes/Utility/StateMachines/`. They will not survive a fresh
  clone and are safe to delete.