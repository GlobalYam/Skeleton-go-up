# NumbersGoUp

**Game Project 3** — a 3D Godot prototype focused on player movement, basic enemy AI combat, NPC interaction, a **procedural room-generation / run flow**, and a **main menu + pause menu** shell around it all.

The app boots into a `MainMenu`, which launches a `GameManager` world that hosts a *hub* arena and swaps in procedurally chosen rooms underneath a `LevelContainer`, with the player owned by the manager rather than by individual rooms. A hub door starts a branching, dungeon-style run that descends through combat / treasure / elite rooms. The numbers-go-up gameplay itself is not implemented yet: there is no loot, no equipment, no health, no death, and no win condition.

> **Naming:** three different names are in play and they are easy to confuse.
>
> | Where | Name |
> | --- | --- |
> | GitHub remote / repo | `AverageKasper/skeleton-go-up` |
> | Folder, `config/name` | `numbers-go-up` / `NumbersGoUp` (this is the `user://` save dir name) |
> | In-game title (`main_menu.tscn`, `pause_menu.tscn`) | `Skeleton Go UP!!!!` |
>
> Pick one before shipping; `config/name` in particular is baked into every save path.

> **Documentation status:** verified against branch `Inventory` at `e123347`
> (Godot 4.7.2). This pass re-derived every claim from the source and from
> headless runs rather than copying it forward, so several things that were true
> last time are now wrong: the `PlayerData` → `PlayerStats` refactor landed, the
> `Inventory` work was merged (PR #6), and the room scenes gained spawn markers.
> Problems that have been fixed are no longer listed as open — see
> [Resolved problems](#resolved-problems) — and nine new ones have been added.
> See [Known problems](#known-problems).

---

## Quick start

1. Install **Godot 4.7+** (standard build, no C# needed). Verified on 4.7.2.
2. Open Godot → **Import** → select `project.godot` in this folder.
3. Let the import finish (first import compiles the addons; it can take a minute).
4. Press **F5** to run. The `MainMenu` appears — click **Play Game**.

> **Do not commit `.godot/`** — it is already in `.gitignore`. If the editor ever starts erroring about missing resources, delete `.godot/` and re-import.

> **Before you push:** run the two headless load checks in
> [Verifying the project still loads](#verifying-the-project-still-loads). The
> game is in a state where it *loads* cleanly but a single `Shift` press
> permanently breaks movement ([P16](#p16--the-dash-is-broken-again-and-this-time-it-softlocks-the-player))
> and the save file does not record your stats
> ([P17](#p17--populate_save_data-is-a-no-op-so-player-stats-are-never-written-to-a-new-save)),
> so "it opened without an error" is a much weaker signal than it looks.

---

## What this project runs on

- **Engine:** [Godot 4.7](https://godotengine.org/) (project config `config/features=PackedStringArray("4.7", "Forward Plus")`)
- **Rendering:** Forward Plus renderer (`rendering_device/driver.windows="d3d12"` on Windows)
- **Physics:** [Jolt Physics](https://github.com/joltphysics) engine (`3d/physics_engine="Jolt Physics"`)
- **Language:** GDScript
- **Window scaling:** canvas-items stretch mode with expand aspect

### Editor plugins (all under `addons/`)

| Plugin | Purpose |
| --- | --- |
| `GDQuest_GDScript_formatter` | GDScript formatting/linting |
| `Todo_Manager` | In-editor TODO/HACK/FIXME scanner (replaced the old `kanban_tasks` plugin; config in `addons/Todo_Manager/todo.cfg`) |
| `phantom_camera` | Camera system (see [Player camera](#player-camera)) |
| `project-time-tracker` | Development time tracking (`project_time_tracker.json`) |
| `script-ide` | Script editor enhancements |

### Autoloads (registered in `project.godot`)

| Autoload | Source | Role |
| --- | --- | --- |
| `PhantomCameraManager` | PhantomCamera addon | Camera manager singleton |
| `DebugUI` | `Scenes/Utility/debug_ui.tscn` | On-screen debug log (see [Debug UI](#debug-ui-on-screen-console)) |
| `RunManager` | `Scenes/Managers/run_manager.tscn` | Run/depth state + room selection; emits `room_change_requested` for `GameManager` to act on (see [Run & room generation](#run--room-generation)) |
| `SaveManager` | `Scripts/Managers/save_manager.gd` | Serialises a `SaveGame` to `user://save_slot_<n>.tres` (see [Stats & save system](#stats--save-system)) |
| `SettingsManager` | `Scripts/Managers/settings_manager.gd` | `ConfigFile` at `user://settings.cfg` — **currently inert**, see [docs](docs/save-and-stats.md#4-settings-settingsmanager) |

> `SaveManager` and `SettingsManager` are **script** autoloads — they point straight at a `.gd` and have no backing `.tscn`, unlike `RunManager`. Both simply `extends Node`.

> `DebugUI` and `RunManager` are **autoload node names, not `class_name` classes**. They resolve as global identifiers at runtime, which is why they will not resolve inside a `--script` harness that replaces the main loop.

---

### Project structure

```
Assets/                Art assets: player/enemy models, prototype textures, materials, UI icons
Resources/
  Characters/Player/average_skeleton.tres   Default PlayerStats resource assigned to the player scene
  Rooms/               RoomData resources describing each runnable room
    Combat/            Three combat rooms (01–03)
    Elite/             One elite room
    Treasure/          One treasure room
    Boss/              One boss room
Scenes/
  Characters/
    Player/skellington.tscn    The player character (root node named "Player", group "player")
    Enemies/Slime.tscn         Slime enemy (FBX model + AI)
    NPC/Shopkeeper.tscn        Interactable shop NPC with dialogue
  Components/                  Reusable interact components (Area3D-based)
  Levels/
    hub.tscn                   The arena hub — walls, ground, shopkeeper, and the run-starting door
    devroom.tscn               Dev/test room (floor, player, slime)
    Rooms/                     Room scenes used by the run generator
      base_room.tscn           Base room layout (floor + door-spawn markers + SpawnPosition)
      Combat/ Elite/ Treasure/ Boss/   Room variants (same layout, different prototype materials)
  Managers/
    game_manager.tscn          World root (environment, light, LevelContainer, Player)
    run_manager.tscn           RunManager autoload scene with the room_pool wired up
  UI/
    main_menu.tscn             MAIN SCENE — title screen with a 3D skeleton backdrop
    pause_menu.tscn            In-game pause overlay (instanced inside the player's GameUI)
    game_ui.tscn               Player HUD (interact prompt + dialogue box)
  Utility/
    debug_ui.tscn              DebugUI autoload scene
    Generation/door_3d.tscn    Door that requests the next room
    StateMachines/             Empty directory (unused)
Scripts/
  Characters/
    Player/                    Player controller + player state machine
    Enemies/                   Enemy base, AI state machine, ability system
    NPC/shopkeeper.gd          Shopkeeper interaction + dialogue handler
  Components/                  InteractComponent / PlayerInteractComponent
  Managers/
    game_manager.gd            GameManager logic — swaps rooms + repositions the player
    save_manager.gd            SaveManager autoload — reads/writes SaveGame to user://
    settings_manager.gd        SettingsManager autoload — ConfigFile at user://settings.cfg
    inventory_manager.gd       InventoryManager — STUB, not wired up (see P13, P21)
  Resources/                   Every serialisable Resource, in one place
    save_game.gd               SaveGame  — root save object
    player_stats.gd            PlayerStats — the stat block (base / bonus / total), see P17
    game_data.gd               GameData   — lifetime stat block
    room_data.gd               RoomData   — moved here from Scripts/Utility/Generation/
    item_data.gd               ItemData   — item base, for the inventory work (see P13)
    equipment_data.gd          EquipmentData — ItemData + slot type + stat bonuses
    equipment_slot.gd          EquipmentSlot — enum only, no Resource behind it
  UI/
    main_menu.gd               Title screen logic (3D backdrop tween, Play/Quit)
    pause_menu.gd              Pause overlay logic (pause/resume, save, back to main menu)
    game_ui.gd                 GameUI HUD logic (interact icon + dialogue box)
  Utility/
    debug_ui.gd                DebugUI autoload script
    state.gd                   Generic enemy State base
    Generation/                RunManager, BaseRoom, Door3D
docs/
  save-and-stats.md            Detailed stats + save/load reference and known problems
state/                         Empty directory (unused)
```

> `Scripts/Levels/` also exists but is empty, as do `Scenes/Utility/StateMachines/` and `state/`. Git does not track empty directories, so they will vanish on a fresh clone — they are safe to delete.

> `base_room.tscn` is a **template, not a runnable room** — it is not in
> `RunManager.room_pool` and `GameManager` never instantiates it. Note that its
> spawn marker is called `SpawnPosition` while every real room and
> `game_manager.gd` use `SpawnPoint`, so copying the template to make a new room
> will silently drop the player at the origin. See [P25](#p25--base_roomtscn-is-a-template-not-a-room-and-its-spawn-marker-has-the-wrong-name).

### Not-yet-integrated work

`Scripts/Resources/item_data.gd`, `equipment_data.gd`, `equipment_slot.gd` and
`Scripts/Managers/inventory_manager.gd` are a **new, unfinished inventory/equipment
layer**. Nothing references them: no scene instances an `ItemData`, no `.tres`
item exists, `Assets/KayKit Weapons/` has no scene or script pointing at it, and
`InventoryManager` is not registered as an autoload (it is a `class_name` only,
so it is never instantiated anywhere). One of its methods is also literally
unfinished — see [P21](#p21--inventorymanager-is-incomplete-aside-from-being-unwired).
There are now **three** unbridged inventory arrays — `Player.inventory`,
`PlayerStats.inventory` (both `Array[EquipmentData]`) and
`InventoryManager.inventory` (`Array[ItemData]`) — plus a fourth concept,
`InventoryManager.equipment`, the seven equipped slots, which has no
serialisation at all. See [P13](#p13--the-inventory--equipment-layer-is-orphaned-stub-code).

### Root-level files

- `project.godot` — engine configuration (project name `NumbersGoUp`, main scene, input map, physics layers, autoloads)
- `project_time_tracker.json` — dev-time tracking data (gitignored)
- `icon.svg` — project icon
- `README.md` — this file; see `docs/save-and-stats.md` for the save/stats deep dive

---

## Controls (input map)

Defined in `project.godot` under `[input]`:

| Action | Key | Used by |
| --- | --- | --- |
| `move_forward` / `move_backward` | `W` / `S` | `Player.get_input()` |
| `move_left` / `move_right` | `A` / `D` | `Player.get_input()` |
| `dash` | `Shift` | `PlayerMove` |
| `interact` | `E` | `Player._unhandled_input` → `PlayerInteractComponent.interact()` |
| `pause` | `Esc` | `Player._unhandled_input` → `PauseMenu.pause()` |
| `reset` | `R` | `Player._unhandled_input` → `get_tree().reload_current_scene()` |
| `toggle_console` | `` ` `` (backtick/tilde, the key left of `1`; labeled `§` and / or `` ` `` depending on keyboard layout) | `DebugUI._input` |

> **`R` is a debug key that ships in the build.** It was added in `9839d5a`
> alongside the stat refactor and is not mentioned anywhere in the game's own
> UI. See [P23](#p23--r-reloads-the-scene-in-a-shipped-build).
>
> `PlayerDash` is nominally driven by `dash`, but the dash state is currently
> unreachable in practice — see [P16](#p16--the-dash-is-broken-again-and-this-time-it-softlocks-the-player).

---

## Physics layers

Named layers (`3d_physics/layer_N` in `project.godot`):

| Layer | Bit | Used by |
| --- | --- | --- |
| `World` | 1 | Static level geometry (floor, walls, cubes) |
| `Player` | 2 | Player `CharacterBody3D` (`collision_layer = 2`) |
| `Enemy` | 3 | Enemy characters (Slime) |
| `NPC` | 4 | Shopkeeper (`collision_layer = 8`) |
| `Interactable` | 5 | Reserved for interactable objects |
| `Loot` | 6 | Reserved |
| `Hazard` | 7 | Reserved |

Example masks:
- Player body: `collision_layer = 2`, `collision_mask = 125` → collides with everything except the Player layer itself (World/Enemy/NPC/Interactable/Loot/Hazard).
- Shopkeeper: `collision_layer = 8`, `collision_mask = 3` → World + Player.
- Door3D: `collision_mask = 2` → Player only.

> The `Enemy` layer (bit 3, value 4) is **declared in `project.godot` and
> documented, but nothing uses it**: `Slime.tscn` sets no `collision_layer` or
> `collision_mask` at all, so the slime sits on the engine defaults — layer 1
> (`World`) and mask 1. The player happens to mask layer 1, so the slime does
> block the player, but that is a coincidence rather than intent; the reverse is
> not true, so the slime **walks straight through the player**. Anything you
> later write that queries the `Enemy` layer (an attack hitbox, a homing
> projectile, a "find me the enemies" query) will find nothing. Separately, no
> node in the project is in the **`enemy` group** that `BaseRoom` counts; see
> [P19](#p19--no-node-is-in-the-enemy-group-so-every-room-clears-instantly).

---

## Scene flow

```
Boot
 └─ MainMenu  (main scene)                  ── Play Game ──┐
      │  3D skeleton spins in a SubViewport               │
      │  Settings = no-op stub                            ▼
      └──────────────────────────────────────────► GameManager (world root)
                                                        ├─ LevelContainer ── Hub
                                                        │                    ├─ Door3D (is_hub_door)
                                                        │                    └─ Shopkeeper
                                                        └─ Player (skellington)
                                                             ├─ GameUI
                                                             │    └─ PauseMenu
                                                             └─ PlayerInteractComponent

In-run:  Esc ──► PauseMenu ── Quit ──► change_scene_to_file(main_menu) ──► back to Boot
         clearing a room ──► two Door3D spawn ──► walk into one ──► next room
```

The **main scene** is `Scenes/UI/main_menu.tscn` (`run/main_scene="uid://qhl1dfc2uht3"`). `game_manager.tscn` is *not* the main scene — it is the scene the main menu swaps into on **Play Game**.

Only two things in the project change the whole tree via `change_scene_to_*`:

| From | To | Call |
| --- | --- | --- |
| `MainMenu` | `game_manager.tscn` | `get_tree().change_scene_to_packed(game)` — `game` is an `@export var game: PackedScene` on the menu root |
| `PauseMenu` | `main_menu.tscn` | `get_tree().change_scene_to_file(MAIN_MENU_SCENE)` — **loaded lazily by path, see [Conventions & gotchas](#conventions--gotchas)** |

Everything else (hub → combat → elite → …) happens *inside* the `GameManager` world by swapping children of `LevelContainer`; the SceneTree root is never replaced.

---

## How the systems work

### Main menu (`Scripts/UI/main_menu.gd`)

A full-rect `Control` that doubles as a 3D showcase:

- **`Background`** (a `Node3D`) holds a `SubViewportContainer` → `SubViewport` (1152×648, `render_target_update_mode = 4` = *Always*) with a `Camera3D` at `y ≈ 7.4` inside it.
- **The `skeleton` instance and the `WorldEnvironment` are siblings of the `SubViewport`, not children of it** — they sit directly under `Background`. So the render is not actually isolated into the viewport: the backdrop 3D world is the same world the rest of the scene would use, and only the camera is scoped to the sub-viewport. It happens to look right because the main menu contains no other camera.
- `_ready()` creates an infinite looping tween spinning the skeleton a full `TAU` over 4 seconds.
- **Play Game** → `change_scene_to_packed(game)`.
- **Settings** → prints `"No Settings Yet"` to `DebugUI` (stub).
- **Quit** → `get_tree().quit()`.

The title label (a `RichTextLabel` with `[rainbow][wave]…[/wave][/rainbow]`) reads `Skeleton Go UP!!!!` in both this menu and the pause menu — see the naming note at the top of this file.

Button signals are wired in the scene file to `_on_play_button_pressed`, `_on_settings_button_pressed`, `_on_quit_button_pressed`.

### Pause menu (`Scripts/UI/pause_menu.gd`)

`class_name PauseMenu`, a full-rect `Control` in the **`pause_menu` group**, instanced inside `game_ui.tscn` (so it lives under `Player`), with `process_mode = 3` (`PROCESS_MODE_ALWAYS`).

- It is **hidden and unpausing on `_ready`** — the game always boots unpaused.
- `pause()` shows it and sets `get_tree().paused = true`; `resume()` hides it and unpauses. `Player._unhandled_input` calls `pause()` on the `pause` action (`Esc`).
- `process_mode = ALWAYS` is **required**: a paused SceneTree stops GUI input on nodes that inherit pause, so without it the Resume/Settings/Quit buttons would be dead the moment the menu opened.
- **Resume** → `resume()`. **Settings** → `DebugUI` stub. **Quit** → `SaveManager.save_game(1)`, unpause, then `change_scene_to_file(MAIN_MENU_SCENE)`.
- It is found via `get_tree().get_first_node_in_group("pause_menu")` (cached on `Player` in `_ready`), not via a hard node path.

> Quitting saves **slot 1, hardcoded** — there is no slot UI, and the player auto-loads slot 1 on spawn. The run itself is discarded: `RunManager.current_depth` / `current_room` are not in the save (see [P4](docs/save-and-stats.md#p4--run-progress-is-not-part-of-the-save-at-all)). Because the pause menu is instanced under the player, quitting mid-run *does* attempt to save stats — but on a fresh install that write records defaults, not what you played with, see [P17](#p17--populate_save_data-is-a-no-op-so-player-stats-are-never-written-to-a-new-save). Either way you resume in the hub at depth 1.

### Player camera

The player scene uses **PhantomCamera3D**: an isometric-style follow camera (`follow_mode = 2`, `follow_offset = Vector3(8, 12, 8)`, damping enabled, `top_level`), with a `Camera3D` + `PhantomCameraHost` underneath. The camera sits at an angled isometric view rather than a plain first/third-person camera.

### Player (`Scripts/Characters/Player/`)

**`player_script.gd`** (`class_name Player`, `extends CharacterBody3D`) is the player body (root node in `skellington.tscn` is named `Player`, in the **`player`** group). It is now a very thin node — **the whole stat block moved into a resource in `e123347`**:

```gdscript
var inventory: Array[EquipmentData] = []
var pause_menu: PauseMenu
var target_pos
@export_category("Player Stats")
#NOTE: This could be used as a class system if we have time at the end,
#each class would have different base stats by creating new PlayerStat Resources
@export var player_stats: PlayerStats
```

- **There are no individual stat properties on the player any more.** No `speed`, no `move_speed`, no `max_health`, no `damage`, no `stamina`. `player_stats` is a `PlayerStats` resource assigned in the scene to `Resources/Characters/Player/average_skeleton.tres` (all fields at their defaults), and the code reads `player_stats.total_move_speed` off it. See [Stats & save system](#stats--save-system).
- **The dash is broken again, and this time it locks the player up.** `PlayerDash` still assigns to `player.move_speed`, which no longer exists — see [P16](#p16--the-dash-is-broken-again-and-this-time-it-softlocks-the-player). The `speed` → `move_speed` fix in `8263076` was undone by the `Player.player_stats` refactor two commits later.
- **Debug code left in the interact handler**, still committed and still live: pressing `E` also does `player_stats.base_max_health += 5` and `DebugUI.print(...)`, wrapped in `if DebugUI.visible:`. That guard is meaningless — a `CanvasLayer` is `visible` by default and `debug_ui.tscn` never sets `visible = false`, so the branch is always taken in a normal build. See [P14](#p14--debug-stat-mutation-shipped-in-the-interact-handler).
- **Hardcoded save autoload:** `_ready()` calls `SaveManager.load_game(1)` unconditionally, so every single player spawn silently reads `user://save_slot_1.tres`. There is no load UI and no way to start a new game — see [P15](#p15--the-player-hardcodes-a-save-slot-and-autoloads-on-every-_ready).
- **Hidden reload key:** `R` (`reset`) calls `get_tree().reload_current_scene()` — see [P23](#p23--r-reloads-the-scene-in-a-shipped-build).
- **Both input checks use the wrong idiom.** `_unhandled_input` takes an `event` parameter and then ignores it, calling `Input.is_action_just_pressed(...)` for `interact`, `pause` and `reset`. That form re-fires on *any* input event that arrives while the action is held or buffered, not just the one that pressed it — see [P24](#p24--inputis_action_just_pressed-inside-_unhandled_input-fires-more-than-once).
- `get_input()` samples `Input.get_vector("move_left", "move_right", "move_forward", "move_backward")`, converts it to world space via the body's basis, and sets horizontal velocity directly from `player_stats.total_move_speed`. With no input it lerps velocity back to zero with `move_toward`, using `total_move_speed` as the *per-physics-frame* step — so deceleration is effectively instant and there is no accel/decel tuning at all. (This is not a state bug: `velocity` is `Vector3.ZERO` when resting, so Idle↔Move transitions do fire correctly.)
- The `skeleton` model rotates to face the movement direction (`look_at` toward `global_position - velocity`, i.e. the opposite way, which works because the imported `skeleton.blend` instance is pre-rotated 180° on Y in the scene file).
- `_physics_process(delta)` applies gravity when airborne (using `get_gravity()`) and calls `move_and_slide()`. The parameter is untyped, unlike the rest of the codebase.
- `_unhandled_input` triggers `%PlayerInteractComponent.interact()` when `interact` is pressed, and `pause_menu.pause()` when `pause` is pressed (null-guarded, so the player still works if no pause menu is present).
- `populate_save_data(stats)` / `load_from_save_data(stats)` are now **one line each**, and the first one is a no-op — see [P17](#p17--populate_save_data-is-a-no-op-so-player-stats-are-never-written-to-a-new-save) and [P18](#p18--the-player-and-savemanager-share-one-playerstats-object-after-any-load).

The player scene (`skellington.tscn`) hierarchy:
```
Player (CharacterBody3D, Player script, group "player", player_stats = average_skeleton.tres)
├── PhantomCamera3D (isometric follow camera, top_level)
├── Camera3D
│   └── PhantomCameraHost
├── skeleton (skeleton.blend model, faces movement direction)
│   └── CollisionShape3D (inherited from the imported blend, disabled)
├── CollisionShape3D (capsule, height 2.25)
├── PlayerStateMachine
│   ├── PlayerIdle
│   ├── PlayerMove
│   └── PlayerDash
├── GameUI (HUD)
│   └── PauseMenu
└── PlayerInteractComponent (Area3D, unique name %PlayerInteractComponent)
```

### Player state machine

**`player_state_machine.gd`** is a generic `Node` that:

1. Scans its children for `PlayerState` nodes and registers them in a dictionary (keyed by lowercased node name).
2. Calls `enter()` on the exported `initial_state` (in the scene: `PlayerIdle`).
3. Forwards `_process` → `update()` and `_physics_process` → `physics_update()` to the current state.
4. Handles transitions: states emit `player_state_transitioned(self, "statename")`; the machine ignores transitions from any state that isn't the current one, calls `exit()` on the old state and `enter()` on the new one. (No debug logging — the player states are silent.)

**`player_state.gd`** (`class_name PlayerState`, `extends Node`) is the abstract base for player states (signal `player_state_transitioned`; no-op `enter/exit/update/physics_update`).

States:

- **`PlayerIdle`** (`player_idle.gd`) — sets velocity to zero on entry, calls `player.get_input()` every physics frame; transitions to `playermove` when velocity becomes non-zero.
- **`PlayerMove`** (`player_move.gd`) — drives the player via `player.get_input()`; transitions to `playeridle` when velocity is zero, or `playerdash` when `dash` (`Shift`) is pressed.
- **`PlayerDash`** (`player_dash.gd`) — is supposed to store `normal_speed = player.move_speed`, boost to `dash_speed` (exported, default **30**), accumulate `dash_timer += 10 * delta` until it reaches `dash_time` (exported, default **2**) while spinning the skeleton on the spot via `rotate_object_local`, then restore the speed, re-sample input, and transition to `playermove` or `playeridle`.
  **All three of those `player.move_speed` references are now runtime errors** because `Player` no longer has a `move_speed` property. The consequence is worse than a broken dash: `enter()` throws on line 14, so the state is entered anyway, and then `physics_update()` throws on line 25 *before* it can call `get_input()` or emit a transition — **every physics frame, forever**. The player is stuck in `PlayerDash` with no input response for the rest of the session. Verified headlessly:

  ```
  SCRIPT ERROR: Invalid access to property or key 'move_speed' on a base object of
  type 'CharacterBody3D (Player)'.
            at: PlayerDash.enter (res://Scripts/Characters/Player/player_dash.gd:14)
  SCRIPT ERROR: Invalid assignment of property or key 'move_speed' ... (repeats)
            at: PlayerDash.physics_update (res://Scripts/Characters/Player/player_dash.gd:25)
  ```

  See [P16](#p16--the-dash-is-broken-again-and-this-time-it-softlocks-the-player). Note that the two older fixes in this area — `speed` → `move_speed`, and `dash_speed`/`dash_time` tuning — were both committed and both are correct; only the property *source* is wrong now. The dash also does not cost stamina and grants no i-frames, even though `base_iframes` exists in the stat block.

### Enemy AI (`Scripts/Characters/Enemies/`)

**`enemy_base.gd`** (`class_name Enemy`, `extends CharacterBody3D`) is the enemy root: calls `move_and_slide()` every physics frame and logs to `DebugUI` on `_ready`. It has **no health, no damage intake and no death handling**. The Slime scene also brings a concave triangle-mesh collision shape generated from the FBX.

> `Slime.tscn` is **not in the `enemy` group** and sets no collision layers — see
> [Physics layers](#physics-layers) and
> [P19](#p19--no-node-is-in-the-enemy-group-so-every-room-clears-instantly).

**`enemy_state_machine.gd`** is a generic `Node` with one important job beyond the player machine: it **auto-wires dependencies**. On `_ready` it:

1. Locates the enemy's `AnimationPlayer`, trying in order: `Model/Slime_fbx/AnimationPlayer` → root `AnimationPlayer` → `Model/AnimationPlayer`.
2. Locates the enemy's `AbilityContainer`.
3. Registers `State` children, connects their `state_transitioned` signal, and calls `set_references(enemy, anim_player, ability_container)` on every state that implements it.
4. Enters `initial_state` and logs the registered state names.
5. Logs every transition to `DebugUI` as *"Current Enemy State: …"*.

**`state.gd`** (`class_name State`) is the *generic* enemy-state base, separate from `PlayerState` (a small duplication — both define the same signal/enter/exit/update/physics_update shape, and the enemy states also use a `set_references()` convention that `State` does not declare).

Enemy states (Slime, all under `StateMachine` in `Slime.tscn`):

- **`EnemyIdle`** (`idle.gd`) — wander behaviour: `randomize_wander()` picks a random horizontal direction plus a wander duration (2–4 s) and idle duration (1–3 s). Plays `idle`/`walk`/`wander` animations depending on speed. Every frame it measures the **horizontal** distance (x/z only) to the player (from the `player` group) and transitions to **`follow`** when within `detect_range` (default 10).
- **`EnemyFollow`** (`follow.gd`) — chases the player's horizontal position while outside `min_attack_range` (default 2), accelerating with `move_toward`. Transitions to **`idle`** if the player is lost or farther than `max_follow_range` (default 15), and to **`attack`** when close enough. Stops the animation player on exit.
- **`EnemyAttack`** (`attack.gd`) — stops the enemy, pulls a random ability from the `AbilityContainer`, plays the ability's animation, and waits for `animation_finished` before calling `ability.execute(enemy, player)`. After the ability's `cooldown_timer` amount of time it returns to `follow`. If there's no ability, player, or matching animation it falls back to a 0.5 s timer. `animation_finished` is disconnected defensively both in the handler and in `exit()` to avoid leaking connections.

> **Enemy states are never removed from the world.** `EnemyBase` has no health or death logic, so `on_enemy_killed()` (see [Run & room generation](#run--room-generation)) has nothing to call it yet.

### Ability system

Designed as a data-driven "attack toolbox" for enemies:

- **`ability_container.gd`** (`class_name AbilityContainer`) — scans children for `EnemyAbility` nodes and indexes them by lowercased name. `get_ability()` returns a **random** ability (there is a `#TODO: Make the abilities weighted` comment in the code). The container's `cooldown_timer` export is unused.
- **`enemy_ability.gd`** (`class_name EnemyAbility`) — base class with `cooldown_timer` (3.0), `animation_name` (`"attack"`), and an `execute(enemy, player)` stub.
- **`melee_attack.gd`** (`class_name MeleeAttack` extends `EnemyAbility`) — instantiates an exported melee visual `PackedScene`, flattens the enemy→player direction to the horizontal plane, places it `attack_offset_distance` (2.0) in front of the enemy, calls `look_at`, and adds it to `get_tree().current_scene`. The `damage` export (10.0) exists but **no damage is applied**.

> **The melee visual is never actually spawned, so the "it leaks" concern is
> currently theoretical.** `Slime.tscn` leaves `melee_visual_scene` **empty**, so
> `execute()` takes the early `if not melee_visual_scene` branch and returns after
> logging. The leak is a real bug waiting to happen the moment someone assigns
> the export — nothing ever calls `queue_free()` on the instance — but it is not
> happening today. The `damage` field is unused either way.

### Interaction system

Two cooperating `Area3D` components, both `SphereShape3D` with radius 1.5:

- **`interact_component.gd`** (`class_name InteractComponent`) — attached to *interactables* (e.g. the Shopkeeper's `InteractComponent` node in `Shopkeeper.tscn`). On `interact()` it resolves the parent locally and forwards to `parent.on_interact()`. It is purely a passive trigger — **it has no `area_entered`/`area_exited` handlers of its own.** (This used to declare a `var parent = Node3D` member — i.e. assign the *class* to the variable — and fill it in `_ready`; that was fixed in `e123347`.)
- **`player_interact_component.gd`** (`class_name PlayerInteractComponent`) — attached to the *player* (`%PlayerInteractComponent`, marked unique-name-in-owner). Its `area_entered` / `area_exited` signals **are** wired in `player_interact_component.tscn`. It tracks the currently overlapping `InteractComponent`, shows the interact icon through `GameUI` (`hide_all()` clears everything when the target leaves), and its `interact()` calls the tracked interactable's `interact()` and clears the tracking.

> Because detection lives entirely on the **player** side, an interactable is only ever detected by whichever player is overlapping it — relevant if a room ever wrongly contains a second player.
>
> `_on_area_exited` clears `current_interactable` and calls `hide_all()` **unconditionally**, without checking whether the area that left was the one being tracked. With two interactables in range, walking out of one hides the other's prompt and drops the tracking for both. The shopkeeper is currently the only interactable, so this is latent.

The only current interactable is the **Shopkeeper** (`shopkeeper.gd`, `class_name Shopkeeper`, `extends CharacterBody3D`): it grabs its `GameUI` from the `game_ui` group in `_ready`, and `on_interact()` plays the taunt animation (`skeleton-skeleton|taunt`) on its model's `AnimationPlayer` **and** shows a dialogue box with one of six random placeholder lines ("I am Mr. Bones, i will eat your bones!", the bread-bank speech, "It's dangerous to go alone!", etc.).

### Game UI (`Scripts/UI/game_ui.gd`)

`class_name GameUI`, a full-rect `Control` in the **`game_ui`** group, with:

- **`InteractIcon`** (MarginContainer → CenterContainer → TextureRect showing `Assets/2D/UI/InteractButton.png`) — `show_interact_icon()` / `hide_interact_icon()`.
- **`DialogueBox`** (VBoxContainer → HBoxContainer → RichTextLabel) — `show_dialogue_box()` / `hide_dialogue_box()`, and `dialogue_label_text(text)` which types the text out via a tween driving `visible_ratio` from `0.0` over `text.length() * duration_per_character` (default 0.03 s per character; overridden to 0.02 in the scene).
- **`PauseMenu`** — instanced here, see [Pause menu](#pause-menu-scriptsuipause_menugd).

Both icon and dialogue box are hidden by default on `_ready`.

### Debug UI (on-screen console)

`debug_ui.gd` (`extends CanvasLayer`) implements a lightweight on-screen log:

- `DebugUI.print(text)` queues messages with a per-line expiry (`log_duration`, default 5 s), rebuilds a `RichTextLabel`, and starts a cleanup coroutine that awaits `create_timer()` until messages expire. The cap is `if _log_queue.size() > 30: remove_at(0)`, checked *before* the append, so the queue peaks at 31 lines.
- The `toggle_console` action (`` ` `` key) toggles the whole `CanvasLayer`'s visibility. **The `CanvasLayer` is visible by default** and `debug_ui.tscn` never hides it, so the log is on screen in a normal build. That matters beyond aesthetics: it is the (ineffective) condition guarding the debug stat mutation in [P14](#p14--debug-stat-mutation-shipped-in-the-interact-handler).
- Systems log to it: enemy initialization, state-machine setup, state transitions, ability loading/execution, room initialization (`BaseRoom` logs its own node name), and UI stubs.
- The script's own header comment says it came from an AI tool and is unrelated to the actual game.

### Run & room generation

The run system is spawned from the hub and runs inside the `GameManager` world (it does not replace the SceneTree root):

**`run_manager.gd`** (autoload `RunManager`, `extends Node`) is the single source of run state:

- `RoomType` enum lives on `RoomData` (`COMBAT, TREASURE, ELITE, SHOP, BOSS`) and is referenced as `RoomData.RoomType.*`; `SHOP` is defined but no shop rooms exist yet and it is never rolled.
- `signal room_change_requested(next_room_data: RoomData)` — the decoupled way to change rooms. `GameManager` listens and does the actual level swap.
- `@export room_pool: Array[RoomData]` and `@export max_depth: int = 10`. `room_pool` is populated in **`Scenes/Managers/run_manager.tscn`** with all six room resources; a `#TODO: Automate room pool array by finding the room datas in the filestructure` remains in the script.
- `start_new_run()` — resets `current_depth` to 1 and requests a **random combat room** from the pool. **Called by the hub door.**
- `request_room_change(data)` — sets `current_room` and emits `room_change_requested(data)`.
- `get_next_choices(count = 2)` returns the rooms offered as the next two doors. If the next depth would reach `max_depth`, it returns a single random boss room. Otherwise it rolls a weighted room type — always combat below depth 3, then 50 % combat / 25 % treasure / 25 % elite — and picks unique rooms of that type from the pool (up to 20 attempts to fill `count`).

Verified depth progression (headless run of the real `GameManager`):

| depth | choices offered |
| --- | --- |
| 1, 2 | combat only |
| 3–8 | 50/25/25 combat / treasure / elite |
| 9 | `[01Boss]` |
| 10 | `[01Boss]` |
| 11, 12, … | `[01Boss]` — **forever** |

> **There is no win condition.** The `next_depth >= max_depth` branch has no
> "you beat the run" case, so clearing the boss room simply offers another boss
> room. Nothing in the project can ever set `GameData.runs_beaten`, and there is
> no "you escaped" screen — the core goal of the game is unimplemented. See
> [P20](#p20--there-is-no-win-condition-the-boss-room-repeats-forever).

**`room_data.gd`** (`class_name RoomData`, `extends Resource`) — the data container: `room_name`, `room_type`, `room_scene` (PackedScene), `reward_icon` (Texture2D). Room resources live in `Resources/Rooms/`:

| Resource | `room_type` | Scene | Reward icon |
| --- | --- | --- | --- |
| `Combat/01Combat.tres` | `0` (Combat — default, unset) | `Combat/01_combat_room.tscn` | `ImScaredOfTheDark.jpg` |
| `Combat/02Combat.tres` | `0` (Combat — default, unset) | `Combat/02_combat_room.tscn` | `ImScaredOfTheDark.jpg` |
| `Combat/03Combat.tres` | `0` (Combat — default, unset) | `Combat/03_combat_room.tscn` | `ImScaredOfTheDark.jpg` |
| `Treasure/01Treasure.tres` | `1` (Treasure) | `Treasure/01_treasure_room.tscn` | `SkeletonSmokin.jpg` |
| `Elite/01Elite.tres` | `2` (Elite) | `Elite/01_elite_room.tscn` | `MindBogglingEffects.png` |
| `Boss/01Boss.tres` | `4` (Boss) | `Boss/01_boss_room.tscn` | `SkeletonSmokin.jpg` |

> The three combat `.tres` files rely on `room_type` defaulting to `0`. That
> works, but it means "unset" and "combat" are indistinguishable — a room with a
> typo in its type silently becomes a combat room rather than erroring.

**`base_room.gd`** (`class_name BaseRoom`, `extends Node`, the script on every room scene's root):

- `door_scene` is `preload()`ed from `door_3d.tscn` (a static preload is safe here — `Door3D` sits *below* `BaseRoom` in the graph and references nothing back up).
- On `_ready` it collects the `Marker3D` children of `DoorSpawnMarkers` into `door_spawners`, counts nodes in the **`enemy`** group as `enemies_remaining`, logs its own node name to `DebugUI`, and calls `on_room_cleared()` immediately if there are none.
- **The enemy count is global, not per-room.** `get_tree().get_nodes_in_group("enemy")` is not scoped to this room, so it would count enemies in the previous room during the frame that room is being freed, and would count the slime in `devroom.tscn` if that scene were ever loaded alongside. It is also always zero today, because no node is in the `enemy` group — see [P19](#p19--no-node-is-in-the-enemy-group-so-every-room-clears-instantly).
- `on_enemy_killed()` decrements the count — **it has no callers yet**, because enemies are never destroyed.
- `on_room_cleared()` asks `RunManager.get_next_choices(2)` and instantiates a `Door3D` on each available door-spawn marker, calling `setup_door(choice)` to display the reward icon. If fewer choices come back than markers exist (e.g. the forced boss room), the extra markers simply stay empty.
- There is no teardown logic, so a room that is being `queue_free()`d can still spawn doors or trigger them during the frame it dies.

**`door_3d.gd`** (`class_name Door3D`, `extends Area3D`) — a stationary door (capsule collision **radius 0.2686**, 1×2×0.5 box mesh with the "Horse" material, `Sprite3D` above it at `y = 1.5`, `collision_mask = 2` → player only, `body_entered` wired to `_on_body_entered` in the scene). It has two exports for the hub instance: `is_hub_door` and `starting_room_data`. `_ready` calls `setup_door(starting_room_data)` when it's the hub door. `setup_door(data)` marks it active and shows `data.reward_icon` (hiding the sprite if there's no icon). On body entered:

- **hub door** → `RunManager.start_new_run()` (note: the actual first room is the random combat pick from `start_new_run()`, *not* `starting_room_data` — that field only pre-displays the door's reward icon).
- **normal door** → increments `RunManager.current_depth`, calls `RunManager.request_room_change(target_room_data)`, and only *then* sets `is_active = false`.

> The guard is now `if not is_active or not body.is_in_group("player")` — the old
> `and` (which made active doors fire on any body) was fixed in `e123347`, and
> `is_active = false` was moved to *after* the room-change request so the door
> cannot be re-entered mid-transition. One residual: the hub door never sets
> `is_active = false`, which is currently harmless only because
> `start_new_run()` synchronously causes the hub (and this door) to be freed.

**`game_manager.gd`** is the actual scene switcher for room changes (see below).

**Room scenes** (`Scenes/Levels/Rooms/`) all share the base layout: a 10×10 `CSGBox3D` floor (each variant swaps the prototype material — red for `01Combat`/boss/`base_room`, dark for `02Combat`, light for `03Combat`, orange for elite, purple for treasure), a `DoorSpawnMarkers` node with two `Marker3D` children (`DoorSpawn1` / `DoorSpawn2`), and a `SpawnPoint` marker. The three combat rooms carry a second `CSGBox3D` (a raised section / obstacle).

> `e123347` added the missing `SpawnPoint` markers to all six real rooms and
> removed the stray second `Skellington` instance from `01_combat_room.tscn`, so
> the two most confusing "the player appears twice / the player appears at the
> origin" bugs are gone. The marker is still misnamed in the *template*
> `base_room.tscn` — see [P25](#p25--base_roomtscn-is-a-template-not-a-room-and-its-spawn-marker-has-the-wrong-name).

> **Under construction:** the rooms are geometry-only right now — no enemies, so every room "clears" and spawns doors immediately. Enemy placement, `on_enemy_killed()` hookup, and actual room rewards/loot are the obvious next steps. Note that simply dropping a `Slime` into a room will *not* fix the "clears instantly" behaviour, for the reason in [P19](#p19--no-node-is-in-the-enemy-group-so-every-room-clears-instantly).

### GameManager

`Scenes/Managers/game_manager.tscn` is the **playable world root** (loaded by the main menu, *not* the project's main scene). Scripted by `Scripts/Managers/game_manager.gd` (`extends Node3D`, no `class_name`):

- `@onready var level_container: Node3D = $LevelContainer` and `@onready var player: Player = $Player` (the `skellington.tscn` instance owned by the manager).
- `_ready` connects `RunManager.room_change_requested` → `_on_room_change_requested`, which:
  1. `queue_free()`s every child of `LevelContainer` (the hub, or the previous room),
  2. instantiates `data.room_scene` as a `BaseRoom` and adds it under `LevelContainer`,
  3. copies the `SpawnPoint` marker's `global_position` **and** `global_rotation` onto the player, or drops the player at `Vector3.ZERO` if the marker is missing.
- Provides the `WorldEnvironment` (black sky + glow) and `DirectionalLight3D`, and starts with `Hub` already instanced under `LevelContainer`.
- It implements **neither** `populate_save_data` nor `load_from_save_data`, so the whole `GameData` half of the save system is dead — see [P3](docs/save-and-stats.md#p3--gamedata-is-never-populated-or-restored).

> Because `_ready` only listens for `room_change_requested`, the *hub* is placed in the scene by hand rather than by `GameManager`. If you change the starting room, edit `LevelContainer` in the scene file.
>
> `queue_free()` is **deferred to the end of the frame**, but `add_child(new_level)`
> happens immediately — so for one frame the old room and the new room are both
> under `LevelContainer`, and the old room's still-active `Door3D` areas are
> still in the world. Since the player is teleported into the new room in the same
> call, a fast player can clip a stale door. Calling `remove_child()` before
> `queue_free()`, or awaiting, would close the window.
>
> The `Vector3.ZERO` fallback is now dead code: all six real rooms have a
> `SpawnPoint`. It is still a useful safety net, but the template room's marker
> has the wrong name, so it is exactly the case that would trigger it.

### The hub

`Scenes/Levels/hub.tscn` is the prototype arena: a large hexagon `Ground`, a `Cube` plus six `Wall` static bodies and one extra `StaticBody3D` (a platform, using the "Horse" easter-egg material), its own `WorldEnvironment` + two `DirectionalLight3D`s, the **`Door3D`** hub door (`is_hub_door = true`, `starting_room_data = Resources/Rooms/Combat/01Combat.tres`), and the `Shopkeeper` NPC.

The player is *not* part of the hub — it lives in the `GameManager`.

`Scenes/Levels/devroom.tscn` is a separate sandbox — flat floor, the player, and one `Slime` enemy — useful for testing combat in isolation. It is **not referenced by anything**; open it manually to use it.

### Stats & save system

Added on branch `SaveLoad-and-PlayerStats`, merged into `main` as PR #5 (`8553aa0`),
then **rewritten** on `Inventory` in `9839d5a` / `e123347` and merged as PR #6
(`7b83b75`). Full reference, including a worked guide for adding new stats, lives
in **[`docs/save-and-stats.md`](docs/save-and-stats.md)**.

The data model has changed shape twice and is now a **base + bonus → total**
design on a single `PlayerStats` resource. The save file format changed with it
(`PlayerData` → `PlayerStats`, fields `max_health` → `base_max_health`, `damage` →
`base_attack`), so **any save written by an older build will load without error
and silently reset every field** — there is no version gate. Read
`docs/save-and-stats.md` before changing any of it.

> **The save system is currently broken in the direction you would least expect.**
> Loading works; **saving does not.** `Player.populate_save_data()` is a one-line
> no-op, so on a fresh install the game writes a save file full of default stats
> and throws away everything the player has. It only *looks* like it works after
> a load, because `load_from_save_data()` hands the player the *same object* the
> save manager is holding. See [P17](#p17--populate_save_data-is-a-no-op-so-player-stats-are-never-written-to-a-new-save)
> and [P18](#p18--the-player-and-savemanager-share-one-playerstats-object-after-any-load).

**Resources** (all in `Scripts/Resources/`, all `extends Resource`):

| Class | File | Fields |
| --- | --- | --- |
| `SaveGame` | `save_game.gd` | `version: int = 1`, `player_stats: PlayerStats`, `game_data: GameData` |
| `PlayerStats` | `player_stats.gd` | nine `base_*` exports, nine `bonus_*` vars, nine `total_*` getters, `current_health`, `inventory: Array[EquipmentData]`, `signal stats_changed` |
| `GameData` | `game_data.gd` | `play_time: float`, `runs_beaten: int`, `killed_enemies: Dictionary` |
| `RoomData` | `room_data.gd` | moved here from `Scripts/Utility/Generation/`; not part of the save |
| `ItemData` | `item_data.gd` | `id`, `name`, `description`, `icon`, `is_stackable`, `max_stack_size` — unused, see [P13](#p13--the-inventory--equipment-layer-is-orphaned-stub-code) |
| `EquipmentData` | `equipment_data.gd` | extends `ItemData`; `equipment_slot_type` + seven `bonus_*` stats — unused |
| `EquipmentSlot` | `equipment_slot.gd` | enum only (`NONE`…`RING_2`); **not** a `Resource` |

The nine stats are `max_health`, `move_speed`, `attack`, `attack_speed`,
`attack_size`, `defence`, `crit_chance`, `crit_multi`, `iframes`. `base_*` is
exported and saved, `bonus_*` is recomputed from equipment at runtime, and
`total_*` is a `base + bonus` getter that can never drift.

`SaveGame` pre-instantiates both sub-resources, so the manager can write into
them without null checks. `version` is now `int = 1` — but it is never read
back, **and it is never even written to the file**, because it equals the
default and Godot omits default-valued properties from `.tres` output. Save files
in the wild contain no version marker at all; see [P7](docs/save-and-stats.md#p7--version-is-never-validated-and-never-even-written).

**Managers:**

- **`SaveManager`** (autoload, `Scripts/Managers/save_manager.gd`) — `save_game(slot: int) -> bool` and `load_game(slot: int) -> bool`, writing `user://save_slot_<slot>.tres` via `ResourceSaver`/`ResourceLoader` with `CACHE_MODE_REPLACE`. It bridges to gameplay through the `"player"` and `"game_manager"` groups, calling `populate_save_data(...)` and `load_from_save_data(...)` on whatever it finds there, each guarded by `has_method`. Holds one `SaveGame` instance in `current_save`.
- **`SettingsManager`** (autoload, `Scripts/Managers/settings_manager.gd`) — `ConfigFile` at `user://settings.cfg` with `audio/master_volume` and `graphics/fullscreen`. **Entirely inert:** it reads the values and discards them, and `save_settings()` overwrites them with hardcoded constants. See [P5](docs/save-and-stats.md#p5--settingsmanager-is-entirely-inert).

**How to use it:**

```gdscript
SaveManager.save_game(0)   # → user://save_slot_0.tres, returns bool
SaveManager.load_game(0)   # → restores, returns bool
```

Both are null-guarded and method-guarded, so they are safe to call when the
player or manager does not exist — calling `save_game` from the main menu writes
a file containing default `GameData` rather than crashing.

**Three things to know before you rely on it:**

1. **There is no save/load UI.** The only real call site is the pause menu's Quit button, and `Player._ready()` force-loads hardcoded slot 1 every time it spawns. There is no "new game" path, so the first run already starts by reading a save file that may not exist.
2. **Player stats round-trip only after a load has already happened.** The `load_form_save_data` typo is long fixed, but the write path is now an empty method — see [P17](#p17--populate_save_data-is-a-no-op-so-player-stats-are-never-written-to-a-new-save). `GameData` is still never populated — see [P3](docs/save-and-stats.md#p3--gamedata-is-never-populated-or-restored).
3. **Run progress is not saved at all.** `RunManager.current_depth` and `current_room` are not in `GameData`, so a load resumes in the hub at depth 1 regardless of how far you got. See [P4](docs/save-and-stats.md#p4--run-progress-is-not-part-of-the-save-at-all).

Saves live in `user://`, which is per-machine and not synced:
`~/.local/share/godot/app_userdata/NumbersGoUp/` on Linux,
`%APPDATA%\Godot\app_userdata\NumbersGoUp\` on Windows,
`~/Library/Application Support/Godot/app_userdata/NumbersGoUp/` on macOS.

---

## Conventions & gotchas

### Never create a scene dependency cycle

This is the single most dangerous mistake in this project, and it has already broken the whole project once. Godot's text resource loader cannot resolve a cycle; the second file to be parsed fails with:

```
ERROR: scene/resources/resource_format_text.cpp:293 - Parse Error: Busy. [Resource file res://…]
ERROR: Failed loading resource: res://…
```

…and because autoloads are loaded at boot, one cycle can take down the entire game — every unrelated scene in the cycle reports the error, which makes it look like something catastrophic happened to the whole project. `Parse Error: Busy` always means a cycle, never a syntax error.

The rule: **if scene A would end up reachable from scene B, A must not statically reference B.** Static references come from `@export var x: PackedScene` / `: Resource` fields, `preload()`, and instanced child nodes. Cycles are easy to create by accident when a UI overlay points back at a scene that *contains* that overlay.

The real cycle that shipped, and how it was fixed:

```
pause_menu → main_menu → game_manager → skellington(player) → game_ui → pause_menu
```

`PauseMenu` was instanced inside the player, and it held `@export var main_menu: PackedScene` pointing back at the main menu, which loads the game manager. The fix is to **not** hold a static reference across a boundary that can loop:

```gdscript
const MAIN_MENU_SCENE := "res://Scenes/UI/main_menu.tscn"

func _on_quit_button_pressed() -> void:
    get_tree().paused = false
    get_tree().change_scene_to_file(MAIN_MENU_SCENE)
```

`load()` / `change_scene_to_file()` at runtime cannot form a cycle, because nothing is being parsed at that point. Keep `@export var x: PackedScene` only when the target genuinely sits *below* A in the graph (e.g. `MainMenu` → `GameManager`, `BaseRoom` → `Door3D`, `GameUI` → `PauseMenu`).

**Before committing a new scene reference, check for a cycle.** A quick check that needs no tooling — if you can draw a path from the new target back to the referencing scene through `ext_resource` and instanced nodes, you'll get `Parse Error: Busy`.

### Pausing

- Anything that must keep working while `get_tree().paused == true` needs `process_mode = PROCESS_MODE_ALWAYS` (3) or `WHEN_PAUSED` (2). A paused SceneTree stops input and processing on nodes that inherit pause, so an un-annotated pause menu is unusable.
- A full-screen pause overlay should start with `visible = false` and hide itself on `_ready`, otherwise the game boots paused. The inverse-condition form (`if visible: pause() else: unpause()`) gets this wrong as soon as the node is visible by default.
- Unpause before `change_scene_to_*`, or the newly-loaded scene's `_ready` tweens and animations will start frozen.

### Cross-references between classes

- `class_name` gives a global type. Autoload **node names** (`DebugUI`, `RunManager`, `SaveManager`, `SettingsManager`) give a global *value* — neither resolves inside a `--script` harness, because that replaces the main loop. If you write throwaway test scripts, they will report spurious `Identifier not found` for these.
- `RoomType` used to be duplicated as an enum in **both** `Scripts/Resources/room_data.gd` and `Scripts/Utility/Generation/run_manager.gd`. That duplication is gone — `run_manager.gd` references `RoomData.RoomType` throughout (committed in `8263076`), so `room_data.gd` is the single source of truth.
- Script files are snake_case and the filename matches the `class_name`. This now holds for every script in `Scripts/`: `SaveGame.gd` was renamed to `save_game.gd` in `8263076`. The one remaining exception is `save_manager.gd` → `SaveManager`, which is deliberate, being an autoload.

### The save bridge is a duck-typed contract

`SaveManager` does not know the concrete types of the nodes it talks to. It
finds them by group and then probes for methods by **exact string name**:

```gdscript
var player = get_tree().get_first_node_in_group("player")
if player and player.has_method("populate_save_data"):
    player.populate_save_data(current_save.player_stats)
```

This guard is what makes the system fail *silently* rather than loudly: a typo
in the method name, or forgetting to add the methods to a node at all, produces
no error — the block is just skipped. When adding a save participant, keep these
names exact:

| Node group | Required methods | Currently defined? |
| --- | --- | --- |
| `player` | `populate_save_data(stats: PlayerStats)` | ✅ — but the body is a no-op, see [P17](#p17--populate_save_data-is-a-no-op-so-player-stats-are-never-written-to-a-new-save) |
| `player` | `load_from_save_data(stats: PlayerStats)` | ✅ (was misspelled `load_form_save_data`; fixed in PR #5) — but it aliases rather than copies, see [P18](#p18--the-player-and-savemanager-share-one-playerstats-object-after-any-load) |
| `game_manager` | `populate_save_data(data: GameData)` | ❌ — not implemented |
| `game_manager` | `load_from_save_data(data: GameData)` | ❌ — not implemented |

Because the lookup is by name and not by type, a `has_method` check on a
mistyped name is indistinguishable from success at the call site — and a method
that *exists* but does nothing is indistinguishable from one that works. P17 is
exactly that second case. Consider asserting in debug builds once the contract
is settled.

### Renaming or removing a property on a shared node

`Player` is a singleton in practice: `GameManager` owns one instance and reuses
it across every room. Its properties are therefore a de-facto public API
consumed by the state scripts, the save bridge, and the inspector.

This is not hypothetical — **it has now bitten the project twice on the same
field.** `player_script.gd` first renamed `speed` → `move_speed` for the stat
block, leaving `player_dash.gd` assigning to the dead `player.speed`
([P1](#resolved-problems), fixed in `8263076`). Then, two commits later,
`e123347` removed `move_speed` altogether in favour of
`player_stats.total_move_speed` — and `player_dash.gd` was not updated again.
The second regression is worse: because the error is thrown before the state
emits its transition, the player **softlocks** rather than merely losing a
speed boost. See [P16](#p16--the-dash-is-broken-again-and-this-time-it-softlocks-the-player).

The rule that follows: after changing a member on a node other scripts reach
into, `grep` for the old name across `Scripts/` **and** re-run the state machine
by hand. The headless boot check will not catch it, because it only fires on the
input path and because it does not even parse `game_manager.tscn` — see
[Verifying the project still loads](#verifying-the-project-still-loads).

Note that `Player`'s fields are written from unrelated systems, so a stat is not
private just because it is declared on one script: `player_dash.gd` reaches for
the movement speed, the pause menu triggers a save that reads them, and the
interact handler increments `base_max_health` (see [P14](#p14--debug-stat-mutation-shipped-in-the-interact-handler)).

### Case-sensitive paths

Godot resource paths are case-sensitive on Linux and case-insensitive on Windows/macOS. `Assets/Slime/textures/` and `Assets/Slime/Textures/` are two different folders on disk but collide on other platforms, and they ship with **duplicate import UIDs**:

```
WARNING: editor_file_system/editor_file_system.cpp - UID duplicate detected between
  res://Assets/Slime/textures/Slime_Green.png and res://Assets/Slime/Textures/Slime_Green.png
```

The lowercase folder holds a three-file subset of the capitalised one, and all
three files are **byte-identical** copies that carry the *same* `uid://` as their
capitalised twins — which is what produces the duplicate-UID warning. The
capitalised folder is the real one: it holds seven textures plus `Slime.psd`.
Nothing references the lowercase folder: no scene, resource or import file in
`Scenes/`, `Resources/` or `Scripts/` mentions it. It is a genuine leftover and
safe to delete (keep the capitalised one) to clear the warnings and make the
project portable:

```bash
git rm -r Assets/Slime/textures
```

### Verifying the project still loads

The fastest end-to-end check, which exercises the autoloads, the main scene, and
every scene it pulls in:

```bash
godot --headless --quit-after 120
```

Clean output means the main scene, the autoloads (`RunManager`, `SaveManager`,
`SettingsManager`, `DebugUI`, `PhantomCameraManager`) and everything the main
menu references parsed successfully. It currently passes clean on this branch
(verified against Godot 4.7.2).

> **This check has a bigger blind spot than it looks like.** The main scene is
> `main_menu.tscn`, and the menu only *references* `game_manager.tscn` through an
> `@export var game: PackedScene` — which is enough to load the file, but the
> **player, enemy, NPC, UI and room scripts are not parsed until you press Play
> Game.** To cover the whole boot chain, run the world directly:
>
> ```bash
> godot --headless --quit-after 60 res://Scenes/Managers/game_manager.tscn
> ```
>
> That exercises `GameManager`, `Player`, its state machine, and `Player._ready()`'s
> `SaveManager.load_game(1)` call. It still will not catch P14 (input path), P16
> (input path — it is a softlock, so you have to press `Shift`), P17/P19 (state,
> not parse errors), or anything that only happens on entering a room. Treat a
> clean run here as "it loads", not "it works".
>
> Note that a `--script` harness cannot be used for any of this: it replaces the
> main loop, so the autoload singletons (`DebugUI`, `RunManager`, `SaveManager`,
> `SettingsManager`) do not resolve and every script that touches them reports a
> spurious `Identifier not found`. Drive a real scene instead.

If the editor ever starts erroring about missing resources after a move or
rename, delete `.godot/` and re-import — stale UIDs are the usual culprit.

---

## Assets

- **Player:** `Assets/Skeleton/` — `skeleton.blend` model with `GameBoyColor` and `Variant2` texture variants. Also used as the main-menu backdrop.
- **NPC:** `Assets/Skeleton2/` — `skeleton.fbx` (shopkeeper) plus `Textures/`.
- **Enemy:** `Assets/Slime/` — `Slime_fbx.fbx` (imported by `Slime.tscn`) plus `Slime.blend`/`.glb` sources and `Textures/`.
- **Prototype placeholders:** `Assets/Prototype/kenney_prototype-textures/` (Kenney CC0 texture pack: Dark/Green/Light/Orange/Purple/Red), used by `Assets/Materials/PrototypeDark.tres`, `PrototypeGreen.tres`, `PrototypeLight.tres`, `PrototypeOrange.tres`, `PrototypePurple.tres`, `PrototypeRed.tres`.
- **Easter eggs:** `Assets/Easter eggs/` — `Horse.tres` material (used on a hub platform and on the `Door3D` mesh), `man.png`, `MindBogglingEffects.png`, `ImScaredOfTheDark.jpg`, `SkeletonSmokin.jpg` (the last three double as door reward icons).
- **UI:** `Assets/2D/UI/InteractButton.png` and `Assets/2D/UI/dialogue_box_style.tres`.
- **Weapons (unused):** `Assets/KayKit Weapons/gltf/` — a KayKit glTF weapon set (95 tracked files: axes, bows, daggers, hammers, shields, staves, fists). It is now **committed** (added in `8263076`), but referenced by no scene or script and no `ItemData`/`EquipmentData` resource uses it. KayKit is CC0, but **no licence file is bundled** in the folder the way the other asset packs are — add one before shipping.
- `Assets/PSX cans/` — unused art drop (itself nested under an `Assets/` subfolder, so the real path is `Assets/PSX cans/Assets/…`).
- `Assets/Slime/textures/` — unreferenced duplicate folder, see [Case-sensitive paths](#case-sensitive-paths).
- `Resources/Characters/Player/average_skeleton.tres` — a `PlayerStats` resource with every field at its default, assigned to the player scene. It is the thing `Player._ready()`'s `load_game(1)` replaces on a successful load, and the thing the debug interact handler mutates before a save. It also carries a stray `ext_resource` reference to `equipment_data.gd` that it does not use.

Third-party licences live next to their assets: `Assets/Slime/Licence.txt`, `Assets/Skeleton2/License.txt`, `Assets/Prototype/kenney_prototype-textures/License.txt`.

---

## Current status & known notes

**Implemented:**

- **Main menu** with an animated 3D skeleton backdrop in a `SubViewport`, Play / Settings (stub) / Quit
- **Pause menu** on `Esc` with Resume / Settings (stub) / Quit-to-main-menu; **Quit saves to slot 1** before returning to the menu
- 3D player controller (WASD movement, gravity) with skeleton model, collision, and model rotation toward movement
- Player state machine (Idle / Move / Dash) — Idle↔Move works; **the Dash state softlocks the player**, see [P16](#p16--the-dash-is-broken-again-and-this-time-it-softlocks-the-player)
- Isometric **PhantomCamera3D** follow camera on the player (with `PhantomCameraHost`)
- Slime enemy with wandering AI, chase ("follow"), and attack states driven by an animation-based ability system
- Melee ability scaffolding that would spawn a visual at the enemy → player position (the scene reference is unassigned, so it currently does nothing)
- Player ↔ interactable detection with an on-screen interact prompt
- Shopkeeper NPC that reacts to interaction: taunt animation **plus a typewriter dialogue box** with random placeholder lines
- Debug on-screen console log as an autoload
- Hub and devroom levels, physics layer naming, input map
- **Procedural run flow (prototype):** `RunManager` autoload backed by a properly wired `run_manager.tscn` (all six room resources in `room_pool`), `RoomData` resources, room scenes, and `Door3D` doors — the **hub door starts a run**; clearing a room spawns two doors to the next (weighted) rooms; the final depth forces a boss room (forever — see [P20](#p20--there-is-no-win-condition-the-boss-room-repeats-forever))
- **`GameManager` world scene:** environment/lighting, a `LevelContainer` that hosts the hub, an owned `Player`, and signal-driven room transitions that swap levels *without* loading a new scene
- **Stat block:** a single `PlayerStats` resource (`base` / `bonus` / `total`) assigned to the player scene, plus a `reset` (`R`) reload key
- **Save/load (loading only):** `SaveGame` / `PlayerStats` / `GameData` resources and the `SaveManager` / `SettingsManager` autoloads. **Loading works; saving does not** — `populate_save_data` is an empty method, so a fresh install writes default stats. See [P17](#p17--populate_save_data-is-a-no-op-so-player-stats-are-never-written-to-a-new-save).
- **`room_data.gd` relocated** to `Scripts/Resources/` so every serialisable `Resource` lives together (all six room `.tres` files and `run_manager.tscn` repointed, script `.uid` preserved)

**In progress, not integrated:**

- **Inventory / equipment layer:** `ItemData`, `EquipmentData`, `EquipmentSlot` and `InventoryManager` are type declarations and nothing else. No item instances, no autoload, no UI, no connection to `PlayerStats.inventory`, and one of `InventoryManager`'s methods is unfinished. See [P13](#p13--the-inventory--equipment-layer-is-orphaned-stub-code) and [P21](#p21--inventorymanager-is-incomplete-aside-from-being-unwired).
- `Assets/KayKit Weapons/` — committed weapon art, intended for the equipment slots, currently referenced by nothing.

**Placeholder / unfinished (as noted in code):**

- **Debug stat mutation in the interact handler** — `E` adds `+5` to `player_stats.base_max_health` and prints it, guarded only by `if DebugUI.visible:` (always true). Committed, live in a normal build, and it feeds the save file. See [P14](#p14--debug-stat-mutation-shipped-in-the-interact-handler).
- **The player hardcodes save slot 1** and force-loads it in `_ready()`, so there is no "new game" path at all. See [P15](#p15--the-player-hardcodes-a-save-slot-and-autoloads-on-every-_ready).
- **No enemy is ever placed in a room, and nothing is in the `enemy` group**, so doors spawn immediately and `on_enemy_killed()` has no callers. See [P19](#p19--no-node-is-in-the-enemy-group-so-every-room-clears-instantly).
- No health, damage, or death system at all — `MeleeAttack.damage` is unused, enemies are never removed, and `PlayerStats.current_health` is written by nothing
- The melee visual would never be freed if `melee_visual_scene` were ever assigned
- `RunManager.room_pool` is filled by hand in `run_manager.tscn` (TODO: automate it by scanning the filesystem); `RoomType.SHOP` has no shop rooms and is never rolled
- Enemy abilities are picked at random — no weighting yet (`ability_container.gd` TODO)
- `state.gd` and `player_state.gd` still duplicate the same base-state concept
- `PlayerIdle`/`PlayerMove`/`PlayerDash` reach the player through `$"../.."` and `$"../../skeleton"` — they only work at that exact position in the tree
- Player dash values (speed 30, duration 2 s) are placeholder-tuned, and movement speed is now driven by `base_move_speed` (10) inside the `PlayerStats` resource
- No numbers-go-up / incremental gameplay; quitting to the main menu attempts a save but discards the run
- `Scenes/Utility/StateMachines/`, `Scripts/Levels/` and `state/` are empty directories
- Some `phantom_camera` **addon example** scenes reference a `player_character_body_2d_4.3.gd` that isn't in the repo — third-party sample content, not loaded by this game
- The three combat `.tres` files never set `room_type` and rely on the enum defaulting to `COMBAT`

---

## Known problems

A record of what is currently broken, ordered by how likely you are to trip over
it. Each item is verified against the source at `Inventory` / `e123347`, and the
runtime ones (P16–P20) were confirmed with headless runs rather than by reading
alone. Problems that used to be listed here and are now fixed have moved to
[Resolved problems](#resolved-problems).

The two that will bite you first are **P16** (one keypress permanently breaks
movement) and **P17** (the save file never records the player's stats).

### P3 — `GameData` is never populated or restored

`SaveManager` looks for `populate_save_data` / `load_from_save_data` on the node
in the `"game_manager"` group. The group **is** on the `GameManager` scene root,
so the lookup succeeds — but `Scripts/Managers/game_manager.gd` defines neither
method. Both `has_method` checks fail and `GameData` stays at its defaults
forever.

Consequently `play_time`, `runs_beaten` and `killed_enemies` are pure
declarations. `runs_beaten` is doubly unreachable: there is no code path that
beats a run at all, see [P20](#p20--there-is-no-win-condition-the-boss-room-repeats-forever). Full detail in
[`docs/save-and-stats.md`](docs/save-and-stats.md#p3--gamedata-is-never-populated-or-restored).

### P4 — Run progress is not part of the save

A **design** gap, so adding the two methods from P3 will not fix it.
`RunManager.current_depth` and `current_room` are not in `GameData`, and
`RunManager` has no save bridge, so a loaded save restores your stats but not
your position: `current_depth` falls back to `1` and `LevelContainer` keeps the
hub. Persisting this needs a room *identifier* (path or key), not a `RoomData`
resource reference, or you will bake absolute `res://` paths into every save.

### P5 — `SettingsManager` is entirely inert

`save_settings()` takes no parameters and unconditionally writes hardcoded
`0.8` / `true`; `load_settings()` reads both values into locals and then stops at
a `# Apply loaded values…` comment. No menu button calls it. The values it writes
also contradict the fallbacks `load_settings()` assumes (`1.0` / `false`), so any
future "apply on boot" code must not trust the file's contents.

### P6 — `current_save` is one shared mutable instance

`var current_save: SaveGame = SaveGame.new()` is allocated once when the autoload
is constructed and is never replaced except by a successful load. After
`load_game(2)`, `current_save` **is** the resource loaded from disk, so a later
`save_game(1)` writes that same object's fields into slot 1. This is now much
worse than "fields carry over between slots", because P18 means the player is
*also* holding that exact object — mutating the player's stats mutates the save
manager's `current_save` directly.

### P7 — `version` is never validated, and never even written

`@export var version: int = 1` is declared on `SaveGame` and never read back, so
there is no migration hook and no compatibility gate. It is also **not present
in the files at all**: the value equals the default, so Godot omits it from
`.tres` output. A real save file looks like this:

```ini
[gd_resource type="Resource" script_class="SaveGame" format=3]

[ext_resource type="Script" path="res://Scripts/Resources/game_data.gd" id="1_tomde"]
[ext_resource type="Script" path="res://Scripts/Resources/equipment_data.gd" id="2_0phfy"]
[ext_resource type="Script" path="res://Scripts/Resources/save_game.gd" id="3_tomde"]
[ext_resource type="Script" path="res://Scripts/Resources/player_stats.gd" id="3_ycx54"]

[sub_resource type="Resource" id="Resource_17uli"]
script = ExtResource("1_tomde")

[sub_resource type="Resource" id="Resource_hrive"]
script = ExtResource("3_ycx54")
base_max_health = 121.0

[resource]
script = ExtResource("3_tomde")
player_stats = SubResource("Resource_hrive")
game_data = SubResource("Resource_17uli")
```

There is no version marker, no timestamp, and nothing to distinguish a fresh
file from a 20-hour one. Combined with two renames of the stat block
(`PlayerData` → `PlayerStats`, `max_health` → `base_max_health`), this means an
old save loads *successfully*, reports success, and resets every stat to its
default. The `base_max_health = 121.0` above is a real file from this machine —
that is the debug interact handler's doing, see [P14](#p14--debug-stat-mutation-shipped-in-the-interact-handler).

### P8 — A corrupt save fails almost silently

`load_game()` ends with `push_warning("Something failed")` if the file exists but
does not deserialise into a `SaveGame`. The message names neither the path nor
the reason, and a *missing* file produces a different warning
(`"Savefile doesnt exist at: …"`). It is not nothing, but a user staring at a
refused load still gets no usable diagnostic.

### P9 — The stats have no gameplay effect

Every stat in `PlayerStats` is faithfully saved and loaded, and **nothing in the
project reads it** except `total_move_speed`, which `get_input()` uses to scale
velocity. There is no health system, no stamina (the stat was removed entirely in
the refactor, so the dash is free by necessity), no damage application, no crit
rolls, no i-frames, and nothing consumes `current_health`. `base_attack`,
`base_attack_speed`, `base_attack_size`, `base_defence`, `base_crit_chance` and
`base_crit_multi` are pure data. See
[P9](docs/save-and-stats.md#p9--the-stats-have-no-gameplay-effect) for the
per-stat table.

### P10 — Stats are named in four places and reconciled by nobody

`PlayerStats` holds the nine stats under `base_*`, `bonus_*` and `total_*`.
`EquipmentData` declares a *seventh, differently-named* set of bonuses
(`bonus_health` vs `base_max_health`, `bonus_attack` vs `base_attack`, plus a
`bonus_stamina` that has no `PlayerStats` counterpart at all, and no
`bonus_attack_speed` / `bonus_attack_size` / `bonus_iframes` either).
`InventoryManager.get_total_stat_bonuses()` is a *fourth* attempt to name the
same concepts, as string keys, in a function with an empty body. Nothing checks
that any two of them agree, and the mismatch is already a hard error — see P13.

The inventory side has the same shape: four unbridged containers
(`Player.inventory`, `PlayerStats.inventory`, `InventoryManager.inventory`,
`InventoryManager.equipment`), none of which the save bridge touches.

### P13 — The inventory / equipment layer is orphaned stub code

The branch's newest work has four files and no users:

| File | Contents | Used by |
| --- | --- | --- |
| `Scripts/Resources/item_data.gd` | `ItemData` — `id`, `name`, `description`, `icon`, `is_stackable`, `max_stack_size` | nothing |
| `Scripts/Resources/equipment_data.gd` | `EquipmentData extends ItemData` — `equipment_slot_type` + 7 `bonus_*` stats | nothing |
| `Scripts/Resources/equipment_slot.gd` | `class_name EquipmentSlot` + an enum only | referenced by `EquipmentData` |
| `Scripts/Managers/inventory_manager.gd` | `InventoryManager` — a `stats_changed` signal, `max_inventory_slots = 20`, `inventory: Array[ItemData]`, a 7-slot `equipment` dict | **nothing instantiates it** |

Concrete problems:

- **`InventoryManager` is never instantiated.** It declares `class_name` and `extends Node` but is **not** in `project.godot`'s `[autoload]` list, and no scene contains it. It cannot run. It is also incomplete on its own — see [P21](#p21--inventorymanager-is-incomplete-aside-from-being-unwired).
- **Four unbridged inventory containers:** `Player.inventory: Array[EquipmentData]`, `PlayerStats.inventory: Array[EquipmentData]` (the one that is actually serialised), `InventoryManager.inventory: Array[ItemData]`, and `InventoryManager.equipment: Dictionary` (the equipped slots, which have no serialisation at all). Nothing copies between them, so any future item system has to pick one and migrate the save format.
- **`EquipmentSlot` is not a `Resource`** — it is a bare `class_name` with an enum, so it implicitly `extends RefCounted`. That is a legitimate Godot pattern for a type namespace, but it means `equipment_slot_type` cannot be edited as an `Object`-typed export and it will not serialise on its own.
- **`PlayerStats.update_equipment_bonuses()` cannot run.** It reads nine `bonus_*` fields off each item, and **four of the nine names do not exist** on `EquipmentData`:

  | Read by `PlayerStats` | Declared on `EquipmentData`? |
  | --- | --- |
  | `bonus_attack`, `bonus_crit_chance`, `bonus_crit_multi`, `bonus_defence`, `bonus_move_speed` | match |
  | `bonus_max_health` | no — it is called `bonus_health` |
  | `bonus_attack_speed` | no — absent |
  | `bonus_attack_size` | no — absent |
  | `bonus_iframes` | no — absent |
  | *(nothing reads it)* | `bonus_stamina` — orphaned |

  Reading a non-existent property on a `Resource` is a hard runtime error, so the call throws on the first item in the list. Confirmed headlessly:

  ```
  SCRIPT ERROR: Invalid access to property or key 'bonus_max_health' on a base
  object of type 'Resource (EquipmentData)'.
            at: PlayerStats.update_equipment_bonuses (…/player_stats.gd:70)
  ```

  It survives every check in this document only because nothing calls it.
- **`ItemData.name` shadows a well-known engine property.** `Resource` does not declare `name` today (only `Node` does), so this parses and works — but any code that later treats an `ItemData` as a node, or that passes it somewhere expecting `Object.name`, will be surprised. `display_name` would be safer.
- **There are no item resources.** No `.tres` implements `ItemData`, and `Assets/KayKit Weapons/` is referenced by nothing.

### P14 — Debug stat mutation shipped in the interact handler

`player_script.gd` `_unhandled_input` contains two lines that look like leftover
debugging, and they are **committed**:

```gdscript
if Input.is_action_just_pressed("interact"):
    %PlayerInteractComponent.interact()
    if DebugUI.visible:
        player_stats.base_max_health += 5
        DebugUI.print(str(player_stats.base_max_health))
```

Every `E` press permanently raises the player's max health by 5 and prints the
running total to the debug console. The `if DebugUI.visible:` guard added in
`e123347` **does not gate it**: `DebugUI` is a `CanvasLayer`, which is `visible`
by default, and `debug_ui.tscn` never sets `visible = false`, so the condition is
always true in a normal build. Verified headlessly — four logical presses of
`interact` took `base_max_health` from 10.0 to 35.0 (five increments, because of
P24).

Because the pause menu saves on Quit and the player's stats are the same object
the save manager holds, this **writes into the save file**. There is real
evidence: the `user://save_slot_1.tres` on this machine reads
`base_max_health = 121.0`, against a default of 10.

### P15 — The player hardcodes a save slot and autoloads on every `_ready`

`player_script.gd`:

```gdscript
func _ready() -> void:
    pause_menu = get_tree().get_first_node_in_group("pause_menu")
    SaveManager.load_game(1)
```

This is committed and has three consequences:

- **There is no "new game" path.** Every session reads `user://save_slot_1.tres` before the player touches a single input, so a first-time player and a returning player are indistinguishable and there is no way to start clean. A brand-new install logs `Savefile doesnt exist at: user://save_slot_1.tres` on every single boot and carries on.
- **The slot is hardcoded to `1`,** and the pause menu's Quit saves to hardcoded `1` too. They happen to agree, so save/load round-trips, but nothing about that is enforced — and because of P17/P18 the round-trip is a coincidence of object identity, not of design.
- **It fires on *every* `_ready()`,** not once per session. That includes the `R` reload key (P23) and any future scene that instances a player.

There is also an ordering hazard: `Player._ready()` calls into `SaveManager`, which does `get_tree().get_first_node_in_group("player")`. That resolves because the player is already in the tree at its own `_ready`, but it means the save is applied *before* `GameManager._ready()` has wired anything up, and any future bridge on the manager would race it.

### P16 — The dash is broken again, and this time it softlocks the player

**This is a regression of the old P1, and it is the worst live bug in the project.**

`8263076` renamed `Player.speed` → `Player.move_speed` and updated
`player_dash.gd` to match. Two commits later, `e123347` deleted `move_speed`
from `Player` entirely, moving the value into the `PlayerStats` resource as
`base_move_speed` / `total_move_speed` — and did not touch `player_dash.gd`. It
still reads and writes `player.move_speed` on lines 14, 15 and 25.

The failure mode is worse than a lost speed boost, because of *where* the error
lands:

- `enter()` throws on line 14, so `dash_speed` is never applied — but the state
  machine's `on_child_transition` has no error handling, so `PlayerDash` is
  entered anyway.
- `physics_update()` throws on line 25, `player.move_speed = normal_speed`, which
  is **before** the `player.get_input()` call and **before** the
  `player_state_transitioned.emit(...)` on lines 27–30.
- Those lines therefore never run. `PlayerDash` never emits a transition, so the
  state machine never leaves it, and `get_input()` is never called again.

**The result is that a single `Shift` press permanently kills player movement
for the session**, and re-throws every physics frame. Confirmed headlessly by
driving the real state machine:

```
SCRIPT ERROR: Invalid access to property or key 'move_speed' on a base object of
type 'CharacterBody3D (Player)'.
          at: PlayerDash.enter (res://Scripts/Characters/Player/player_dash.gd:14)
[test] state after dash press = PlayerDash
… 120 physics frames later, one error per frame …
[test] state 120 frames after dash = PlayerDash
[test] velocity = (0.0, 0.0, 0.0)
```

The correct source is `player.player_stats.total_move_speed`, but note that
mutating a `total_*` getter is not possible — the dash needs to either set
`base_move_speed` (wrong: it would be saved as a permanent upgrade) or be
reworked to scale velocity rather than overwrite a stat. The cleanest option is
for the dash to own a `speed_multiplier` and leave `PlayerStats` read-only at
runtime. The two other dash properties, `dash_speed` (30) and `dash_time` (2 s),
are unchanged and were never the problem.

### P17 — `populate_save_data` is a no-op, so player stats are never written to a new save

`player_script.gd`:

```gdscript
func populate_save_data(stats: PlayerStats) -> void:
    stats = player_stats
```

`stats` is a **parameter**, not a member. The assignment rebinds the local name
and is discarded when the function returns; `SaveManager.current_save.player_stats`
is never touched. `SaveManager.save_game()` has no reason to fail — it finds the
player, `has_method("populate_save_data")` returns `true`, the call runs and does
nothing, and the manager cheerfully prints `"Saved player stats"` and writes the
file. The `has_method` duck-typing contract documented in
[Conventions & gotchas](#the-save-bridge-is-a-duck-typed-contract) cannot
distinguish "method exists and works" from "method exists and is empty".

This is invisible on any machine that already has a save, and total on a fresh
one. Verified headlessly against an empty `user://`: set `base_max_health = 55.0`
and `base_attack = 12.0` on the player, call `save_game(1)`, and the resulting
file contains a `PlayerStats` sub-resource with **no fields set at all** — every
stat at its default. The player's stats are gone.

The old field-by-field copy was correct and was replaced by this one-liner during
the `PlayerStats` refactor (`9839d5a`), presumably on the theory that the player
*is* a `PlayerStats`-holding node so there is nothing to copy — but `SaveManager`
does not hand the player its own resource back; it hands over
`current_save.player_stats`, which is a different object on a fresh install.

### P18 — The player and `SaveManager` share one `PlayerStats` object after any load

`load_from_save_data` has the mirror-image bug:

```gdscript
func load_from_save_data(stats: PlayerStats) -> void:
    player_stats = stats
```

This one *does* work, but by **aliasing** rather than copying: the player's
`@export var player_stats` is repointed at the object inside
`SaveManager.current_save`. Consequences:

- `player.player_stats` and `SaveManager.current_save.player_stats` become the
  same instance, so `save_game()` writes the live object — which is why P17 is
  invisible on any machine with an existing save. The bug and the accident cancel out.
- The object is also the one `ResourceLoader` handed back under
  `CACHE_MODE_REPLACE`, i.e. it lives in the resource cache. Mutating it
  (the debug handler in P14 does) mutates the cached resource.
- `save_game(2)` after `load_game(1)` writes **slot 1's values into slot 2**,
  because both slots' data are the same object. This is P6 escalated from
  "carries over" to "shares".
- On a fresh install, the alias never happens, so the two objects diverge and
  P17 becomes total.

The fix for P17 and P18 is the same shape: stop passing the resource in and start
passing the *file path* / a fresh `SaveGame`, or have `SaveManager` read
`player.player_stats` and copy it into `current_save.player_stats` field by field
as it used to.

### P19 — No node is in the `enemy` group, so every room clears instantly

`BaseRoom._ready()` gates door-spawning on the `enemy` group:

```gdscript
var enemies = get_tree().get_nodes_in_group("enemy")
enemies_remaining = enemies.size()
if enemies_remaining <= 0:
    on_room_cleared()
```

**No node anywhere in the project is in an `enemy` group.** The only groups in
use are `player`, `game_manager`, `game_ui` and `pause_menu`; `Slime.tscn`'s root
node has no `groups=` at all. So `enemies_remaining` is always `0`, every room
clears on the frame it loads, and `on_enemy_killed()` can never be reached.

This matters because it makes the obvious fix — drop a `Slime` into
`01_combat_room.tscn` — **not work**. The doors will still appear immediately. The
group has to be added to the slime's root node first.

Two adjacent problems in the same code:

- **The count is global, not per-room.** `get_tree().get_nodes_in_group("enemy")` is not scoped to the room, so it will count enemies in the room being freed during the transition frame, and the slime in `devroom.tscn` if that scene is ever loaded at the same time. Once the group is added, scope the query to `self` (e.g. `find_children("*", "Enemy", true, false)`).
- **There is no teardown.** A room being `queue_free()`d can still call `on_room_cleared()` or spawn doors, and `GameManager` adds the new room in the same frame the old one is only *scheduled* for deletion.

### P20 — There is no win condition; the boss room repeats forever

`RunManager.get_next_choices()` has one special case:

```gdscript
if next_depth >= max_depth:
    return [_get_rooms_by_type(RoomData.RoomType.BOSS).pick_random()]
```

There is no matching case for *"the player has reached the top"*. `max_depth` is
10, so from depth 9 onward **every** room offered is a boss room, and clearing the
boss room just offers another one. Verified by walking the generator to depth
12:

```
depth 1  -> ["01Combat(0)", "02Combat(0)"]
depth 2  -> ["01Combat(0)", "03Combat(0)"]
depth 3  -> ["01Treasure(1)", "01Elite(2)"]
…
depth 9  -> ["01Boss(4)"]
depth 10 -> ["01Boss(4)"]
depth 11 -> ["01Boss(4)"]
depth 12 -> ["01Boss(4)"]
```

This is the gap that stops the project being a game rather than a tech demo: the
premise is *escape the catacombs*, and there is no escape. It also means there is
no point at which `GameData.runs_beaten` could be incremented (P3), no victory
screen, and no save-worthy event. `RunManager` would need a
`run_completed` signal, and something needs to own the actual boss fight — the
boss room currently contains only a red floor and two door markers.

### P21 — `InventoryManager` is incomplete, aside from being unwired

Even setting aside P13's "nothing instantiates it", the class is not finished:

- **`get_total_stat_bonuses()` is a stub with a body that does nothing.** It builds a `totals` dictionary of string keys and then falls off the end:

  ```gdscript
  func get_total_stat_bonuses():
      var totals = {
          "health": 0.0,
          "bonus_health": 0.0,
          "stamina": 0.0,
          "move_speed": 0.0,
          "attack": 0.0,
          "defence": 0.0,
          "crit_chance": 0.0,
          "crit_multi": 0.0,
      }
  ```

  The local is never read and the function returns `null`. Note it also has both
  `"health"` **and** `"bonus_health"` as separate keys, which is not a
  decomposition of anything. Wiring this up as-is would silently produce `null`
  where a stat block is expected.
- **`unequip_slot()` can never succeed.** It delegates to `_unequip_to_storage()`,
  which does `inventory.find(null)`. The array is only padded with nulls by
  `inventory.resize(max_inventory_slots)` in `_ready()` — and since the class is
  never instantiated, `_ready()` never runs, so the array is empty and
  `find(null)` returns `-1`, so unequip returns `false` always. If you instantiate
  the node, this works; if you `new()` it and never add it to the tree, it does not.
- **`equip_item()` does not take the item out of the backpack,** and silently
  overwrites whatever was in the target slot, destroying the previous item. It
  also never calls `update_equipment_bonuses()`, so equipping would change nothing
  about the player's stats even with P13 fixed.
- **`stats_changed` is emitted but nobody listens,** and `PlayerStats` declares its
  *own* `stats_changed` signal that is never emitted by anything (see P22). Two
  unrelated signals, neither connected.

### P22 — `PlayerStats.current_health` and `stats_changed` are orphaned

Two members of the stat block have no implementation behind them:

- **`current_health: float = 10.0`** is a plain `var` — not `@export`ed, not
  saved, and **initialised to a hardcoded `10.0` rather than from
  `base_max_health`**. So if `base_max_health` is 121 (P14) or a `+40` armour
  item is equipped, `current_health` is still 10.0, and there is no health system
  to reconcile them. It also survives a save/load cycle as a constant, since it
  is not serialised. Any real health work has to decide whether this field is the
  source of truth or a cache, and it currently looks like a stale cache of
  nothing.
- **`signal stats_changed` is declared on `PlayerStats` and never emitted.**
  There is no setter, no `update_equipment_bonuses()` emit, and no UI listening
  for it. `InventoryManager` has its own identically named signal which *is*
  emitted but has no listeners (P21). If a HUD stat readout is planned, one of
  these should be the one that exists, connected to the other.

Related: `total_iframes` is typed `float` while `base_iframes` and
`bonus_iframes` are `int`, so the sum of two ints becomes a float. Harmless today,
a latent type bug when i-frames are actually implemented as frame counts.

### P23 — `R` reloads the scene in a shipped build

`player_script.gd`:

```gdscript
if Input.is_action_just_pressed("reset"):
    get_tree().reload_current_scene()
```

The `reset` action (`R`) was added in `9839d5a` alongside the stat refactor. It
is **not** in the main menu, the pause menu, or any settings screen, and it is not
gated behind a debug flag — it is live in a release build and completely
undocumented in-game.

It is also destructive in a way that is easy to miss while testing: reloading
re-instantiates the `Player`, whose `_ready()` calls `SaveManager.load_game(1)`
(P15), so it silently discards any unsaved stat change, and it resets
`RunManager.current_depth` *visually* without touching `RunManager`'s state — the
hub comes back but the run state still thinks you are at depth 7, so the next
door you walk into jumps you to depth 8 in a run you can no longer see.

Gate it behind `OS.is_debug_build()` or remove it.

### P24 — `Input.is_action_just_pressed` inside `_unhandled_input` fires more than once

All three checks in `Player._unhandled_input` take an `event` parameter and then
ignore it:

```gdscript
func _unhandled_input(event: InputEvent) -> void:
    if Input.is_action_just_pressed("interact"):
        …
    if Input.is_action_just_pressed("pause"):
        …
    if Input.is_action_just_pressed("reset"):
        …
```

`is_action_just_pressed()` is a global query about the *current input state*, not
about the event you were handed. Inside `_unhandled_input` it re-fires on **any**
unhandled event that arrives while the action is held or buffered — mouse motion
included. The correct form is `if event.is_action_pressed("interact"):`, which
tests the event you were actually given.

The effect is measurable: driving four logical presses of `interact` through
`Input.parse_input_event()` produced **five** increments of
`player_stats.base_max_health` (10.0 → 35.0, not 30.0). With the interact
handler on its normal path that means dialogue and animation can double-fire,
and with the debug stat mutation in place it means a single `E` press can add
more than 5 max health. It also means `Esc` can pause-and-immediately-unpause.

### P25 — `base_room.tscn` is a template, not a room, and its spawn marker has the wrong name

`Scenes/Levels/Rooms/base_room.tscn` looks like a runnable room — it has the
`BaseRoom` script, a floor, both door markers, and a spawn marker — but it is
**not in `RunManager.room_pool`** and `GameManager` never instantiates it. It
exists to be duplicated.

Two traps in it:

- Its spawn marker is called **`SpawnPosition`**, while `game_manager.gd` looks for **`SpawnPoint`**. `e123347` added correctly named `SpawnPoint` markers to all six real rooms, so this only bites the next room someone makes by copying the template: the player will be dropped at `Vector3.ZERO` with no error, because the `else` branch in `_on_room_change_requested` is a silent fallback.
- It is the only room whose floor uses the plain red `PrototypeRed.tres`, and it has no second `CSGBox3D`, so a copy of it looks different from every real room.

Rename the marker in the template to `SpawnPoint` (or make the lookup accept
either name) before the next room gets made.

## Resolved problems

Kept for reference so the same ground is not covered twice. All of these were
verified fixed in the working tree and are **committed**.

| ID | Was | Fixed in | How |
| --- | --- | --- | --- |
| P1 | Dash broken by `player.speed` no longer existing | `8263076` | Renamed the three `player.speed` references in `player_dash.gd` to `move_speed`. **Undone again** two commits later by the `PlayerStats` refactor — see [P16](#p16--the-dash-is-broken-again-and-this-time-it-softlocks-the-player). |
| P2 | Player stats never restored — `load_form_save_data` typo | `d4d2aec` (PR #5) | Renamed to `load_from_save_data`. The *silent* `has_method` guard that hid it is still there, and P17 is a new failure of exactly the same shape. |
| P8 (part) | `load_game()` ended in a bare `return false` | `8263076` | Added a `push_warning`. The message is still not useful — the open half of P8 remains. |
| P11 | `RoomType` duplicated in `room_data.gd` and `run_manager.gd` | `8263076` | `run_manager.gd` now uses `RoomData.RoomType` throughout; its own enum copy is gone. |
| P12 | `SaveGame.gd` was the only PascalCase script | `8263076` | Renamed to `save_game.gd` as a proper git rename (`R081`), `.uid` preserved. |
| — | `01_combat_room.tscn` contained a second `Skellington`, so entering it spawned two players | `e123347` | Instance removed. |
| — | Five of six rooms had no `SpawnPoint`, so the player dropped to `Vector3.ZERO` | `e123347` | `SpawnPoint` added to all six real rooms. The template still has the wrong name — see [P25](#p25--base_roomtscn-is-a-template-not-a-room-and-its-spawn-marker-has-the-wrong-name). |
| — | `Door3D._on_body_entered` guarded with `and` instead of `or`, so an active door fired on any body | `e123347` | Changed to `or`, and `is_active = false` moved after the room-change request so a door cannot be double-entered mid-transition. |
| — | `interact_component.gd` had `var parent = Node3D` (assigning the *class*) filled in `_ready` | `e123347` | `interact()` now resolves the parent into a local. |
| — | `kanban_tasks_data.kanban` orphaned after the plugin swap | `e123347` | File deleted. |
| — | `Assets/KayKit Weapons/` untracked | `8263076` | 95 files committed. Still unreferenced by any scene or script. |
| — | `Door3D` collision capsule radius 1.0 (too wide, doors felt sticky) | `e123347` | Reduced to 0.2686. |

---

## Development notes

- Current branch: **`Inventory`**, which is **2 commits ahead of `main`** (`9839d5a`, `e123347`). The earlier `Inventory` commits landed via **PR #6** (`7b83b75`). Branches: `main`, `Menus`, `SaveLoad-and-PlayerStats`, `ProceduralGeneration`, `Inventory`, plus `origin/player_movement` (never merged here). The working tree is clean.
- **Recent history, oldest first:**
  | Commit | What it did |
  | --- | --- |
  | `d4d2aec` (PR #5) | Player stats + save scaffolding; fixed the `load_form_save_data` typo |
  | `8263076` (PR #6) | Fixed the dash (`speed` → `move_speed`), de-duplicated `RoomType`, renamed `SaveGame.gd` → `save_game.gd`, added the `push_warning` in `load_game()`, committed `Assets/KayKit Weapons/` and the inventory/equipment scripts |
  | `9839d5a` | **The big one:** `PlayerData` → `PlayerStats` with a base/bonus/total model, `Player` reduced to a `player_stats` reference, the new `reset` input action, `InventoryManager` added, and `docs/save-and-stats.md` rewritten |
  | `e123347` | `Resources/Characters/Player/average_skeleton.tres`, `SpawnPoint` markers on all six real rooms, removed the duplicate player from `01_combat_room.tscn`, fixed the `Door3D` `and`/`or` guard, fixed `interact_component.gd`, narrowed the door capsule, deleted `kanban_tasks_data.kanban` |
- **The single most important thing to know before you touch anything:** `9839d5a` and `e123347` changed the shape of the stat system and the shape of `Player`, and **they did not update the code that reads them**. That is why the dash softlocks (P16) and why the save no longer records stats (P17). If you are about to rename or move a field on `Player` or `PlayerStats`, grep for the old name first — it has already gone wrong twice on `move_speed` alone.
- `project_time_tracker.json` is filled by the `project-time-tracker` plugin (and is gitignored). `addons/Todo_Manager/todo.cfg` scans for `TODO` / `HACK` / `FIXME` / `NOTE`; the four live markers are in `main_menu.gd`, `ability_container.gd`, `run_manager.gd` and `settings_manager.gd`, plus a `#NOTE` in `player_script.gd` about turning the stat resource into a class system.
- The player controller and state machines were originally imported/adapted from a previous project ("TOTE"), and `Scripts/Utility/debug_ui.gd` is noted in its own header as coming from an AI tool and being unrelated to the game.
- **Verification before pushing anything that adds a scene reference:**

  ```bash
  godot --headless --quit-after 120                              # main scene + autoloads
  godot --headless --quit-after 60 res://Scenes/Managers/game_manager.tscn   # + player, camera, save load
  ```

  Both currently pass clean (verified against Godot 4.7.2). Remember they only prove the project **loads**: neither will catch P14, P16, P17, P19 or P20, all of which are input-path or state bugs. See [Verifying the project still loads](#verifying-the-project-still-loads) for why a `--script` harness is not a substitute.
