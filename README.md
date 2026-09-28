# NumbersGoUp

**Game Project 3** — a 3D Godot prototype focused on player movement, basic enemy AI combat, NPC interaction, a **procedural room-generation / run flow**, and a **main menu + pause menu** shell around it all.

The app boots into a `MainMenu`, which launches a `GameManager` world that hosts a *hub* arena and swaps in procedurally chosen rooms underneath a `LevelContainer`, with the player owned by the manager rather than by individual rooms. A hub door starts a branching, dungeon-style run. The numbers-go-up gameplay itself is not implemented yet.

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
  Managers/game_manager.gd     GameManager logic — swaps rooms + repositions the player
  UI/
    main_menu.gd               Title screen logic (3D backdrop tween, Play/Quit)
    pause_menu.gd              Pause overlay logic (pause/resume, back to main menu)
    game_ui.gd                 GameUI HUD logic (interact icon + dialogue box)
  Utility/
    debug_ui.gd                DebugUI autoload script
    state.gd                   Generic enemy State base
    Generation/                RunManager, RoomData, BaseRoom, Door3D
state/                         Empty directory (unused)
```

> `Scripts/Levels/` also exists but is empty.

### Root-level files

- `project.godot` — engine configuration (project name `NumbersGoUp`, main scene, input map, physics layers, autoloads)
- `kanban_tasks_data.kanban` — leftover Kanban board data from the removed `kanban_tasks` plugin (orphaned — the file is no longer read by any plugin)
- `project_time_tracker.json` — dev-time tracking data (gitignored)
- `icon.svg` — project icon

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
- **Resume** → `resume()`. **Settings** → `DebugUI` stub. **Quit** → unpause, then `change_scene_to_file(MAIN_MENU_SCENE)`.
- It is found via `get_tree().get_first_node_in_group("pause_menu")` (cached on `Player` in `_ready`), not via a hard node path.

> The Quit button going to the main menu is a *session*-level exit, not a "leave the run" action — there is no save system yet, so in-progress run state is lost.

### Player camera

The player scene uses **PhantomCamera3D**: an isometric-style follow camera (`follow_mode = 2`, `follow_offset = Vector3(8, 12, 8)`, damping enabled, `top_level`), with a `Camera3D` + `PhantomCameraHost` underneath. The camera sits at an angled isometric view rather than a plain first/third-person camera.

### Player (`Scripts/Characters/Player/`)

**`player_script.gd`** (`class_name Player`, `extends CharacterBody3D`) is the player body (root node in `skellington.tscn` is named `Player`, in the **`player`** group):

- `@export var speed` determines move speed (default **15** in code; the dash state overrides it).
- `get_input()` samples `Input.get_vector("move_left", "move_right", "move_forward", "move_backward")`, converts it to world space via the body's basis, and sets horizontal velocity directly. With no input it lerps velocity back to zero with `move_toward`.
- The `skeleton` model rotates to face the movement direction (`look_at` toward the movement target).
- `_physics_process` applies gravity when airborne (using `get_gravity()`) and calls `move_and_slide()`.
- `_unhandled_input` triggers `%PlayerInteractComponent.interact()` when the `interact` action (`E`) is pressed, and `pause_menu.pause()` when the `pause` action (`Esc`) is pressed (null-guarded, so the player still works if no pause menu is present).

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
- **`PlayerDash`** (`player_dash.gd`) — on entry stores the normal speed, sets `speed = dash_speed` (exported, default **30**) and samples input once. A `dash_timer` accumulates (`dash_timer += 10 * delta`) until it reaches `dash_time` (exported, default **2**), during which the skeleton spins on the spot (`rotate_object_local`). When the timer expires it restores the normal speed, re-samples input, and transitions to `playermove` or `playeridle`. (Placeholder tuning — values are not "game-balanced".)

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

- `RoomType` enum: `COMBAT, TREASURE, ELITE, SHOP, BOSS` (`SHOP` is defined but no shop rooms exist yet).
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

- `class_name` gives a global type. Autoload **node names** (`DebugUI`, `RunManager`) give a global *value* — neither resolves inside a `--script` harness, because that replaces the main loop. If you write throwaway test scripts, they will report spurious `Identifier not found` for these.
- `RoomType` is duplicated as an enum in **both** `room_data.gd` and `run_manager.gd`. They must stay in sync by hand.

### Case-sensitive paths

Godot resource paths are case-sensitive on Linux and case-insensitive on Windows/macOS. `Assets/Slime/textures/` and `Assets/Slime/Textures/` are two different folders on disk but collide on other platforms, and they currently ship with **duplicate import UIDs**:

```
WARNING: editor_file_system/editor_file_system.cpp:1405 - UID duplicate detected between
  res://Assets/Slime/textures/Slime_Green.png and res://Assets/Slime/Textures/Slime_Green.png
