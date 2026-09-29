# NumbersGoUp

**Game Project 3** — a 3D Godot prototype focused on player movement, basic enemy AI combat, NPC interaction, a **procedural room-generation / run flow**, and a **main menu + pause menu** shell around it all.

The app boots into a `MainMenu`, which launches a `GameManager` world that hosts a *hub* arena and swaps in procedurally chosen rooms underneath a `LevelContainer`, with the player owned by the manager rather than by individual rooms. A hub door starts a branching, dungeon-style run. The numbers-go-up gameplay itself is not implemented yet.

> **Documentation status:** this file and [`docs/save-and-stats.md`](docs/save-and-stats.md) are verified against the working tree on branch `Inventory`. Where the docs describe a bug, it has been re-checked against the source rather than copied forward — several previously documented problems have since been fixed and are now marked as such, and a few new ones have appeared. See [Known problems](#known-problems).

---

## Quick start

1. Install **Godot 4.7+** (standard build, no C# needed).
2. Open Godot → **Import** → select `project.godot` in this folder.
3. Let the import finish (first import compiles the addons; it can take a minute).
4. Press **F5** to run. The `MainMenu` appears — click **Play Game**.

> **Do not commit `.godot/`** — it is already in `.gitignore`. If the editor ever starts erroring about missing resources, delete `.godot/` and re-import.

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

## Project structure

```
Assets/                Art assets: player/enemy models, prototype textures, materials, UI icons
Resources/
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
    inventory_manager.gd       InventoryManager — STUB, not wired up (see P13)
  Resources/                   Every serialisable Resource, in one place
    save_game.gd               SaveGame  — root save object
    player_data.gd             PlayerData — player stat block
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

### Not-yet-integrated work

`Scripts/Resources/item_data.gd`, `equipment_data.gd`, `equipment_slot.gd` and
`Scripts/Managers/inventory_manager.gd` are a **new, unfinished inventory/equipment
layer**. Nothing references them: no scene instances an `ItemData`, no `.tres`
item exists, and `InventoryManager` is not registered as an autoload (it is a
`class_name` only, so it is never instantiated anywhere). `Player.inventory` and
`PlayerData.inventory` are still plain `Array[String]` and are unrelated to the
new `Array[ItemData]`. See [P13](#p13--the-inventory--equipment-layer-is-orphaned-stub-code).

### Root-level files

- `project.godot` — engine configuration (project name `NumbersGoUp`, main scene, input map, physics layers, autoloads)
- `kanban_tasks_data.kanban` — leftover Kanban board data from the removed `kanban_tasks` plugin (orphaned — the file is no longer read by any plugin)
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
| `dash` | `Shift` | `PlayerDash` |
| `interact` | `E` | `Player._unhandled_input` → `PlayerInteractComponent.interact()` |
| `pause` | `Esc` | `Player._unhandled_input` → `PauseMenu.pause()` |
| `toggle_console` | `` ` `` (backtick/tilde, the key left of `1`; labeled `§` and / or `` ` `` depending on keyboard layout) | `DebugUI._input` |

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
- Player body: `collision_mask = 125` → collides with everything except the Player layer itself (World/Enemy/NPC/Interactable/Loot/Hazard).
- Shopkeeper: `collision_mask = 3` → World + Player.
- Door3D: `collision_mask = 2` → Player only.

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

- **`Background`** holds a `SubViewportContainer` → `SubViewport` (1152×648, `render_target_update_mode = 4` = *Always*) containing a `Camera3D` framing a `WorldEnvironment` (black procedural sky + glow) and an instance of `Assets/Skeleton/skeleton.blend`.
- `_ready()` creates an infinite looping tween spinning the skeleton a full `TAU` over 4 seconds.
- **Play Game** → `change_scene_to_packed(game)`.
- **Settings** → prints `"No Settings Yet"` to `DebugUI` (stub).
- **Quit** → `get_tree().quit()`.

Button signals are wired in the scene file to `_on_play_button_pressed`, `_on_settings_button_pressed`, `_on_quit_button_pressed`.

### Pause menu (`Scripts/UI/pause_menu.gd`)

`class_name PauseMenu`, a full-rect `Control` in the **`pause_menu` group**, instanced inside `game_ui.tscn` (so it lives under `Player`), with `process_mode = 3` (`PROCESS_MODE_ALWAYS`).

- It is **hidden and unpausing on `_ready`** — the game always boots unpaused.
- `pause()` shows it and sets `get_tree().paused = true`; `resume()` hides it and unpauses. `Player._unhandled_input` calls `pause()` on the `pause` action (`Esc`).
- `process_mode = ALWAYS` is **required**: a paused SceneTree stops GUI input on nodes that inherit pause, so without it the Resume/Settings/Quit buttons would be dead the moment the menu opened.
- **Resume** → `resume()`. **Settings** → `DebugUI` stub. **Quit** → `SaveManager.save_game(1)`, unpause, then `change_scene_to_file(MAIN_MENU_SCENE)`.
- It is found via `get_tree().get_first_node_in_group("pause_menu")` (cached on `Player` in `_ready`), not via a hard node path.

> Quitting saves **slot 1, hardcoded** — there is no slot UI, and the player auto-loads slot 1 on spawn, so it happens to round-trip. The run itself is still discarded: `RunManager.current_depth` / `current_room` are not in the save (see [P4](docs/save-and-stats.md#p4--run-progress-is-not-part-of-the-save-at-all)). Because the pause menu is instanced under the player, quitting mid-run *does* save stats but resumes you in the hub at depth 1.

### Player camera

The player scene uses **PhantomCamera3D**: an isometric-style follow camera (`follow_mode = 2`, `follow_offset = Vector3(8, 12, 8)`, damping enabled, `top_level`), with a `Camera3D` + `PhantomCameraHost` underneath. The camera sits at an angled isometric view rather than a plain first/third-person camera.

### Player (`Scripts/Characters/Player/`)

**`player_script.gd`** (`class_name Player`, `extends CharacterBody3D`) is the player body (root node in `skellington.tscn` is named `Player`, in the **`player`** group):

- `@export var move_speed` determines move speed (default **10** in code). This was previously called `speed` with a default of 15 — the rename came with the stat block. **`player_dash.gd` has since been updated** to use `move_speed` (uncommitted on `Inventory`), so the dash works again; see [P1](#p1--was-dash-broken-by-playerspeed-no-longer-existing).
- **Debug code left in `interact`:** pressing `E` also does `max_health += 3` and `DebugUI.print(str(max_health))`. It is committed to `main` and ships to players — see [P14](#p14--debug-stat-mutation-shipped-in-the-interact-handler).
- **Hardcoded save autoload:** `_ready()` calls `SaveManager.load_game(1)` unconditionally, so every single player spawn silently reads `user://save_slot_1.tres`. There is no load UI and no way to start a new game — see [P15](#p15--the-player-hardcodes-a-save-slot-and-autoloads-on-every-_ready).
- The player also carries a full **stat block** — `health`, `max_health`, `stamina`, `max_stamina`, `move_speed`, `damage`, `defence`, `crit_chance`, `crit_multi`, and a plain `inventory: Array[String]` — all `@export`ed, all mirrored into a `PlayerData` resource for saving. Only `move_speed` is read by any gameplay code today; see [Stats & save system](#stats--save-system).
- `get_input()` samples `Input.get_vector("move_left", "move_right", "move_forward", "move_backward")`, converts it to world space via the body's basis, and sets horizontal velocity directly. With no input it lerps velocity back to zero with `move_toward`.
- The `skeleton` model rotates to face the movement direction (`look_at` toward the movement target).
- `_physics_process` applies gravity when airborne (using `get_gravity()`) and calls `move_and_slide()`.
- `_unhandled_input` triggers `%PlayerInteractComponent.interact()` when the `interact` action (`E`) is pressed, and `pause_menu.pause()` when the `pause` action (`Esc`) is pressed (null-guarded, so the player still works if no pause menu is present).
- `populate_save_data(data: PlayerData)` / `load_from_save_data(data: PlayerData)` copy the stat block in and out of a `PlayerData` resource. The naming is now symmetric and correct.

The player scene (`skellington.tscn`) hierarchy:
```
Player (CharacterBody3D, Player script, group "player")
├── PhantomCamera3D (isometric follow camera, top_level)
├── Camera3D
│   └── PhantomCameraHost
├── skeleton (skeleton.blend model, faces movement direction)
│   └── CollisionShape3D (inherited from the imported blend)
├── CollisionShape3D (capsule)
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
- **`PlayerDash`** (`player_dash.gd`) — stores `normal_speed = player.move_speed`, boosts to `dash_speed` (exported, default **30**), accumulates `dash_timer += 10 * delta` until it reaches `dash_time` (exported, default **2**) while spinning the skeleton on the spot via `rotate_object_local`, then restores the speed, re-samples input, and transitions to `playermove` or `playeridle`. The three `player.speed` references were renamed to `player.move_speed` on `Inventory` — this fix is **not yet committed**.

### Enemy AI (`Scripts/Characters/Enemies/`)

**`enemy_base.gd`** (`class_name Enemy`, `extends CharacterBody3D`) is the enemy root: calls `move_and_slide()` every physics frame and logs to `DebugUI` on `_ready`. The Slime scene also brings a concave triangle-mesh collision shape generated from the FBX.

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
- **`melee_attack.gd`** (`class_name MeleeAttack` extends `EnemyAbility`) — instantiates an exported melee visual `PackedScene`, flattens the enemy→player direction to the horizontal plane, places it `attack_offset_distance` (2.0) in front of the enemy, calls `look_at`, and adds it to `get_tree().current_scene`. The `damage` export (10.0) exists but **no damage is applied** — the visual is just spawned and never freed.

### Interaction system

Two cooperating `Area3D` components, both `SphereShape3D` with radius 1.5:

- **`interact_component.gd`** (`class_name InteractComponent`) — attached to *interactables* (e.g. the Shopkeeper's `InteractComponent` node in `Shopkeeper.tscn`). On `interact()` it forwards to `parent.on_interact()`. It is purely a passive trigger — **it has no `area_entered`/`area_exited` handlers of its own.**
- **`player_interact_component.gd`** (`class_name PlayerInteractComponent`) — attached to the *player* (`%PlayerInteractComponent`, marked unique-name-in-owner). Its `area_entered` / `area_exited` signals **are** wired in `player_interact_component.tscn`. It tracks the currently overlapping `InteractComponent`, shows the interact icon through `GameUI` (`hide_all()` clears everything when the target leaves), and its `interact()` calls the tracked interactable's `interact()` and clears the tracking.

> Because detection lives entirely on the **player** side, an interactable is only ever detected by whichever player is overlapping it — relevant once a room wrongly contains a second player (see [known notes](#current-status--known-notes)).

The only current interactable is the **Shopkeeper** (`shopkeeper.gd`, `class_name Shopkeeper`, `extends CharacterBody3D`): it grabs its `GameUI` from the `game_ui` group in `_ready`, and `on_interact()` plays the taunt animation (`skeleton-skeleton|taunt`) on its model's `AnimationPlayer` **and** shows a dialogue box with one of six random placeholder lines ("I am Mr. Bones, i will eat your bones!", the bread-bank speech, "It's dangerous to go alone!", etc.).

### Game UI (`Scripts/UI/game_ui.gd`)

`class_name GameUI`, a full-rect `Control` in the **`game_ui`** group, with:

- **`InteractIcon`** (MarginContainer → CenterContainer → TextureRect showing `Assets/2D/UI/InteractButton.png`) — `show_interact_icon()` / `hide_interact_icon()`.
- **`DialogueBox`** (VBoxContainer → HBoxContainer → RichTextLabel) — `show_dialogue_box()` / `hide_dialogue_box()`, and `dialogue_label_text(text)` which types the text out via a tween driving `visible_ratio` from `0.0` over `text.length() * duration_per_character` (default 0.03 s per character; overridden to 0.02 in the scene).
- **`PauseMenu`** — instanced here, see [Pause menu](#pause-menu-scriptsuipause_menugd).

Both icon and dialogue box are hidden by default on `_ready`.

### Debug UI (on-screen console)

`debug_ui.gd` (`extends CanvasLayer`) implements a lightweight on-screen log:

- `DebugUI.print(text)` queues messages with a per-line expiry (`log_duration`, default 5 s), caps the queue at 30 lines, rebuilds a `RichTextLabel`, and starts a cleanup coroutine that awaits `create_timer()` until messages expire.
- The `toggle_console` action (`` ` `` key) toggles the whole `CanvasLayer`'s visibility.
- Systems log to it: enemy initialization, state-machine setup, state transitions, ability loading/execution, room initialization (`BaseRoom` logs its own node name), and UI stubs.
- Source comment notes this script came from an AI tool (Gemini) and is not part of the game itself.

### Run & room generation

The run system is spawned from the hub and runs inside the `GameManager` world (it does not replace the SceneTree root):

**`run_manager.gd`** (autoload `RunManager`, `extends Node`) is the single source of run state:

- `RoomType` enum lives on `RoomData` (`COMBAT, TREASURE, ELITE, SHOP, BOSS`) and is referenced as `RoomData.RoomType.*`; `SHOP` is defined but no shop rooms exist yet.
- `signal room_change_requested(next_room_data: RoomData)` — the decoupled way to change rooms. `GameManager` listens and does the actual level swap.
- `@export room_pool: Array[RoomData]` and `@export max_depth: int = 10`. `room_pool` is populated in **`Scenes/Managers/run_manager.tscn`** with all six room resources; a `#TODO: Automate room pool array by finding the room datas in the filestructure` remains in the script.
- `start_new_run()` — resets `current_depth` to 1 and requests a **random combat room** from the pool. **Called by the hub door.**
- `request_room_change(data)` — sets `current_room` and emits `room_change_requested(data)`.
- `get_next_choices(count = 2)` returns the rooms offered as the next two doors. If the next depth would reach `max_depth`, it returns a single random boss room. Otherwise it rolls a weighted room type — always combat below depth 3, then 50 % combat / 25 % treasure / 25 % elite — and picks unique rooms of that type from the pool (up to 20 attempts to fill `count`).

**`room_data.gd`** (`class_name RoomData`, `extends Resource`) — the data container: `room_name`, `room_type`, `room_scene` (PackedScene), `reward_icon` (Texture2D). Room resources live in `Resources/Rooms/`:

| Resource | `room_type` | Scene | Reward icon |
| --- | --- | --- | --- |
| `Combat/01Combat.tres` | `0` (Combat — default, unset) | `Combat/01_combat_room.tscn` | `ImScaredOfTheDark.jpg` |
| `Combat/02Combat.tres` | `0` (Combat — default, unset) | `Combat/02_combat_room.tscn` | `ImScaredOfTheDark.jpg` |
| `Combat/03Combat.tres` | `0` (Combat — default, unset) | `Combat/03_combat_room.tscn` | `ImScaredOfTheDark.jpg` |
| `Treasure/01Treasure.tres` | `1` (Treasure) | `Treasure/01_treasure_room.tscn` | `SkeletonSmokin.jpg` |
| `Elite/01Elite.tres` | `2` (Elite) | `Elite/01_elite_room.tscn` | `MindBogglingEffects.png` |
| `Boss/01Boss.tres` | `4` (Boss) | `Boss/01_boss_room.tscn` | `SkeletonSmokin.jpg` |

**`base_room.gd`** (`class_name BaseRoom`, `extends Node`, the script on every room scene's root):

- `door_scene` is `preload()`ed from `door_3d.tscn` (a static preload is safe here — `Door3D` sits *below* `BaseRoom` in the graph and references nothing back up).
- On `_ready` it collects the `Marker3D` children of `DoorSpawnMarkers` into `door_spawners`, counts nodes in the **`enemy`** group as `enemies_remaining`, logs its own node name to `DebugUI`, and calls `on_room_cleared()` immediately if there are none.
- `on_enemy_killed()` decrements the count — **it has no callers yet**, because enemies are never destroyed.
- `on_room_cleared()` asks `RunManager.get_next_choices(2)` and instantiates a `Door3D` on each available door-spawn marker, calling `setup_door(choice)` to display the reward icon. If fewer choices come back than markers exist (e.g. the forced boss room), the extra markers simply stay empty.

**`door_3d.gd`** (`class_name Door3D`, `extends Area3D`) — a stationary door (capsule collision radius 1.0, 1×2×0.5 box mesh with the "Horse" material, `Sprite3D` above it at `y = 1.5`, `collision_mask = 2` → player only, `body_entered` wired to `_on_body_entered` in the scene). It has two exports for the hub instance: `is_hub_door` and `starting_room_data`. `_ready` calls `setup_door(starting_room_data)` when it's the hub door. `setup_door(data)` marks it active and shows `data.reward_icon` (hiding the sprite if there's no icon). On body entered:

- **hub door** → `RunManager.start_new_run()` (note: the actual first room is the random combat pick from `start_new_run()`, *not* `starting_room_data` — that field only pre-displays the door's reward icon).
- **normal door** → marks itself inactive, increments `RunManager.current_depth`, and calls `RunManager.request_room_change(target_room_data)`.

**`game_manager.gd`** is the actual scene switcher for room changes (see below).

**Room scenes** (`Scenes/Levels/Rooms/`) all share the base layout: a 10×10 `CSGBox3D` floor (each variant swaps the prototype material — red for `01Combat`/boss/`base_room`, dark for `02Combat`, light for `03Combat`, orange for elite, purple for treasure), a `DoorSpawnMarkers` node with two `Marker3D` children (`DoorSpawn1` / `DoorSpawn2`), and a spawn marker.

> **Under construction:** the rooms are geometry-only right now — no enemies, so every room "clears" and spawns doors immediately. Enemy placement, `on_enemy_killed()` hookup, and actual room rewards/loot are the obvious next steps.

### GameManager

`Scenes/Managers/game_manager.tscn` is the **playable world root** (loaded by the main menu, *not* the project's main scene). Scripted by `Scripts/Managers/game_manager.gd` (`extends Node3D`, no `class_name`):

- `@onready var level_container: Node3D = $LevelContainer` and `@onready var player: Player = $Player` (the `skellington.tscn` instance owned by the manager).
- `_ready` connects `RunManager.room_change_requested` → `_on_room_change_requested`, which:
  1. `queue_free()`s every child of `LevelContainer` (the hub, or the previous room),
  2. instantiates `data.room_scene` as a `BaseRoom` and adds it under `LevelContainer`,
  3. copies the `SpawnPoint` marker's `global_position` **and** `global_rotation` onto the player, or drops the player at `Vector3.ZERO` if the marker is missing.
- Provides the `WorldEnvironment` (black sky + glow) and `DirectionalLight3D`, and starts with `Hub` already instanced under `LevelContainer`.

> Because `_ready` only listens for `room_change_requested`, the *hub* is placed in the scene by hand rather than by `GameManager`. If you change the starting room, edit `LevelContainer` in the scene file.

### The hub

`Scenes/Levels/hub.tscn` is the prototype arena: a large hexagon `Ground`, a `Cube` plus six `Wall` static bodies and one extra `StaticBody3D` (a platform, using the "Horse" easter-egg material), its own `WorldEnvironment` + two `DirectionalLight3D`s, the **`Door3D`** hub door (`is_hub_door = true`, `starting_room_data = Resources/Rooms/Combat/01Combat.tres`), and the `Shopkeeper` NPC.

The player is *not* part of the hub — it lives in the `GameManager`.

`Scenes/Levels/devroom.tscn` is a separate sandbox — flat floor, the player, and one `Slime` enemy — useful for testing combat in isolation. It is **not referenced by anything**; open it manually to use it.

### Stats & save system

Added on branch `SaveLoad-and-PlayerStats`, merged into `main` as PR #5 (`8553aa0`).
Full reference, including a worked guide for adding new stats, lives in
**[`docs/save-and-stats.md`](docs/save-and-stats.md)**.

The data model is complete, but **most of the wiring is still not** — the save
system is wired to exactly one user action (pause-menu Quit) and one hardcoded
autoload, with several silent no-ops remaining. Read that document before
changing any of it.

**Resources** (all in `Scripts/Resources/`, all `extends Resource`):

| Class | File | Fields |
| --- | --- | --- |
| `SaveGame` | `save_game.gd` | `version: int = 1`, `player_data: PlayerData`, `game_data: GameData` |
| `PlayerData` | `player_data.gd` | `health` 10, `max_health` 10, `stamina` 100, `max_stamina` 100, `move_speed` 10, `damage` 1, `defence` 1, `crit_chance` 10, `crit_multi` 1.5, `inventory: Array[String]` |
| `GameData` | `game_data.gd` | `play_time: float`, `runs_beaten: int`, `killed_enemies: Dictionary` |
| `RoomData` | `room_data.gd` | moved here from `Scripts/Utility/Generation/`; not part of the save |
| `ItemData` | `item_data.gd` | `id`, `name`, `description`, `icon`, `is_stackable`, `max_stack_size` — unused, see [P13](#p13--the-inventory--equipment-layer-is-orphaned-stub-code) |
| `EquipmentData` | `equipment_data.gd` | extends `ItemData`; `equipment_slot_type` + seven `bonus_*` stats — unused |
| `EquipmentSlot` | `equipment_slot.gd` | enum only (`NONE`…`RINGS`); **not** a `Resource` |

`SaveGame` pre-instantiates both sub-resources, so the manager can write into
them without null checks. `version` was `float = 0.1` and is now `int = 1`, but
is still never read back — see [P7](docs/save-and-stats.md#p7--version-is-never-validated).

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
2. **Player stats now round-trip correctly.** The `load_form_save_data` typo is fixed and committed, so `load_from_save_data` is found and applied. `GameData` is still never populated — see [P3](docs/save-and-stats.md#p3--gamedata-is-never-populated-or-restored).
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
- `RoomType` was duplicated as an enum in **both** `Scripts/Resources/room_data.gd` and `Scripts/Utility/Generation/run_manager.gd`. That duplication is now removed — `run_manager.gd` references `RoomData.RoomType` throughout (uncommitted on `Inventory`), so `room_data.gd` is the single source of truth.
- Script files are snake_case and the filename matches the `class_name`. This now holds for every script in `Scripts/`: `SaveGame.gd` has been renamed to `save_game.gd` (uncommitted on `Inventory`). The one remaining exception is `save_manager.gd` → `SaveManager`, which is deliberate, being an autoload.

### The save bridge is a duck-typed contract

`SaveManager` does not know the concrete types of the nodes it talks to. It
finds them by group and then probes for methods by **exact string name**:

```gdscript
var player = get_tree().get_first_node_in_group("player")
if player and player.has_method("populate_save_data"):
    player.populate_save_data(current_save.player_data)
```

This guard is what makes the system fail *silently* rather than loudly: a typo
in the method name, or forgetting to add the methods to a node at all, produces
no error — the block is just skipped. When adding a save participant, keep these
names exact:

| Node group | Required methods | Currently defined? |
| --- | --- | --- |
| `player` | `populate_save_data(data: PlayerData)` | ✅ |
| `player` | `load_from_save_data(data: PlayerData)` | ✅ (was misspelled `load_form_save_data`; fixed in PR #5) |
| `game_manager` | `populate_save_data(data: GameData)` | ❌ — not implemented |
| `game_manager` | `load_from_save_data(data: GameData)` | ❌ — not implemented |

Because the lookup is by name and not by type, a `has_method` check on a
mistyped name is indistinguishable from success at the call site. Consider
asserting in debug builds once the contract is settled.

### Renaming a property on a shared node

`Player` is a singleton in practice: `GameManager` owns one instance and reuses
it across every room. Its properties are therefore a de-facto public API
consumed by the state scripts, the save bridge, and the inspector. When
`player_script.gd` renamed `speed` → `move_speed` for the stat block,
`player_dash.gd` was left behind and the dash silently broke at runtime — see
[P1](#p1--was-dash-broken-by-playerspeed-no-longer-existing). After renaming a member
on a node other scripts reach into, grep for the old name; the headless boot
check will not catch it because it only fires on the input path.

Note that `Player`'s fields are written from unrelated systems, so a stat is not
private just because it is declared on one script: `player_dash.gd` writes
`move_speed`, the pause menu triggers a save that reads them, and the interact
handler increments `max_health` (see [P14](#p14--debug-stat-mutation-shipped-in-the-interact-handler)).

### Case-sensitive paths

Godot resource paths are case-sensitive on Linux and case-insensitive on Windows/macOS. `Assets/Slime/textures/` and `Assets/Slime/Textures/` are two different folders on disk but collide on other platforms, and they ship with **duplicate import UIDs**:

```
WARNING: editor_file_system/editor_file_system.cpp - UID duplicate detected between
  res://Assets/Slime/textures/Slime_Green.png and res://Assets/Slime/Textures/Slime_Green.png
```

The lowercase folder is **not** a byte-identical copy of the capitalised one. The
real folder `Textures/` holds seven textures plus `Slime.psd`; the lowercase
`textures/` holds only three (`Slime_Green`, `Slime_Detailed_Green`,
`Slime_Eyes`) — but all three carry the *same* `uid://` as their capitalised
twins, which is what produces the duplicate-UID warning. Nothing references the
lowercase folder: no scene, resource or import file in `Scenes/` or `Resources/`
mentions it. It is a genuine leftover and safe to delete (keep the capitalised
one) to clear the warnings and make the project portable:

```bash
git rm -r Assets/Slime/textures
```

### Verifying the project still loads

The fastest end-to-end check, which exercises autoloads, the main scene, and every scene it pulls in:

```bash
godot --headless --quit-after 120
```

Clean output means the whole boot chain — including the `RunManager`, `SaveManager` and `SettingsManager` autoloads and every `RoomData` resource — parsed successfully.

> **This check has a blind spot:** it only covers what runs on boot. It will
> happily report success while the dash is throwing errors every frame, because
> nothing in it presses a key. Input-path and save-path code has to be
> exercised manually (or by a headless test that drives the state machine
> directly). Treat a clean run here as "it loads", not "it works".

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
- **Weapons (unused):** `Assets/KayKit Weapons/gltf/` — a KayKit glTF weapon set (axes, bows, daggers, hammers, shields, staves, fists). Currently **untracked in git** and referenced by nothing; presumably intended as the art for the equipment layer. KayKit is CC0, but no licence file is bundled in the folder the way the other asset packs are — add one before shipping.
- `Assets/PSX cans/` — unused art drop.
- `Assets/Slime/textures/` — unreferenced duplicate folder, see [Case-sensitive paths](#case-sensitive-paths).

Third-party licences live next to their assets: `Assets/Slime/Licence.txt`, `Assets/Skeleton2/License.txt`, `Assets/Prototype/kenney_prototype-textures/License.txt`.

---

## Current status & known notes

**Implemented:**

- **Main menu** with an animated 3D skeleton backdrop in a `SubViewport`, Play / Settings (stub) / Quit
- **Pause menu** on `Esc` with Resume / Settings (stub) / Quit-to-main-menu; **Quit saves to slot 1** before returning to the menu
- 3D player controller (WASD movement, gravity, dash state) with skeleton model, collision, and model rotation toward movement
- Player state machine (Idle / Move / Dash) — **dash works again** on `Inventory`
- Isometric **PhantomCamera3D** follow camera on the player (with `PhantomCameraHost`)
- Slime enemy with wandering AI, chase ("follow"), and attack states driven by an animation-based ability system
- Melee ability that spawns a visual at the enemy → player position
- Player ↔ interactable detection with an on-screen interact prompt
- Shopkeeper NPC that reacts to interaction: taunt animation **plus a typewriter dialogue box** with random placeholder lines
- Debug on-screen console log as an autoload
- Hub and devroom levels, physics layer naming, input map
- **Procedural run flow (prototype):** `RunManager` autoload backed by a properly wired `run_manager.tscn` (all six room resources in `room_pool`), `RoomData` resources, room scenes, and `Door3D` doors — the **hub door starts a run**; clearing a room spawns two doors to the next (weighted) rooms; the final depth forces a boss room
- **`GameManager` world scene:** environment/lighting, a `LevelContainer` that hosts the hub, an owned `Player`, and signal-driven room transitions that swap levels *without* loading a new scene
- **Stat block + save/load (partially working):** `SaveGame` / `PlayerData` / `GameData` resources, `SaveManager` and `SettingsManager` autoloads, and a working `populate_save_data` / `load_from_save_data` bridge on `Player`. **Player stats genuinely save and load now**; `GameData`, run progress, and the settings file do not. See [Stats & save system](#stats--save-system) and [P3](docs/save-and-stats.md#p3--gamedata-is-never-populated-or-restored)–[P15](#p15--the-player-hardcodes-a-save-slot-and-autoloads-on-every-_ready).
- **`room_data.gd` relocated** to `Scripts/Resources/` so every serialisable `Resource` lives together (all six room `.tres` files and `run_manager.tscn` repointed, script `.uid` preserved)

**In progress, not integrated:**

- **Inventory / equipment layer:** `ItemData`, `EquipmentData`, `EquipmentSlot` and `InventoryManager` are type declarations and nothing else. No item instances, no autoload, no UI, no connection to `PlayerData.inventory`. See [P13](#p13--the-inventory--equipment-layer-is-orphaned-stub-code).
- `Assets/KayKit Weapons/` — untracked weapon art, presumably destined for the equipment slots, currently referenced by nothing.

**Placeholder / unfinished (as noted in code):**

- **Debug stat mutation in the interact handler** — `E` adds `+3` to `max_health` and prints it. Committed, and it feeds straight into the save file. See [P14](#p14--debug-stat-mutation-shipped-in-the-interact-handler).
- **The player hardcodes save slot 1** and force-loads it in `_ready()`, so there is no "new game" path at all. See [P15](#p15--the-player-hardcodes-a-save-slot-and-autoloads-on-every-_ready).
- Rooms are geometry-only: no enemies placed yet, so doors spawn immediately; `on_enemy_killed()` has no callers
- No health, damage, or death system at all — `MeleeAttack.damage` is unused and enemies are never removed, so `BaseRoom.enemies_remaining` can never drop to zero through combat
- The melee visual spawned by `MeleeAttack` is never freed
- `01_combat_room.tscn` still contains an instanced `Skellington` player (leftover from the "Add run manager scene" commit) — but the player is now owned by `GameManager`, so entering that room yields **two** player bodies (`GameManager.Player` and `LevelContainer.CombatRoom.Skellington`). This also confuses `BaseRoom._ready`, which counts `enemy`-group nodes globally, and `get_first_node_in_group("player")`, which may return either one — which matters more now that `SaveManager` writes to whichever player it finds first
- Spawn markers are missing or misnamed in almost every room: `game_manager.gd` looks for `SpawnPoint`, but only `01_boss_room.tscn` has one; `base_room.tscn` uses `SpawnPosition`; and the three combat rooms, the elite room and the treasure room have **no spawn marker at all**, so entering them drops the player at `Vector3.ZERO`
- `Door3D._on_body_entered` guards with `if not is_active and not body.is_in_group("player")` — the `and` reads like an intended `or`, meaning active doors trigger on *any* body and used doors can re-trigger from the player
- `RunManager.room_pool` is filled by hand in `run_manager.tscn` (TODO: automate it by scanning the filesystem); `RoomType.SHOP` has no shop rooms
- Enemy abilities are picked at random — no weighting yet (`ability_container.gd` TODO)
- `interact_component.gd` declares `var parent = Node3D` (assigning the *class* to the variable) and only gets a real value in `_ready`; any `interact()` call before `_ready` would fail
- `state.gd` and `player_state.gd` still duplicate the same base-state concept
- `PlayerIdle`/`PlayerMove`/`PlayerDash` reach the player through `$"../.."` and `$"../../skeleton"` — they only work at that exact position in the tree
- Player dash values (speed 30, duration 2 s) are placeholder-tuned, and `move_speed` dropped from the old `speed` default of 15 to 10 — an unannounced change to how fast the player walks
- No numbers-go-up/incremental gameplay; quitting to the main menu saves stats but discards the run
- `kanban_tasks_data.kanban` is an orphaned leftover from the removed `kanban_tasks` plugin (the board is now tracked by `Todo_Manager`, which reads the remaining `#TODO`s in `main_menu.gd`, `ability_container.gd`, `run_manager.gd` and `settings_manager.gd`)
- `Scenes/Utility/StateMachines/`, `Scripts/Levels/` and `state/` are empty directories
- Some `phantom_camera` **addon example** scenes reference a `player_character_body_2d_4.3.gd` that isn't in the repo — third-party sample content, not loaded by this game

---

## Known problems

A record of what is currently broken, ordered by how likely you are to trip over
it. Items prefixed **FIXED** are resolved in the working tree on `Inventory` but
are not yet committed — see [Development notes](#development-notes).

### P1 — Was: dash broken by `player.speed` no longer existing

**Status: FIXED in the working tree, uncommitted.**

`player_script.gd` renamed `speed` → `move_speed` when the stat block landed, but
`player_dash.gd` kept assigning to `player.speed` on lines 14, 15 and 25. GDScript
treats a write to a non-existent property as a **runtime script error**, not a
warning, so pressing `Shift` threw the moment the dash state was entered:

```
SCRIPT ERROR: Invalid assignment of property or key 'speed' with value of type
'float' on a base object of type 'CharacterBody3D (Player)'.
```

All three references are now `player.move_speed` in the working tree. Note this
regression and its fix were **both** uncommitted for most of its life, so anyone
checking out `main` gets a broken dash.

### P2 — Was: player stats never restored (`load_form_save_data` typo)

**Status: FIXED and committed** (`d4d2aec`, PR #5).

`save_manager.gd` guards its call with `player.has_method("load_from_save_data")`,
while the player defined `load_form_save_data` ("form", not "from"). `has_method`
returned `false`, the whole block was skipped, and **loading silently left the
player untouched** — `load_game()` still returned `true` and printed
`"Game loaded succefully from …"`. Saving was unaffected. Renamed in `d4d2aec`
(PR #5); `PlayerData` now genuinely round-trips. The silent-guard design that
hid this is still there — see [P8](docs/save-and-stats.md#p8--a-corrupt-save-fails-almost-silently).

### P3–P12 — Everything else in the save/stat layer

Full detail, with code excerpts and a "how to add a stat" guide, is in
[`docs/save-and-stats.md`](docs/save-and-stats.md#5-known-problems). In brief:

- **P3** `GameData` is never populated or restored — `GameManager` implements neither `populate_save_data` nor `load_from_save_data`, so `play_time`, `runs_beaten` and `killed_enemies` are dead declarations. The `"game_manager"` group *is* on the scene root, so the lookup succeeds and the `has_method` guard is what fails.
- **P4** Run progress is not saved at all — `RunManager.current_depth` / `current_room` are not in `GameData`, so a load resumes in the hub at depth 1.
- **P5** `SettingsManager` is entirely inert — values are read and discarded; `save_settings()` overwrites with hardcoded constants whose values contradict the fallbacks `load_settings()` assumes.
- **P6** `current_save` is one shared mutable instance allocated once — after a load it *is* the on-disk resource, so a later save to another slot carries fields over; there is no "new game" path. Aggravated by P15.
- **P7** `SaveGame.version` has been changed from `float = 0.1` to `int = 1`, but it is still written and never read, so there is no migration hook and no compatibility gate.
- **P8** A corrupt or wrong-type save makes `load_game()` return `false`. A bare `push_warning("Something failed")` was added in the working tree, which is better than nothing but still says nothing useful.
- **P9** The stats have no gameplay effect — every field except `move_speed` is read by nothing; there is no health, stamina, damage, crit or inventory behaviour. Worse, `max_health` is mutated by the interact handler — see P14.
- **P10** Every stat is declared twice (on `Player` and on `PlayerData`) and synced by hand; a stat added to one class only is silently dropped.
- **P11** `RoomType` was duplicated between `Scripts/Resources/room_data.gd` and `Scripts/Utility/Generation/run_manager.gd`. ✅ FIXED, uncommitted — `run_manager.gd` now uses `RoomData.RoomType` throughout.
- **P12** `SaveGame.gd` was the only PascalCase script in `Scripts/`. ✅ FIXED, uncommitted — renamed to `save_game.gd`.

### P13 — The inventory / equipment layer is orphaned stub code

The branch's newest work has four files and no users:

| File | Contents | Used by |
| --- | --- | --- |
| `Scripts/Resources/item_data.gd` | `ItemData` — `id`, `name`, `description`, `icon`, `is_stackable`, `max_stack_size` | nothing |
| `Scripts/Resources/equipment_data.gd` | `EquipmentData extends ItemData` — `equipment_slot_type` + 7 `bonus_*` stats | nothing |
| `Scripts/Resources/equipment_slot.gd` | `class_name EquipmentSlot` + an enum only | referenced by `EquipmentData` |
| `Scripts/Managers/inventory_manager.gd` | `InventoryManager` — a `stats_changed` signal, `max_inventory_slots = 20`, `inventory: Array[ItemData]` | **nothing instantiates it** |

Concrete problems:

- **`InventoryManager` is never instantiated.** It declares `class_name` and `extends Node` but is **not** in `project.godot`'s `[autoload]` list, and no scene contains it. It cannot run.
- **Three incompatible inventory representations now coexist:** `Player.inventory: Array[String]`, `PlayerData.inventory: Array[String]` (which is what actually gets saved), and `InventoryManager.inventory: Array[ItemData]`. Nothing bridges them, so any future item system has to pick one and migrate the save format.
- **`EquipmentSlot` is not a `Resource`** — it is a bare `class_name` with an enum, so it implicitly `extends RefCounted`. That is a legitimate Godot pattern for a type namespace, but it means `equipment_slot_type` cannot be edited as an `Object`-typed export and it will not serialise on its own.
- **`EquipmentData.bonus_attack` does not match any player stat.** The player calls its attack stat `damage`, and `PlayerData` likewise. The bonus fields will need renaming to `bonus_damage` / `bonus_defence` before they can be summed onto `PlayerData`.
- **`ItemData.name` shadows a well-known engine property.** `Resource` does not declare `name` today (only `Node` does), so this parses and works — but any code that later treats an `ItemData` as a node, or that passes it somewhere expecting `Object.name`, will be surprised. `display_name` would be safer.
- **There are no item resources.** No `.tres` implements `ItemData`, and `Assets/KayKit Weapons/` (the likely art source) is untracked and unreferenced.

### P14 — Debug stat mutation shipped in the interact handler

`player_script.gd` `_unhandled_input` contains two lines that look like leftover debugging, and they are **committed to `main`**:

```gdscript
if Input.is_action_just_pressed("interact"):
    %PlayerInteractComponent.interact()
    max_health += 3
    DebugUI.print(str(max_health))
```

Every `E` press permanently raises the player's max health by 3 and prints the
running total to the debug console. Because the pause menu saves on Quit and
`max_health` is part of `PlayerData`, this **writes into the save file** — talk to
the shopkeeper a few times and the inflated stat persists. It is also the only
code in the project that mutates a stat, so it silently invalidates any
balancing you do against the default of 10.

### P15 — The player hardcodes a save slot and autoloads on every `_ready`

`player_script.gd`:

```gdscript
func _ready() -> void:
    pause_menu = get_tree().get_first_node_in_group("pause_menu")
    SaveManager.load_game(1)
```

This is committed and has three consequences:

- **There is no "new game" path.** Every session reads `user://save_slot_1.tres` before the player touches a single input, so a first-time player and a returning player are indistinguishable and there is no way to start clean.
- **The slot is hardcoded to `1`,** and the pause menu's Quit saves to hardcoded `1` too. They happen to agree, so save/load round-trips, but nothing about that is enforced.
- **It fires on *every* `_ready()`,** not once per session. Combined with the duplicate player in `01_combat_room.tscn` (which is also in the `player` group), entering that room runs the load twice, and the result depends on which player `get_first_node_in_group("player")` happens to return.

There is also an ordering hazard: `Player._ready()` calls into `SaveManager`, which does `get_tree().get_first_node_in_group("player")`. That resolves because the player is already in the tree at its own `_ready`, but it means the save is applied *before* `GameManager._ready()` has wired anything up, and any future bridge on the manager would race it.

---

## Development notes

- Current branch: **`Inventory`**, branched from `main` at `8553aa0` (merge of PR #5, `AverageKasper/SaveLoad-and-PlayerStats`). Branches: `main`, `Menus`, `SaveLoad-and-PlayerStats`, `ProceduralGeneration`, `Inventory`, plus `origin/player_movement` (never merged here).
- **The stat/save work is now committed and merged** (PR #5, `8553aa0`) — the older notes claiming it was untracked no longer apply.
- **Uncommitted work currently in the tree:** the P1 dash fix, the P11 `RoomType` de-duplication, the P12 `SaveGame.gd` → `save_game.gd` rename, and a `push_warning` in `load_game()`.
- **Untracked work:** `Scripts/Managers/inventory_manager.gd`, `Scripts/Resources/{item,equipment_data,equipment_slot}.gd`, `Scripts/Resources/save_game.gd` and their `.uid` files, and `Assets/KayKit Weapons/`. Note that the P12 rename means `SaveGame.gd` is currently *deleted* from the working tree while `save_game.gd` is *untracked* — that pair must be committed together or the rename looks like a deletion.
- The menu work landed in `61bcc06` / PR #4.
- Recent history: `d4d2aec` added the player stats and save scaffolding (PR #5); `c845a4d` swapped the kanban plugin for `Todo_Manager` and moved room transitions into `GameManager`; `375c100` added `run_manager.tscn` and the `game_manager.tscn` world setup; `8a57867` reworked the base-room flow (marker-based doors, boss room); the player controller and state machines were originally imported/adapted from a previous project ("TOTE").
- `project_time_tracker.json` is filled by the `project-time-tracker` plugin (and is gitignored).
- Run `godot --headless --quit-after 120` before pushing any change that adds a scene reference. **It currently passes clean** on this branch (verified against Godot 4.7.2). Remember it only proves the project *loads* — it will not catch P14 (fires on input), P13 (never instantiated), or the spawn-marker gaps in the room scenes, all of which are invisible to a boot that never enters a room.
