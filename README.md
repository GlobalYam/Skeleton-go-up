# NumbersGoUp

**Game Project 3** — a 3D Godot prototype currently focused on player movement, basic enemy AI combat, and NPC interaction. Built as a small arena "devroom/hub" sandbox; the numbers-go-up gameplay itself is not implemented yet.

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
| `phantom_camera` | Camera system (addon enabled; the player scene currently uses a plain `Camera3D`, so no PhantomCamera nodes are in use yet) |
| `project-time-tracker` | Development time tracking (`project_time_tracker.json`) |
| `script-ide` | Script editor enhancements |

### Autoloads (registered in `project.godot`)

| Autoload | Source | Role |
| --- | --- | --- |
| `PhantomCameraManager` | PhantomCamera addon | Camera manager singleton (unused so far) |
| `DebugUI` | `Scenes/Utility/debug_ui.tscn` | On-screen debug log (see [Debug UI](#debug-ui-autoload)) |

---

## Project structure

```
Assets/                Art assets: player/enemy models, prototype textures, materials, UI icons
Scenes/
  Characters/
    Player/skellington.tscn    The player character
    Enemies/Slime.tscn         Slime enemy (FBX model + AI)
    NPC/Shopkeeper.tscn        Interactable shop NPC
  Components/                  Reusable interact components (Area3D-based)
  Levels/
    hub.tscn                   Main scene (arena with walls, ground, player, shopkeeper)
    devroom.tscn               Dev/test room (floor, player, slime)
  Managers/game_manager.tscn   Empty placeholder Node3D — not yet wired into any scene
  UI/game_ui.tscn              Player HUD (interact prompt)
  Utility/debug_ui.tscn        DebugUI autoload scene
Scripts/
  Characters/
    Player/                    Player controller + player state machine
    Enemies/                   Enemy base, AI state machine, ability system
    NPC/shopkeeper.gd          Shopkeeper interaction handler
  Components/                  InteractComponent / PlayerInteractComponent
  UI/game_ui.gd                GameUI HUD logic
  Utility/                     Generic State base + DebugUI
state/                         Empty directory (unused)
```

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

---

## How the systems work

### Main scene & scene flow

The **main scene** is `Scenes/Levels/hub.tscn` (project `run/main_scene="uid://ccdk0l6vho3e5"`). It is a prototype arena: a large hexagon ground, several cube walls, a couple of platform cubes (one uses the "Horse" easter-egg material), the player (`Skellington`) and the `Shopkeeper` NPC.

`Scenes/Levels/devroom.tscn` is a separate sandbox — flat floor, the player, and one `Slime` enemy — useful for testing combat in isolation.

### Player (`Scripts/Characters/Player/`)

**`player_script.gd`** (`class_name Player`, `extends CharacterBody3D`) is the player body:

- `@export var speed` determines move speed (default 100 in code, set to **25** in `skellington.tscn`; the dash state overrides it).
- `get_input()` samples `Input.get_vector("move_left", "move_right", "move_forward", "move_backward")`, converts it to world space via the body's basis, and sets horizontal velocity directly. With no input it lerps velocity back to zero with `move_toward`.
- `_physics_process` applies gravity when airborne (using `get_gravity()`) and calls `move_and_slide()`.
- `_unhandled_input` triggers `%PlayerInteractComponent.interact()` when the `interact` action (`E`) is pressed.
- The file still contains a large commented-out block of the default Godot character script — dead code.
- The player node is in the **`player` group**, which enemies look up via `get_tree().get_first_node_in_group("player")`.

The player scene (`skellington.tscn`) hierarchy:
```
Skellington (CharacterBody3D, Player script, group "player")
├── Camera3D
├── skeleton (skeleton.blend model, editable)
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
4. Handles transitions: states emit `player_state_transitioned(self, "statename")`; the machine validates the state comes from the current state, calls `exit()` on the old state, `enter()` on the new one, and logs the change to `DebugUI` (note: the log message text still says *"Current Enemy State"* even for player transitions — copy-paste leftover).

**`player_state.gd`** (`class_name PlayerState`, `extends Node`) is the abstract base for player states (signals `player_state_transitioned`; no-op `enter/exit/update/physics_update`).

States:

- **`PlayerIdle`** — sets velocity to zero on entry, polls input every frame; transitions to `playermove` when velocity becomes non-zero.
- **`PlayerMove`** — drives the player via `player.get_input()`; transitions to `playeridle` when velocity is zero, or `playerdash` when `dash` (`Shift`) is pressed.
- **`PlayerDash`** — on entry stores the normal speed and sets `speed = dash_speed` (8000, exported). Sample input on the first frame, then decays a `dash_time` counter (`dash_time -= 10 * delta`). When the timer expires it restores the normal speed and transitions to `playermove` or `playeridle`. (Pure placeholder tuning — values are not "game-balanced".)

### Enemy AI (`Scripts/Characters/Enemies/`)

**`enemy_base.gd`** (`class_name Enemy`, `extends CharacterBody3D`) is the enemy root: calls `move_and_slide()` every physics frame and logs to `DebugUI` on `_ready`. The Slime scene also brings a concave triangle-mesh collision shape generated from the FBX.

**`enemy_state_machine.gd`** is a generic `Node` with one important job beyond the player machine: it **auto-wires dependencies**. On `_ready` it:

1. Locates the enemy's `AnimationPlayer`, trying in order: `Model/Slime_fbx/AnimationPlayer` → root `AnimationPlayer` → `Model/AnimationPlayer`.
2. Locates the enemy's `AbilityContainer`.
3. Registers `State` children and connects their `state_transitioned` signal.
4. Calls `set_references(enemy, anim_player, ability_container)` on every state that implements it.

**`state.gd`** (`class_name State`) is the *generic* enemy-state base, separate from `PlayerState` (a small duplication — both define the same signal/enter/exit/update/physics_update shape, and the enemy states also use a `set_references()` convention that `State` does not declare).

Enemy states (Slime):

- **`EnemyIdle`** — wander behaviour: picks a random direction and wander/idle timers. Plays `idle`/`walk`/`wander` animations depending on speed. Every frame it measures the horizontal distance to the player (from the `player` group) and transitions to **`follow`** when the player is within `detect_range` (default 10).
- **`EnemyFollow`** — chases the player's horizontal position while outside `min_attack_range` (default 2), accelerating with `move_toward`. Transitions to **`idle`** if the player is lost or farther than `max_follow_range` (default 15), and to **`attack`** when close enough.
- **`EnemyAttack`** — stops the enemy, pulls a random ability from the `AbilityContainer`, plays the ability's animation, and waits for `animation_finished` before calling `ability.execute(enemy, player)`. After the ability's `cooldown_timer` amount of `attack_timer` time it returns to `follow`. It handles fallback cases (no ability / no player / no animation) with a short 0.5 s timer, and carefully disconnects the `animation_finished` signal on `exit()` to avoid leaks.

### Ability system

Designed as a data-driven "attack toolbox" for enemies:

- **`ability_container.gd`** (`class_name AbilityContainer`) — scans children for `EnemyAbility` nodes and indexes them by lowercased name. `get_ability()` returns a **random** ability (there is a `#TODO: Make the abilities weighted` comment in the code). The container's `cooldown_timer` export is currently unused by the scene.
- **`enemy_ability.gd`** (`class_name EnemyAbility`) — base class with `cooldown_timer`, `animation_name`, and an `execute(enemy, player)` stub.
- **`melee_attack.gd`** (`class_name MeleeAttack` extends `EnemyAbility`) — instantiates an exported melee visual `PackedScene`, positions it at `attack_offset_distance` in front of the enemy toward the player (flattened to the horizontal plane), calls `look_at`, and adds it to the current scene. The `damage` export exists but no damage is actually applied yet — the visual is just spawned.

### Interaction system

Two cooperating `Area3D` components:

- **`interact_component.gd`** (`class_name InteractComponent`) — attached to *interactables* (e.g. the Shopkeeper's `InteractComponent` node). On `interact()` it simply forwards to `parent.on_interact()`. It's a `SphereShape3D` (radius 1.5) in `interact_component.tscn`, with the connection signals wired in `Shopkeeper.tscn` (`area_entered` → `_on_area_entered`, `area_exited` → `_on_area_exited`).
- **`player_interact_component.gd`** (`class_name PlayerInteractComponent`) — attached to the *player*. Tracks the currently overlapping `InteractComponent` (via `_on_area_entered` / `_on_area_exited`), shows/hides the interact icon through `GameUI`, and its `interact()` calls the tracked interactable's `interact()`.

The only current interactable is the **Shopkeeper** (`shopkeeper.gd`): `on_interact()` plays the taunt animation (`skeleton-skeleton|taunt`) on its model's `AnimationPlayer` and prints to the console (placeholder behaviour).

### Game UI (`Scripts/UI/game_ui.gd`)

`class_name GameUI`, a full-rect `Control` with an `InteractIcon` (MarginContainer → CenterContainer → TextureRect showing `Assets/2D/UI/InteractButton.png`). Provides `show_interact_icon()` / `hide_interact_icon()`. Hidden by default on `_ready`.

### Debug UI / on-screen console (autoload)

`debug_ui.gd` (`extends CanvasLayer`) implements a lightweight on-screen log:

- `DebugUI.print(text)` queues messages with a per-line expiry (`log_duration`, default 5 s), caps the queue at 30 lines, rebuilds a `RichTextLabel`, and starts a cleanup loop that awaits `create_timer()` until messages expire.
- The `toggle_console` action (`` ` `` key) toggles the whole `CanvasLayer`'s visibility.
- Systems log to it: enemy initialization, state-machine setup, state transitions, ability loading/execution.
- Source comment notes this script came from an AI tool (Gemini) and is not part of the game itself.

### GameManager

`Scenes/Managers/game_manager.tscn` is an **empty placeholder** (`Node3D` with no script, no scene instancing, no autoload registration). Nothing references it yet.

---

## Assets

- **Player:** `Assets/Skeleton/` — `skeleton.blend` model with `GameBoyColor` and `Variant2` texture variants.
- **NPC:** `Assets/Skeleton2/` — `skeleton.fbx` (shopkeeper) plus `Textures/`.
- **Enemy:** `Assets/Slime/` — `Slime_fbx.fbx` plus textures.
- **Prototype placeholders:** `Assets/Prototype/kenney_prototype-textures/` (Kenney CC0 texture pack: Dark/Green/Light/Orange/Purple/Red), used by `Assets/Materials/PrototypeDark.tres`, `PrototypePurple.tres`, `PrototypeRed.tres`.
- **Easter eggs:** `Assets/Easter eggs/` — `Horse.tres` material (used on a cube in the hub), `man.png`, `MindBogglingEffects.png`.
- **UI:** `Assets/2D/UI/InteractButton.png`.
- `Assets/PSX cans/` — unused art drop.

---

## Current status & known notes

**Implemented:**
- 3D player controller (WASD movement, gravity, dash state) with skeleton model and collision
- Player state machine (Idle / Move / Dash)
- Slime enemy with wandering AI, chase ("follow"), and attack states driven by an animation-based ability system
- Melee ability that spawns a visual at the enemy → player position
- Player ↔ interactable detection with an on-screen interact prompt
- Shopkeeper NPC that reacts to interaction (taunt animation)
- Debug on-screen console log as an autoload
- Hub and devroom levels, physics layer naming, input map

**Placeholder / unfinished (as noted in code):**
- Enemy abilities are picked at random — no weighting yet (`ability_container.gd` TODO)
- `damage` on `MeleeAttack` does nothing — no health/damage system exists
- `GameManager` scene is an empty stub
- `PhantomCamera` addon is enabled but unused (player uses a plain `Camera3D`)
- No save/load, no numbers-go-up/incremental gameplay
- Player state machine debug text still says "Current Enemy State"
- The player script contains commented-out legacy code; `state.gd` and `player_state.gd` duplicate the same base-state concept
- `player_script.gd` `speed` default (100) differs from the scene override (25), and dash values are placeholder-tuned

## Development notes

- Git: single `main` branch; remote `origin/player_movement` also exists.
- Recent history shows the player controller and state machines were imported/adapted from a previous project ("TOTE") (`4e4c2ef Imported state machine from TOTE`, `ef77dff More imports from TOTE`).
- The Kanban board (`kanban_tasks_data.kanban`) is currently empty.