```

The lowercase folder is an unreferenced, byte-identical leftover — nothing imports it. Delete it (and keep the capitalised one) to clear the warnings and make the project portable:

```bash
git rm -r Assets/Slime/textures
```

### Verifying the project still loads

The fastest end-to-end check, which exercises autoloads, the main scene, and every scene it pulls in:

```bash
godot --headless --quit-after 120
```

Clean output means the whole boot chain — including the `RunManager` autoload and every `RoomData` resource — parsed successfully.

---

## Assets

- **Player:** `Assets/Skeleton/` — `skeleton.blend` model with `GameBoyColor` and `Variant2` texture variants. Also used as the main-menu backdrop.
- **NPC:** `Assets/Skeleton2/` — `skeleton.fbx` (shopkeeper) plus `Textures/`.
- **Enemy:** `Assets/Slime/` — `Slime_fbx.fbx` (imported by `Slime.tscn`) plus `Slime.blend`/`.glb` sources and `Textures/`.
- **Prototype placeholders:** `Assets/Prototype/kenney_prototype-textures/` (Kenney CC0 texture pack: Dark/Green/Light/Orange/Purple/Red), used by `Assets/Materials/PrototypeDark.tres`, `PrototypeGreen.tres`, `PrototypeLight.tres`, `PrototypeOrange.tres`, `PrototypePurple.tres`, `PrototypeRed.tres`.
- **Easter eggs:** `Assets/Easter eggs/` — `Horse.tres` material (used on a hub platform and on the `Door3D` mesh), `man.png`, `MindBogglingEffects.png`, `ImScaredOfTheDark.jpg`, `SkeletonSmokin.jpg` (the last three double as door reward icons).
- **UI:** `Assets/2D/UI/InteractButton.png` and `Assets/2D/UI/dialogue_box_style.tres`.
- `Assets/PSX cans/` — unused art drop.

Third-party licences live next to their assets: `Assets/Slime/Licence.txt`, `Assets/Skeleton2/License.txt`, `Assets/Prototype/kenney_prototype-textures/License.txt`.

---

## Current status & known notes

**Implemented:**

- **Main menu** with an animated 3D skeleton backdrop in a `SubViewport`, Play / Settings (stub) / Quit
- **Pause menu** on `Esc` with Resume / Settings (stub) / Quit-to-main-menu
- 3D player controller (WASD movement, gravity, dash state) with skeleton model, collision, and model rotation toward movement
- Player state machine (Idle / Move / Dash)
- Isometric **PhantomCamera3D** follow camera on the player (with `PhantomCameraHost`)
- Slime enemy with wandering AI, chase ("follow"), and attack states driven by an animation-based ability system
- Melee ability that spawns a visual at the enemy → player position
- Player ↔ interactable detection with an on-screen interact prompt
- Shopkeeper NPC that reacts to interaction: taunt animation **plus a typewriter dialogue box** with random placeholder lines
- Debug on-screen console log as an autoload
- Hub and devroom levels, physics layer naming, input map
- **Procedural run flow (prototype):** `RunManager` autoload backed by a properly wired `run_manager.tscn` (all six room resources in `room_pool`), `RoomData` resources, room scenes, and `Door3D` doors — the **hub door starts a run**; clearing a room spawns two doors to the next (weighted) rooms; the final depth forces a boss room
- **`GameManager` world scene:** environment/lighting, a `LevelContainer` that hosts the hub, an owned `Player`, and signal-driven room transitions that swap levels *without* loading a new scene

**Placeholder / unfinished (as noted in code):**

- Rooms are geometry-only: no enemies placed yet, so doors spawn immediately; `on_enemy_killed()` has no callers
- No health, damage, or death system at all — `MeleeAttack.damage` is unused and enemies are never removed, so `BaseRoom.enemies_remaining` can never drop to zero through combat
- The melee visual spawned by `MeleeAttack` is never freed
- `01_combat_room.tscn` still contains an instanced `Skellington` player (leftover from the "Add run manager scene" commit) — but the player is now owned by `GameManager`, so entering that room yields **two** player bodies (`GameManager.Player` and `LevelContainer.CombatRoom.Skellington`). This also confuses `BaseRoom._ready`, which counts `enemy`-group nodes globally, and `get_first_node_in_group("player")`, which may return either one
- Spawn-point naming mismatch: `base_room.tscn`'s marker is called `SpawnPosition` while `game_manager.gd` looks for `SpawnPoint`; only the boss room has a `SpawnPoint` today, so most rooms drop the player at `Vector3.ZERO`
- `Door3D._on_body_entered` guards with `if not is_active and not body.is_in_group("player")` — the `and` reads like an intended `or`, meaning active doors trigger on *any* body and used doors can re-trigger from the player
- `RunManager.room_pool` is filled by hand in `run_manager.tscn` (TODO: automate it by scanning the filesystem); `RoomType.SHOP` is defined in two places but has no shop rooms
- Enemy abilities are picked at random — no weighting yet (`ability_container.gd` TODO)
- `interact_component.gd` declares `var parent = Node3D` (assigning the *class* to the variable) and only gets a real value in `_ready`; any `interact()` call before `_ready` would fail
- `state.gd` and `player_state.gd` still duplicate the same base-state concept
- `PlayerIdle`/`PlayerMove`/`PlayerDash` reach the player through `$"../.."` and `$"../../skeleton"` — they only work at that exact position in the tree
- Player dash values (speed 30, duration 2 s) are placeholder-tuned, and `player_script.gd`'s `speed` default (15) is only used if the scene doesn't override it
- No save/load, no numbers-go-up/incremental gameplay; quitting to the main menu discards the run
- `kanban_tasks_data.kanban` is an orphaned leftover from the removed `kanban_tasks` plugin (the board is now tracked by `Todo_Manager`, which reads TODO/HACK/FIXME comments in scripts)
- `Scenes/Utility/StateMachines/`, `Scripts/Levels/` and `state/` are empty directories
- Some `phantom_camera` **addon example** scenes reference a `player_character_body_2d_4.3.gd` that isn't in the repo — third-party sample content, not loaded by this game

## Development notes

- Current branch: **`Menus`**, branched from `main` after `3ea2978` (merge of PR #3, `AverageKasper/ProceduralGeneration`). Branches: `main`, `Menus`, `ProceduralGeneration`, plus `origin/player_movement` (never merged here).
- The menu work (`main_menu.tscn`, `pause_menu.tscn` and their scripts) is **not committed yet**.
- Recent history: `c845a4d` swapped the kanban plugin for `Todo_Manager` and moved room transitions into `GameManager`; `375c100` added `run_manager.tscn` and the `game_manager.tscn` world setup; `8a57867` reworked the base-room flow (marker-based doors, boss room); the player controller and state machines were originally imported/adapted from a previous project ("TOTE").
- `project_time_tracker.json` is filled by the `project-time-tracker` plugin (and is gitignored).
- Run `godot --headless --quit-after 120` before pushing any change that adds a scene reference.
