# NumbersGoUp

**Game Project 3** — a 3D Godot prototype currently focused on player movement, basic enemy AI combat, NPC interaction, and a new **procedural room-generation / run flow**. Built as a small arena *"hub"* sandbox with a door that leads into a branching, dungeon-style run of procedurally chosen rooms. The numbers-go-up gameplay itself is not implemented yet.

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
| `kanban_tasks` | In-editor Kanban board (data in `kanban_tasks_data.kanban`, currently empty) |
| `phantom_camera` | Camera system (see [Player camera](#player-camera)) |
| `project-time-tracker` | Development time tracking (`project_time_tracker.json`) |
| `script-ide` | Script editor enhancements |

### Autoloads (registered in `project.godot`)

| Autoload | Source | Role |
| --- | --- | --- |
| `PhantomCameraManager` | PhantomCamera addon | Camera manager singleton |
| `DebugUI` | `Scenes/Utility/debug_ui.tscn` | On-screen debug log (see [Debug UI](#debug-ui-on-screen-console-autoload)) |
| `RunManager` | `Scripts/Utility/Generation/run_manager.gd` | Run/depth state + room selection and scene switching (see [Run & room generation](#run--room-generation)) |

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
    Player/skellington.tscn    The player character
    Enemies/Slime.tscn         Slime enemy (FBX model + AI)
    NPC/Shopkeeper.tscn        Interactable shop NPC with dialogue
  Components/                  Reusable interact components (Area3D-based)
  Levels/
    hub.tscn                   Main scene — arena with walls, ground, player, shopkeeper, and the run-starting door
    devroom.tscn               Dev/test room (floor, player, slime)
    Rooms/                     Room scenes used by the run generator
      base_room.tscn           Base room layout (floor + door-spawn markers)
      Combat/ Elite/ Treasure/ Boss/   Room variants (same layout, different prototype materials)
  Managers/game_manager.tscn   Empty placeholder Node3D — not yet wired into any scene
  UI/game_ui.tscn              Player HUD (interact prompt + dialogue box)
  Utility/
    debug_ui.tscn              DebugUI autoload scene
    Generation/door_3d.tscn    Door that loads the next room
    StateMachines/             Empty directory (unused)
Scripts/
  Characters/
    Player/                    Player controller + player state machine
    Enemies/                   Enemy base, AI state machine, ability system
    NPC/shopkeeper.gd          Shopkeeper interaction + dialogue handler
  Components/                  InteractComponent / PlayerInteractComponent
  UI/game_ui.gd                GameUI HUD logic (interact icon + dialogue box)
  Utility/
    debug_ui.gd                DebugUI autoload script
    state.gd                   Generic enemy State base
    Generation/                RunManager, RoomData, BaseRoom, Door3D
state/                         Empty directory (unused)
```

> `Scripts/Levels/` also exists but is empty.

### Root-level files

- `project.godot` — engine configuration (project name `NumbersGoUp`, main scene, input map, physics layers, autoloads)
- `kanban_tasks_data.kanban` — Kanban board data (empty: no tasks tracked yet)
- `icon.svg` — project icon

---

## Controls (input map)

Defined in `project.godot` under `[input]`:

| Action | Key |
| --- | --- |
| `move_forward` / `move_backward` | `W` / `S` |
| `move_left` / `move_right` | `A` / `D` |
| `dash` | `Shift` |
| `interact` | `E` |
| `toggle_console` | `` ` `` (backtick/tilde, the key left of `1`; labeled `§` and / or `` ` `` depending on keyboard layout) |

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

## How the systems work

### Main scene & scene flow

The **main scene** is `Scenes/Levels/hub.tscn` (project `run/main_scene="uid://ccdk0l6vho3e5"`). It is a prototype arena: a large hexagon ground, several cube walls, a couple of platform cubes (one uses the "Horse" easter-egg material), the player (`Skellington`) and the `Shopkeeper` NPC.

Since the "Add procedural room generation flow" commit, the hub also contains a **`Door3D`** (a *hub door*, `is_hub_door = true`) configured with `starting_room_data = Resources/Rooms/Combat/01Combat.tres`. Walking into it starts a run by loading that first combat room.

`Scenes/Levels/devroom.tscn` is a separate sandbox — flat floor, the player, and one `Slime` enemy — useful for testing combat in isolation.

### Player camera

The player scene now uses **PhantomCamera3D**: an isometric-style follow camera (`follow_mode = 2`, `follow_offset = Vector3(8, 12, 8)`, damping enabled, `top_level`), with a `Camera3D` + `PhantomCameraHost` underneath. The camera sits at an angled isometric view rather than a plain first/third-person camera.

### Player (`Scripts/Characters/Player/`)

**`player_script.gd`** (`class_name Player`, `extends CharacterBody3D`) is the player body:

- `@export var speed` determines move speed (default **15** in code; the dash state overrides it).
- `get_input()` samples `Input.get_vector("move_left", "move_right", "move_forward", "move_backward")`, converts it to world space via the body's basis, and sets horizontal velocity directly. With no input it lerps velocity back to zero with `move_toward`.
- The `skeleton` model rotates to face the movement direction (`look_at` toward the movement target).
- `_physics_process` applies gravity when airborne (using `get_gravity()`) and calls `move_and_slide()`.
- `_unhandled_input` triggers `%PlayerInteractComponent.interact()` when the `interact` action (`E`) is pressed (fixed to fire from any player state).
- The player node is in the **`player` group**, which enemies and doors look up via `get_tree().get_first_node_in_group("player")`.

The player scene (`skellington.tscn`) hierarchy:
```
Skellington (CharacterBody3D, Player script, group "player")
├── PhantomCamera3D (isometric follow camera, top_level)
├── Camera3D
│   └── PhantomCameraHost
├── skeleton (skeleton.blend model, editable, faces movement direction)
├── CollisionShape3D (capsule)
├── PlayerStateMachine
│   ├── PlayerIdle
│   ├── PlayerMove
│   └── PlayerDash
├── GameUI (HUD)
└── PlayerInteractComponent (Area3D)
```

### Player state machine

**`player_state_machine.gd`** is a generic `Node` that:

1. Scans its children for `PlayerState` nodes and registers them in a dictionary (keyed by lowercased node name).
2. Calls `enter()` on the exported `initial_state` (in the scene: `PlayerIdle`).
3. Forwards `_process` → `update()` and `_physics_process` → `physics_update()` to the current state.
4. Handles transitions: states emit `player_state_transitioned(self, "statename")`; the machine validates the state comes from the current state, calls `exit()` on the old state and `enter()` on the new one. (The old DebugUI logging — with its "Current Enemy State" copy-paste message — has been removed from the player machine; the player states now use plain `print()`.)

**`player_state.gd`** (`class_name PlayerState`, `extends Node`) is the abstract base for player states (signals `player_state_transitioned`; no-op `enter/exit/update/physics_update`).

States:

- **`PlayerIdle`** — sets velocity to zero on entry, polls input every physics frame; transitions to `playermove` when velocity becomes non-zero.
- **`PlayerMove`** — drives the player via `player.get_input()`; transitions to `playeridle` when velocity is zero, or `playerdash` when `dash` (`Shift`) is pressed.
- **`PlayerDash`** — on entry stores the normal speed, sets `speed = dash_speed` (exported, default **30**) and samples input once. A `dash_timer` accumulates (`dash_timer += 10 * delta`) until it reaches `dash_time` (exported, default **2**), during which the skeleton spins on the spot (`rotate_object_local`). When the timer expires it restores the normal speed and transitions to `playermove` or `playeridle`. (Placeholder tuning — values are not "game-balanced".)

### Enemy AI (`Scripts/Characters/Enemies/`)

**`enemy_base.gd`** (`class_name Enemy`, `extends CharacterBody3D`) is the enemy root: calls `move_and_slide()` every physics frame and logs to `DebugUI` on `_ready`. The Slime scene also brings a concave triangle-mesh collision shape generated from the FBX.

**`enemy_state_machine.gd`** is a generic `Node` with one important job beyond the player machine: it **auto-wires dependencies**. On `_ready` it:

1. Locates the enemy's `AnimationPlayer`, trying in order: `Model/Slime_fbx/AnimationPlayer` → root `AnimationPlayer` → `Model/AnimationPlayer`.
2. Locates the enemy's `AbilityContainer`.
3. Registers `State` children and connects their `state_transitioned` signal.
4. Calls `set_references(enemy, anim_player, ability_container)` on every state that implements it.
5. Logs every transition to `DebugUI` as *"Current Enemy State: …"* (this string is legitimately used by the **enemy** machine, unlike the earlier player-machine copy-paste which has been removed).

**`state.gd`** (`class_name State`) is the *generic* enemy-state base, separate from `PlayerState` (a small duplication — both define the same signal/enter/exit/update/physics_update shape, and the enemy states also use a `set_references()` convention that `State` does not declare).

Enemy states (Slime):

- **`EnemyIdle`** (`idle.gd`) — wander behaviour: picks a random direction and wander/idle timers. Plays `idle`/`walk`/`wander` animations depending on speed. Every frame it measures the horizontal distance to the player (from the `player` group) and transitions to **`follow`** when the player is within `detect_range` (default 10).
- **`EnemyFollow`** (`follow.gd`) — chases the player's horizontal position while outside `min_attack_range` (default 2), accelerating with `move_toward`. Transitions to **`idle`** if the player is lost or farther than `max_follow_range` (default 15), and to **`attack`** when close enough.
- **`EnemyAttack`** (`attack.gd`) — stops the enemy, pulls a random ability from the `AbilityContainer`, plays the ability's animation, and waits for `animation_finished` before calling `ability.execute(enemy, player)`. After the ability's `cooldown_timer` amount of `attack_timer` time it returns to `follow`. It handles fallback cases (no ability / no player / no animation) with a short 0.5 s timer, and carefully disconnects the `animation_finished` signal on `exit()` to avoid leaks.

### Ability system

Designed as a data-driven "attack toolbox" for enemies:

- **`ability_container.gd`** (`class_name AbilityContainer`) — scans children for `EnemyAbility` nodes and indexes them by lowercased name. `get_ability()` returns a **random** ability (there is a `#TODO: Make the abilities weighted` comment in the code). The container's `cooldown_timer` export is currently unused by the scene.
- **`enemy_ability.gd`** (`class_name EnemyAbility`) — base class with `cooldown_timer`, `animation_name`, and an `execute(enemy, player)` stub.
- **`melee_attack.gd`** (`class_name MeleeAttack` extends `EnemyAbility`) — instantiates an exported melee visual `PackedScene`, positions it at `attack_offset_distance` in front of the enemy toward the player (flattened to the horizontal plane), calls `look_at`, and adds it to the current scene. The `damage` export exists but no damage is actually applied yet — the visual is just spawned.

### Interaction system

Two cooperating `Area3D` components:

- **`interact_component.gd`** (`class_name InteractComponent`) — attached to *interactables* (e.g. the Shopkeeper's `InteractComponent` node). On `interact()` it simply forwards to `parent.on_interact()`. It's a `SphereShape3D` (radius 1.5) in `interact_component.tscn`, with the connection signals wired in `Shopkeeper.tscn` (`area_entered` → `_on_area_entered`, `area_exited` → `_on_area_exited`).
- **`player_interact_component.gd`** (`class_name PlayerInteractComponent`) — attached to the *player*. Tracks the currently overlapping `InteractComponent` (via `_on_area_entered` / `_on_area_exited`), shows/hides the interact icon through `GameUI` (`hide_all()` clears everything when the target leaves), and its `interact()` calls the tracked interactable's `interact()` and clears the tracking.

The only current interactable is the **Shopkeeper** (`shopkeeper.gd`): `on_interact()` plays the taunt animation (`skeleton-skeleton|taunt`) on its model's `AnimationPlayer` **and shows a dialogue box** with one of its random placeholder lines ("I am Mr. Bones, i will eat your bones!", the bread-bank speech, "It's dangerous to go alone!", etc.).

### Game UI (`Scripts/UI/game_ui.gd`)

`class_name GameUI`, a full-rect `Control` with:

- **`InteractIcon`** (MarginContainer → CenterContainer → TextureRect showing `Assets/2D/UI/InteractButton.png`) — `show_interact_icon()` / `hide_interact_icon()`.
- **`DialogueBox`** (VBoxContainer → HBoxContainer → RichTextLabel) — `show_dialogue_box()` / `hide_dialogue_box()`, and `dialogue_label_text(text)` which types the text out word/character-by-character via a tween (`duration_per_character`, default 0.03 s per character).

Both are hidden by default on `_ready`.

### Debug UI / on-screen console (autoload)

`debug_ui.gd` (`extends CanvasLayer`) implements a lightweight on-screen log:

- `DebugUI.print(text)` queues messages with a per-line expiry (`log_duration`, default 5 s), caps the queue at 30 lines, rebuilds a `RichTextLabel`, and starts a cleanup loop that awaits `create_timer()` until messages expire.
- The `toggle_console` action (`` ` `` key) toggles the whole `CanvasLayer`'s visibility.
- Systems log to it: enemy initialization, state-machine setup, state transitions, ability loading/execution.
- Source comment notes this script came from an AI tool (Gemini) and is not part of the game itself.

### Run & room generation

The newest system (added in the "Add procedural room generation flow" commit) is a branching *run* structure spawned from the hub:

**`run_manager.gd`** (`RunManager`, autoload, extends `Node`) is the single source of run state:

- `RoomType` enum: `COMBAT, TREASURE, ELITE, SHOP, BOSS` (`SHOP` is defined but no shop rooms exist yet).
- `@export room_pool: Array[RoomData]` and `@export max_depth: int = 10`. **Note:** nothing currently assigns `room_pool` — the pool is expected to be filled in from an editor/producer scene, but right now the only entry point is the hub door's hardcoded `starting_room_data`.
- `start_new_run()` resets `current_depth` to 1 and loads a random combat room (not called anywhere yet).
- `get_next_choices(count = 2)` returns the rooms offered as the next two doors. If the next depth would reach `max_depth`, it returns a single random boss room. Otherwise it rolls a weighted room type — always combat before depth 3, then 50 % combat / 25 % treasure / 25 % elite — and picks unique rooms of that type from the pool.
- `load_room(data)` sets `current_room` and calls `get_tree().change_scene_to_packed(data.room_scene)`.

**`room_data.gd`** (`class_name RoomData`, `extends Resource`) — the data container: `room_name`, `room_type`, `room_scene` (PackedScene), `reward_icon` (Texture2D). Room resources live in `Resources/Rooms/`:

| Resource | Type | Scene | Reward icon |
| --- | --- | --- | --- |
| `Combat/01Combat.tres` | Combat (default) | `Combat/01_combat_room.tscn` | `ImScaredOfTheDark.jpg` |
| `Combat/02Combat.tres` | Combat (default) | `Combat/02_combat_room.tscn` | `ImScaredOfTheDark.jpg` |
| `Combat/03Combat.tres` | Combat (default) | `Combat/03_combat_room.tscn` | `ImScaredOfTheDark.jpg` |
| `Elite/01Elite.tres` | Elite | `Elite/01_elite_room.tscn` | `MindBogglingEffects.png` |
| `Treasure/01Treasure.tres` | Treasure | `Treasure/01_treasure_room.tscn` | `SkeletonSmokin.jpg` |
| `Boss/01Boss.tres` | Boss | `Boss/01_boss_room.tscn` | `SkeletonSmokin.jpg` |

**`base_room.gd`** (`class_name BaseRoom`, the script on every room scene's root) — on `_ready` it collects the `Marker3D` children of `DoorSpawnMarkers` into `door_spawners`, counts nodes in the **`enemy`** group as `enemies_remaining`, and if there are none left calls `on_room_cleared()` immediately. A room's `on_enemy_killed()` is meant to be called by combat code as enemies die; when `enemies_remaining` hits zero, `on_room_cleared()` picks two choices from `RunManager.get_next_choices(2)` and spawns a `Door3D` on each available door-spawn marker, showing the room's reward icon above the door.

**`door_3d.gd`** (`class_name Door3D`, `extends Area3D`) — a stationary door (capsule collision, box mesh with the "Horse" material, `Sprite3D` above it). `setup_door(data)` activates the door and displays `data.reward_icon`. When the **player** enters the body, it increments `RunManager.current_depth`, then calls `RunManager.load_room(target_room_data)`. The hub instance uses the `is_hub_door` + `starting_room_data` path instead.

**Room scenes** (`Scenes/Levels/Rooms/`) all currently share the same layout as `base_room.tscn`: a 10×10 `CSGBox3D` floor (each variant swaps the prototype material — red for combat/boss, dark for `02Combat`, orange for elite, purple for treasure) plus two `DoorSpawnMarkers` (`DoorSpawn1` / `DoorSpawn2`).

> **Under construction:** the rooms are geometry-only right now. They contain no enemies and — in the current working state — no longer instantiate the player (the old `base_room.gd` spawned a player scene; that was removed in the uncommitted changes), so walking through a hub door currently switches to an empty room. Enemy placement, the `room_pool` wiring, `start_new_run()` invocation, `on_enemy_killed()` hookup, and actual room rewards/loot are the obvious next steps.

### GameManager

`Scenes/Managers/game_manager.tscn` is an **empty placeholder** (`Node3D` with no script, no scene instancing, no autoload registration). Nothing references it yet.

---

## Assets

- **Player:** `Assets/Skeleton/` — `skeleton.blend` model with `GameBoyColor` and `Variant2` texture variants.
- **NPC:** `Assets/Skeleton2/` — `skeleton.fbx` (shopkeeper) plus `Textures/`.
- **Enemy:** `Assets/Slime/` — `Slime_fbx.fbx` plus textures.
- **Prototype placeholders:** `Assets/Prototype/kenney_prototype-textures/` (Kenney CC0 texture pack: Dark/Green/Light/Orange/Purple/Red), used by `Assets/Materials/PrototypeDark.tres`, `PrototypeGreen.tres`, `PrototypeLight.tres`, `PrototypeOrange.tres`, `PrototypePurple.tres`, `PrototypeRed.tres`.
- **Easter eggs:** `Assets/Easter eggs/` — `Horse.tres` material (used on a hub cube and on the Door3D mesh), `man.png`, `MindBogglingEffects.png`, `ImScaredOfTheDark.jpg`, `SkeletonSmokin.jpg` (the last three double as door reward icons).
- **UI:** `Assets/2D/UI/InteractButton.png` and `Assets/2D/UI/dialogue_box_style.tres`.
- `Assets/PSX cans/` — unused art drop.

---

## Current status & known notes

**Implemented:**
- 3D player controller (WASD movement, gravity, dash state) with skeleton model, collision, and model rotation toward movement
- Player state machine (Idle / Move / Dash)
- Isometric **PhantomCamera3D** follow camera on the player (with `PhantomCameraHost`)
- Slime enemy with wandering AI, chase ("follow"), and attack states driven by an animation-based ability system
- Melee ability that spawns a visual at the enemy → player position
- Player ↔ interactable detection with an on-screen interact prompt
- Shopkeeper NPC that reacts to interaction: taunt animation **plus a typewriter dialogue box** with random placeholder lines
- Debug on-screen console log as an autoload
- Hub and devroom levels, physics layer naming, input map
- **Procedural run flow (prototype):** `RunManager` autoload, `RoomData` resources, room scenes, and `Door3D` doors — a hub door starts a run; clearing a room spawns two doors to the next (weighted) rooms; the final depth forces a boss room

**Placeholder / unfinished (as noted in code):**
- Rooms are geometry-only: no enemies placed yet, so doors spawn immediately; `on_enemy_killed()` has no callers
- Rooms don't spawn the player: instantiating the player inside rooms was removed in the uncommitted working-tree changes to `base_room.gd` (see git status), so entering a room currently loads an empty floor
- `RunManager.room_pool` is never populated and `start_new_run()` is never called; the only entry point is the hub door's hardcoded `01Combat.tres`
- `RoomType.SHOP` is defined but there are no shop rooms/resources
- Enemy abilities are picked at random — no weighting yet (`ability_container.gd` TODO)
- `damage` on `MeleeAttack` does nothing — no health/damage system exists
- `GameManager` scene is an empty stub; `Scenes/Utility/StateMachines/`, `Scripts/Levels/`, and `state/` are empty
- No save/load, no numbers-go-up/incremental gameplay
- `state.gd` and `player_state.gd` still duplicate the same base-state concept
- Player dash values (speed 30, duration 2 s) are placeholder-tuned, and `player_script.gd`'s `speed` default (15) is only used if the scene doesn't override it

## Development notes

- Git: currently on the **`ProceduralGeneration`** branch (at commit `898ed41 Add procedural room generation flow`); other branches are `main` and `player_movement` (all mirrored on `origin`).
- The working tree has **uncommitted changes**: room scene/material tweaks, `base_room.gd` reworked to collect markers instead of instantiating the player, plus new untracked `Resources/Rooms/Boss/` and `Scenes/Levels/Rooms/base_room.tscn`.
- Recent history highlights: `898ed41` added the procedural room/run flow; `33d3bd1` added shopkeeper dialogue; `536b8fc` fixed player interact input; the player controller and state machines were originally imported/adapted from a previous project ("TOTE") (`4e4c2ef`, `ef77dff`).
- The Kanban board (`kanban_tasks_data.kanban`) is currently empty.