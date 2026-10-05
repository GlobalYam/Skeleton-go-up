# Architecture

Everything about which scenes exist, how they hang together, and what owns what.
Run *generation* — `RunManager`, `RoomData`, `BaseRoom`, `Door3D` — has its own
document: [Run generation](run-generation.md).

---

## Autoloads

Registered in `project.godot` under `[autoload]`.

| Autoload | Source | Kind | Role |
| --- | --- | --- | --- |
| `PhantomCameraManager` | `addons/phantom_camera` | script | Camera manager singleton |
| `DebugUI` | `Scenes/Utility/debug_ui.tscn` | scene | On-screen debug log, toggled with `` ` `` — see [UI → Debug console](ui.md#debug-console) |
| `RunManager` | `Scenes/Managers/run_manager.tscn` | scene | Run depth, room pool, room selection; emits `room_change_requested` |
| `SaveManager` | `Scripts/Managers/save_manager.gd` | script | Reads/writes `SaveGame` to `user://` |
| `SettingsManager` | `Scripts/Managers/settings_manager.gd` | script | `ConfigFile` at `user://settings.cfg` — **entirely inert** |

Autoloads load before the main scene, which is why one dependency cycle between
them and the scene tree can take down the whole game. See
[Conventions → Scene dependency cycles](conventions.md#never-create-a-scene-dependency-cycle).

Two things about autoload naming bite repeatedly:

- **`DebugUI` and `RunManager` are autoload node names, not `class_name`
  classes.** They resolve as global identifiers at runtime and nothing else.
- **Script autoloads have no backing scene.** `SaveManager` and
  `SettingsManager` point straight at a `.gd` that `extends Node`; that is valid
  and requires nothing else. Note `RunManager`'s scene root is a `Node3D` while
  its script is `extends Node` — harmless, since it holds no 3D state.

---

## Scene flow

```
Boot
 └─ MainMenu  (main scene)                    ── Play Game ──┐
      │ 3D skeleton spins in a SubViewport                  │
      │ Settings = no-op stub                               ▼
      └──────────────────────────────────────────► GameManager (world root)
                                                        ├─ WorldEnvironment (black sky + glow)
                                                        ├─ DirectionalLight3D
                                                        ├─ LevelContainer
                                                        │    └─ Hub  (hand-placed, not a BaseRoom)
                                                        │         ├─ Environment/Ground, Cube, Walls
                                                        │         ├─ Environment/Door3D  (is_hub_door)
                                                        │         ├─ Shopkeeper → InteractComponent
                                                        │         └─ SpawnPoint
                                                        └─ Player (skellington)
                                                             ├─ PhantomCamera3D / Camera3D
                                                             ├─ skeleton
                                                             ├─ CollisionShape3D
                                                             ├─ PlayerStateMachine
                                                             │    ├─ PlayerIdle
                                                             │    ├─ PlayerMove
                                                             │    └─ PlayerDash
                                                             ├─ GameUI
                                                             │    └─ PauseMenu
                                                             ├─ PlayerInteractComponent  (%PlayerInteractComponent)
                                                             ├─ InventoryManager
                                                             ├─ WeaponComponent           → player_weapon
                                                             └─ HealthComponent

In-run:  Esc ─► PauseMenu ─► Quit ─► save_game(1) ─► change_scene_to_file(main_menu) ─► Boot
         hub door ─► RunManager.start_new_run() ─► request_room_change ─► GameManager swaps LevelContainer
         in a room: BaseRoom counts its Enemy children ─► 0 ─► two Door3D spawn
```

The **main scene** is `Scenes/UI/main_menu.tscn` (`run/main_scene="uid://qhl1dfc2uht3"`).
`game_manager.tscn` is *not* the main scene — it is what the menu swaps into on
**Play Game**.

Only two things replace the whole SceneTree:

| From | To | Call |
| --- | --- | --- |
| `MainMenu` | `game_manager.tscn` | `get_tree().change_scene_to_packed(game)` — `game` is an `@export var game: PackedScene` |
| `PauseMenu` | `main_menu.tscn` | `get_tree().change_scene_to_file(MAIN_MENU_SCENE)` — loaded **by path**, see [Conventions → Scene dependency cycles](conventions.md#never-create-a-scene-dependency-cycle) |

Everything else — hub to combat to elite and onward — happens *inside* the
`GameManager` world by swapping children of `LevelContainer`. The SceneTree root is
never replaced, and the `Player` node is never re-instantiated.

---

## GameManager — the playable world root

`Scenes/Managers/game_manager.tscn`, scripted by
`Scripts/Managers/game_manager.gd` (`extends Node3D`, no `class_name`, root node
in the `game_manager` group).

```gdscript
@onready var level_container: Node3D = $LevelContainer
@onready var player: Player = $Player

@export var game_data: GameData          # -> Resources/game_data.tres, never read
var accumulated_play_time: float = 0.0
var enemies_killed_amount: int = 0
var enemies_killed_dict: Dictionary = {}
```

`_ready()` connects `RunManager.room_change_requested` to
`_on_room_change_requested(data)`, which:

1. `queue_free()`s every child of `LevelContainer` — the hub, or the previous room.
2. Instantiates `data.room_scene` and adds it under `LevelContainer`.
3. If the new room has a child named **`SpawnPoint`**, copies that marker's
   `global_position` **and** `global_rotation` onto the player. Otherwise the player
   is placed at `Vector3.ZERO`.

> Step 3 is a **name-sensitive lookup**, and three of the ten rooms use the wrong
> name. `04`, `05` and `06_combat_room` name their marker `SpawnPosition`, so
> entering them dumps the player at the world origin. **Verified** for all ten
> pool entries — see
> [Run generation → Spawn markers](run-generation.md#spawn-markers-and-the-origin-trap).

The scene provides the `WorldEnvironment` (black sky plus glow), a
`DirectionalLight3D` with shadows, and starts with `Hub` already instanced under
`LevelContainer`.

Four things to know:

- **The hub is placed by hand**, not by `GameManager` — `_ready()` only listens for
  `room_change_requested`. To change the starting room, edit `LevelContainer` in
  the scene file.
- **`queue_free()` is deferred, `add_child()` is immediate.** For one frame both
  the outgoing and the incoming room are under `LevelContainer`. If two room
  changes are requested in the same frame, the room added by the first is freed
  before it is ever drawn — which is exactly what
  [P48](known-problems.md#p48--run-depth-increments-twice-per-room-entry) looks like
  from the inside.
- **The `player` reference is a hard node path**, `$Player`. The player is a
  direct child of `GameManager`, which is why it survives every room swap.
- **`_process` runs even while the tree is paused** (it is not `PROCESS_MODE_DISABLED`),
  so `accumulated_play_time` counts time spent sitting in the pause menu.

### `GameManager` as the save bridge target

```gdscript
func populate_save_data(data: GameData) -> void:
    data.play_time = accumulated_play_time
    data.enemies_killed_amount = enemies_killed_amount
    data.enemies_killed_dict = enemies_killed_dict.duplicate()

func load_from_save_data(data: GameData) -> void:
    accumulated_play_time = data.play_time
    enemies_killed_amount = data.enemies_killed_amount
    enemies_killed_dict = data.enemies_killed_dict.duplicate()
```

Both work. The bridge methods write into the `GameData` **parameter** they are
handed — a fresh `GameData.new()` on the save snapshot — and read from the node's
plain vars. The exported `.tres` is loaded from disk and then ignored. See
[P46](known-problems.md#p46--gamemanagergame_data-is-an-unused-export).

`enemies_killed()` increments the counter and has no callers;
`enemies_killed_dict` has no producer at all.

---

## Player composition

Full detail in [Player](player.md), but the ownership is worth stating here:

```
GameManager owns Player
Player owns PlayerStats (an @exported Resource)
Player owns InventoryManager
Player owns WeaponComponent and HealthComponent
```

`Player` is deliberately **thin** — it holds no stat fields of its own. Every
stat lives on `PlayerStats`, and every read goes through a computed `total_*`
getter. Do not cache a stat on the player node.

---

## The hub

`Scenes/Levels/hub.tscn` is the prototype arena:

- A hexagonal `Ground` (`CylinderMesh`, 6 radial segments, scaled 60×60) with a
  convex collision hull.
- A `Cube` platform and six `Wall` static bodies, plus one extra `StaticBody3D`.
- Its own `WorldEnvironment` and **two** `DirectionalLight3D`s.
- The **`Door3D` hub door** (`is_hub_door = true`,
  `starting_room_data = Resources/Rooms/Combat/01Combat.tres`), placed by hand
  under `Environment/` at `z ≈ -13.7`.
- The `Shopkeeper`, with its `InteractComponent`.
- A `SpawnPoint`.

**The hub is not a `BaseRoom`.** Verified: `hub.tscn` has no `base_room.gd`
script, so it has no `DoorSpawnMarkers`, no enemy counting and no
`on_room_cleared()`. It is placed statically and its single door is authored by
hand.

That matters because `GameManager` casts the instantiated scene:

```gdscript
var new_level = data.room_scene.instantiate() as BaseRoom
level_container.add_child(new_level)
```

If anything ever requested the hub through the generator, that cast would yield
`null` and `add_child(null)` would throw. Nothing does — the generator cannot
roll `RoomType.HUB` — but the `Hub.tres` entry sitting in `room_pool` makes this
a trap rather than a non-issue. See
[P47](known-problems.md#p47--room-generation-cannot-reach-the-hub-and-the-generator-has-dead-members).

The `Slime` that used to stand here was removed in `01bbb2b`. The player is
**not** part of the hub — it is owned by `GameManager`.

`Scenes/Levels/hub_01.tscn` is an **older, unreferenced** hub layout: real
geometry (`hub_walls.blend`, `ring_display_box`, `arch`, `training_dummy`) with a
`SpawnPoint`-less layout and no door. Nothing references it. It is the better
starting point if you want to replace the prototype arena.

---

## devroom

`Scenes/Levels/devroom.tscn` is a standalone sandbox: a `NavigationRegion3D` with
a baked `NavigationMesh` and the floor/wall geometry parented **inside** it, a box
obstacle, its own `Player` instance, and one `Slime`.

It is **referenced by nothing**; open it manually from the editor. It is now the
only place where both of the following hold:

- it is the **only** scene with a baked `NavigationRegion3D`, and
- it is the **only** scene that still contains an enemy.

So it is the only scene where enemy pathfinding can work at all, the only place
the `look_at` error can be observed, and the only place you can currently watch
`BaseRoom.on_enemy_killed()` fire.

Three things to know about it:

- The `Slime` is parented **under** the `NavigationRegion3D`, which is the
  backwards arrangement — regions normally contain source geometry, not agents.
  It is also why the agent's next path point coincides with its own position and
  the `look_at` guard is still needed even here.
- It contains **its own copy of the player scene**, so loading it alongside
  `game_manager.tscn` gives you two players sharing one `PlayerStats` resource —
  see [Save & stats → Shared resources](save-and-stats.md#playerstats-is-a-shared-resource).
- The `Slime` now carries a `HealthComponent` child, so a player attack in
  `devroom` will reduce its `current_health` — once the attack key works. See
  [Combat](combat.md).

---

## Scene inventory

Every scene in the project, and what references it.

| Scene | Referenced by | Notes |
| --- | --- | --- |
| `Scenes/UI/main_menu.tscn` | `run/main_scene`, `pause_menu.gd` (by path) | Main menu |
| `Scenes/UI/pause_menu.tscn` | `game_ui.tscn` | Lives under the player |
| `Scenes/UI/game_ui.tscn` | `skellington.tscn` | HUD + pause menu host |
| `Scenes/Managers/game_manager.tscn` | `main_menu.gd` (`@export game`) | World root |
| `Scenes/Managers/run_manager.tscn` | **autoload** | |
| `Scenes/Characters/Player/skellington.tscn` | `game_manager.tscn`, `devroom.tscn` | |
| `Scenes/Characters/NPC/Shopkeeper.tscn` | `hub.tscn`, `hub_01.tscn` | |
| `Scenes/Characters/Enemies/Slime.tscn` | `devroom.tscn` **only** | Grey box placeholder |
| `Scenes/Components/health_component.tscn` | **nothing** | The player and slime attach `health_component.gd` as a bare `Node` instead of instancing this |
| `Scenes/Components/weapon_component.tscn` | `skellington.tscn` | |
| `Scenes/Components/interact_component.tscn` | `Shopkeeper.tscn` | |
| `Scenes/Components/player_interact_component.tscn` | `skellington.tscn` | |
| `Scenes/Dynamics/Attack.tscn` | `weapon_component.gd` (`preload`) | Spawned at runtime |
| `Scenes/Items/Weapons/01_sword.tscn` | `sword.tres` (`model`) | Not spawned in game |
| `Scenes/Levels/hub.tscn` | `game_manager.tscn`, `Hub.tres` | The live hub |
| `Scenes/Levels/Rooms/base_room.tscn` | **nothing** | A template to duplicate, not a room |
| `Scenes/Levels/Rooms/Combat/01`–`03` | `run_manager.tscn` via `01`–`03Combat.tres` | |
| `Scenes/Levels/Rooms/Combat/04`–`06` | `run_manager.tscn` via `04`–`06Combat.tres` | Added in `934ba3d`; use `SpawnPosition` |
| `Scenes/Levels/Rooms/Treasure/01_treasure_room.tscn` | `01Treasure.tres` | |
| `Scenes/Levels/Rooms/Elite/01_elite_room.tscn` | `01Elite.tres` | |
| `Scenes/Levels/Rooms/Boss/01_boss_room.tscn` | `01Boss.tres` | Contains a red floor and two door markers |
| `Scenes/Levels/devroom.tscn` | **nothing** | Sandbox |
| `Scenes/Levels/hub_01.tscn` | **nothing** | Old hub layout |
| `Scenes/Levels/Rooms/Dungeon/dungeon.tscn` | **nothing** | Four instances of `Assets/3D/dungeon_door.tscn` and some CSG shapes. No script. |
| `Scenes/Characters/Enemies/Slime.tscn1858409884.tmp` | **nothing** | Committed editor scratch file — [P42](known-problems.md#p42--a-committed-editor-temp-file) |

Three of those — `health_component.tscn`, `base_room.tscn` and
`01_sword.tscn`'s lack of a spawn path — are worth calling out:

- **`health_component.tscn` is an orphan.** `skellington.tscn` and `Slime.tscn`
  both create a bare `Node` and attach `health_component.gd` to it directly,
  bypassing the scene. Instancing the scene instead would give you one place to
  change the component's defaults.
- **`base_room.tscn` is a template.** Duplicate it when adding a room. It is a
  10×10 `CSGBox3D` floor with `DoorSpawnMarkers` (two `Marker3D`) and a
  `SpawnPoint` at the origin.
- **`01_sword.tscn` is never instantiated.** It exists only as the `model` field
  on `sword.tres`. Nothing renders the sword in the world or in a hand.

---

## Script layout

```
Scripts/
├── Characters/
│   ├── Enemies/       enemy_base, enemy_state, enemy_state_machine,
│   │                  enemy_idle, enemy_combat, enemy_attack
│   ├── NPC/           shopkeeper
│   └── Player/        player_script, player_state, player_state_machine,
│                      player_idle, player_move, player_dash
├── Combat/            attack
├── Components/        health_component, weapon_component,
│                      interact_component, player_interact_component
├── Managers/          game_manager, inventory_manager, save_manager,
│                      settings_manager
├── Resources/         equipment_data, equipment_slot, game_data, item_data,
│                      player_stats, room_data, save_game
├── UI/                game_ui, main_menu, pause_menu
└── Utility/
    ├── Generation/    base_room, door_3d, run_manager
    ├── debug_ui
    └── state          ← orphaned, see P43
```

`Scripts/Combat/attack.gd` is the only script in its folder, and it is a good
candidate to move next to `weapon_component.gd` if the combat layer grows.

`Scripts/Utility/state.gd` (`class_name State`) is referenced by nothing. See
[P43](known-problems.md#p43--scriptsutilitystategd-is-orphaned).