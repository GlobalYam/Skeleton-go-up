# Architecture

## Autoloads

Registered in `project.godot` under `[autoload]`.

| Autoload | Source | Kind | Role |
| --- | --- | --- | --- |
| `PhantomCameraManager` | `addons/phantom_camera` | script | Camera manager singleton |
| `DebugUI` | `Scenes/Utility/debug_ui.tscn` | scene | On-screen debug log, toggled with `` ` `` — see [UI → Debug console](ui.md#debug-console) |
| `RunManager` | `Scenes/Managers/run_manager.tscn` | scene | Run depth, room selection; emits `room_change_requested` |
| `SaveManager` | `Scripts/Managers/save_manager.gd` | script | Reads/writes `SaveGame` to `user://` |
| `SettingsManager` | `Scripts/Managers/settings_manager.gd` | script | `ConfigFile` at `user://settings.cfg` — **entirely inert** |

Two things about autoload naming bite repeatedly:

- **`DebugUI` and `RunManager` are autoload node names, not `class_name`
  classes.** They resolve as global identifiers at runtime and nothing else.
- **Script autoloads have no backing scene.** `SaveManager` and
  `SettingsManager` point straight at a `.gd` that `extends Node`; that is valid
  and requires nothing else.

See [Conventions → Cross-references](conventions.md#cross-references-between-classes).

## Scene flow

```
Boot
 └─ MainMenu  (main scene)                    ── Play Game ──┐
      │ 3D skeleton spins in a SubViewport                  │
      │ Settings = no-op stub                               ▼
      └──────────────────────────────────────────► GameManager (world root)
                                                        ├─ LevelContainer ── Hub
                                                        │                    ├─ Door3D (is_hub_door)
                                                        │                    └─ Shopkeeper
                                                        └─ Player (skellington)
                                                             ├─ GameUI
                                                             │    └─ PauseMenu
                                                             ├─ PlayerInteractComponent
                                                             └─ InventoryManager

In-run:  Esc ─► PauseMenu ─► Quit ─► save_game(1) ─► change_scene_to_file(main_menu) ─► Boot
         entering a room ─► BaseRoom counts its Enemy children ─► 0 ─► two Door3D spawn
         (no room has an enemy, so every room clears on entry — see P19)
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
`GameManager` world by swapping children of `LevelContainer`. The SceneTree root
is never replaced.

## GameManager — the playable world root

`Scenes/Managers/game_manager.tscn`, scripted by
`Scripts/Managers/game_manager.gd` (`extends Node3D`, no `class_name`).

```gdscript
@onready var level_container: Node3D = $LevelContainer
@onready var player: Player = $Player
```

`_ready()` connects `RunManager.room_change_requested` to
`_on_room_change_requested(data)`, which:

1. `queue_free()`s every child of `LevelContainer` — the hub, or the previous room.
2. Instantiates `data.room_scene` as a `BaseRoom` and adds it under `LevelContainer`.
3. Copies the `SpawnPoint` marker's `global_position` **and** `global_rotation`
   onto the player, or places the player at `Vector3.ZERO` if the marker is
   missing.

The scene provides the `WorldEnvironment` (black sky plus glow), a
`DirectionalLight3D`, and starts with `Hub` already instanced under
`LevelContainer`.

`GameManager` also holds the run's persistent state and accumulates play time:

```gdscript
@export var game_data: GameData          # -> Resources/game_data.tres, UNUSED
var accumulated_play_time: float = 0.0
var enemies_killed_amount: int = 0
var enemies_killed_dict: Dictionary = {}

func _process(delta: float) -> void:
    accumulated_play_time += delta

func populate_save_data(data: GameData) -> void: ...
func load_from_save_data(data: GameData) -> void: ...
```

Four things to know:

- **The hub is placed by hand**, not by `GameManager` — `_ready()` only listens
  for `room_change_requested`. To change the starting room, edit `LevelContainer`
  in the scene file.
- **The two plain vars are the source of truth; the `game_data` export is not.**
  The bridge methods write into the `GameData` *parameter* they are handed — a
  fresh `GameData.new()` on the snapshot — and read from the node's vars. The
  exported `.tres` is loaded from disk and then ignored. See
  [P46](known-problems.md#p46--gamemanagergame_data-is-an-unused-export).
- **`queue_free()` is deferred, `add_child()` is immediate.** For one frame both
  rooms are under `LevelContainer`. Calling `remove_child()` before
  `queue_free()` would close the window.
- **`_process` runs even while the tree is paused**, unless the node opts out.
  `accumulated_play_time` therefore counts time spent in the pause menu.

## Run & room generation

The run runs *inside* the `GameManager` world. It does not replace the SceneTree
root, and it does not touch the player node.

### RunManager

`Scripts/Utility/Generation/run_manager.gd` (`extends Node`, no `class_name`; the
autoload node is `RunManager`) is the single source of run state.

| Member | Meaning |
| --- | --- |
| `signal room_change_requested(next_room_data: RoomData)` | The decoupled way to change rooms. `GameManager` listens and does the swap |
| `@export room_pool: Array[RoomData]` | Populated by hand in `run_manager.tscn` with seven room resources. A `#TODO` asks for filesystem scanning instead |
| `@export max_depth: int = 10` | Depth at which the run forces a boss room |
| `current_depth: int = 1` | Where the player is. `Door3D` increments it |
| `current_room: RoomData` | The room most recently requested |
| `is_run_active: bool = false` | Set `true` by `start_new_run()`, **never reset** |
| `previous_room: RoomData` | **Declared and never used** |

Methods:

- **`start_new_run()`** — resets `current_depth` to 1, sets `is_run_active`, and
  requests a **random combat room**. Called by the hub door.
- **`request_room_change(data)`** — stores `current_room` and emits
  `room_change_requested(data)`.
- **`get_next_choices(count = 2)`** — the rooms offered as the next two doors.
  If the next depth would reach `max_depth`, it returns a single random boss
  room. Otherwise it rolls a weighted type — always combat below depth 3, then
  50 % combat / 25 % treasure / 25 % elite — and picks unique rooms of that type
  (up to 20 attempts to fill `count`).

Depth progression:

| Depth | Choices offered |
| --- | --- |
| 1, 2 | Combat only |
| 3–8 | 50/25/25 combat / treasure / elite |
| 9 | `[01Boss]` |
| 10 | `[01Boss]` |
| 11, 12, … | `[01Boss]` — **forever** |

**There is no win condition.** The `next_depth >= max_depth` branch has no "you
beat the run" case, so clearing the boss room simply offers another boss room.
Nothing in the project can ever increment `GameData.runs_beaten`, and there is no
escape screen. See
[P20](known-problems.md#p20--there-is-no-win-condition-the-boss-room-repeats-forever).

Two generator gaps: **`RoomType.HUB` (5) is in `room_pool` but unreachable** —
neither `start_new_run()` nor `_roll_weighted_type()` can return it, and
`get_next_choices()` can return fewer rooms than `count` without failing, leaving
spawn markers empty. See
[P47](known-problems.md#p47--room-generation-cannot-reach-the-hub-and-the-generator-has-dead-members).

### RoomData

`Scripts/Resources/room_data.gd` (`class_name RoomData`, `extends Resource`) is
the data container, and the single source of truth for the `RoomType` enum:

```gdscript
enum RoomType { COMBAT, TREASURE, ELITE, SHOP, BOSS, HUB}

@export var room_name: String
@export var room_type: RoomType
@export var room_scene: PackedScene
@export var reward_icon: Texture2D
```

Room resources live in `Resources/Rooms/`:

| Resource | `room_type` | Scene | Reward icon |
| --- | --- | --- | --- |
| `Combat/01Combat.tres` | `0` (Combat — **default, unset**) | `Combat/01_combat_room.tscn` | `ImScaredOfTheDark.jpg` |
| `Combat/02Combat.tres` | `0` (Combat — **default, unset**) | `Combat/02_combat_room.tscn` | `ImScaredOfTheDark.jpg` |
| `Combat/03Combat.tres` | `0` (Combat — **default, unset**) | `Combat/03_combat_room.tscn` | `ImScaredOfTheDark.jpg` |
| `Treasure/01Treasure.tres` | `1` (Treasure) | `Treasure/01_treasure_room.tscn` | `SkeletonSmokin.jpg` |
| `Elite/01Elite.tres` | `2` (Elite) | `Elite/01_elite_room.tscn` | `MindBogglingEffects.png` |
| `Boss/01Boss.tres` | `4` (Boss) | `Boss/01_boss_room.tscn` | `SkeletonSmokin.jpg` |
| `Hub/Hub.tres` | `5` (Hub) | `Scenes/Levels/hub.tscn` | *none set* |

`Hub.tres` was added in `5659325` and points at the **hand-placed** hub arena, so
the hub now has a data representation as well as a scene instance. It is in the
pool but the generator cannot select it.

Three traps:

- **The three combat `.tres` files never set `room_type`** and rely on the enum
  defaulting to `COMBAT`. "Unset" and "combat" are therefore indistinguishable —
  a room with a typo in its type silently becomes a combat room instead of
  erroring.
- **`RoomType.SHOP` (3) has no rooms and is never rolled.** The `Shopkeeper` NPC is
  the seed of one, but there is no shop room scene.
- **`RoomData` was moved to `Scripts/Resources/`** from
  `Scripts/Utility/Generation/` so every serialisable resource sits together; the
  `.uid` was preserved, so no resource lost identity.

### BaseRoom

`Scripts/Utility/Generation/base_room.gd` (`class_name BaseRoom`, `extends Node`)
is on every room scene's root.

- `door_scene` is `preload()`ed from `door_3d.tscn`. A static preload is safe
  here — `Door3D` sits below `BaseRoom` and references nothing back up.
- On `_ready()` it collects the `Marker3D` children of `DoorSpawnMarkers` into
  `door_spawners`, then counts and connects its own enemies:

  ```gdscript
  var enemies = find_children("*", "Enemy", true, false)
  enemies_remaining = enemies.size()
  for enemy in enemies:
      if not enemy.killed.is_connected(on_enemy_killed):
          enemy.killed.connect(on_enemy_killed)

  if enemies_remaining <= 0:
      on_room_cleared()
  DebugUI.print(name)
  ```

  `find_children` scopes the query to **this room**, so a room no longer inherits
  the outgoing room's enemy count during the frame it is freed. Note it matches
  by **`Enemy` class**, not by the `enemy` group — the group on `Slime.tscn` is
  now vestigial.
- `on_enemy_killed()` decrements the count and clears the room at zero. It now
  **has a caller**: the connect above.
- **`on_room_cleared()`** asks `RunManager.get_next_choices(2)` and instantiates a
  `Door3D` on each available spawn marker, calling `setup_door(choice)`. If fewer
  choices come back than markers exist — as with a forced boss room — the extra
  markers stay empty.
- There is no teardown logic, so a room being `queue_free()`d can still spawn
  doors or trigger them during the frame it dies.
- `#FIXME: Fix icon loading on doors` sits on `on_room_cleared`.

### Door3D

`Scripts/Utility/Generation/door_3d.gd` (`class_name Door3D`, `extends Area3D`) —
a stationary door: a capsule `CollisionShape3D`, a `Sprite3D` at `y = 1.5` for
the reward icon, a box mesh with the "Horse" easter-egg material, and
`collision_mask = 2` (player only). `body_entered` is wired to `_on_body_entered`
in the scene file.

```gdscript
@export var is_hub_door: bool = false
@export var starting_room_data: RoomData
@onready var hub_room: RoomData          # <-- declared, never assigned; resolves to null
var is_final_door: bool = false           # <-- set in _ready, read by nobody
```

Two exports exist for the hub instance: `is_hub_door` and `starting_room_data`.
`_ready()` calls `setup_door(starting_room_data)` when it is the hub door, and
sets `is_final_door` when `RunManager.current_depth == RunManager.max_depth`.
`setup_door(data)` marks the door active and shows `data.reward_icon`, hiding the
sprite if there is none.

On `body_entered`:

- **Hub door** → `RunManager.start_new_run()`. The actual first room is the random
  combat pick inside `start_new_run()`; `starting_room_data` only pre-displays the
  door's icon.
- **Normal door** → sets `is_active = false`, increments
  `RunManager.current_depth`, then calls `RunManager.request_room_change(...)`.

The guard is `if not is_active or not body.is_in_group("player")`, so an inactive
door ignores everything and an active door only reacts to the player. One residual:
the hub door never sets `is_active = false`, which is harmless only because
`start_new_run()` synchronously causes the hub — and this door — to be freed.

`hub_room` and `is_final_door` are dead. `is_final_door` looks like the start of
a win condition; see
[P47](known-problems.md#p47--room-generation-cannot-reach-the-hub-and-the-generator-has-dead-members).

> The door capsule radius was narrowed to `0.2686` in `e123347` because a radius
> of 1.0 made doors feel sticky. It has since been put **back** to `1.0`. See
> [P26](known-problems.md#p26--the-door-capsule-radius-fix-was-reverted).

### Room scenes

`Scenes/Levels/Rooms/` all share one layout: a 10×10 `CSGBox3D` floor (each
variant swaps the prototype material — red for `01Combat` and the boss, dark for
`02Combat`, light for `03Combat`, orange for elite, purple for treasure), a
`DoorSpawnMarkers` node with two `Marker3D` children (`DoorSpawn1` / `DoorSpawn2`),
and a `SpawnPoint` marker. The three combat rooms carry a second `CSGBox3D` as a
raised obstacle.

`Scenes/Levels/Rooms/base_room.tscn` is a **template to duplicate, not a room** —
it is not in `room_pool` and `GameManager` never instantiates it. Its spawn
marker is now correctly named `SpawnPoint`; it used to be `SpawnPosition`, which
silently dropped the player at the origin.

`01_combat_room.tscn` **no longer contains an enemy.** The `Slime` instance was
removed in `5659325` and the hub's was removed in `01bbb2b`. **Verified:**
`devroom.tscn` is the only scene in the project that instances `Slime.tscn`.

The practical effect is that **every room clears on entry**: `enemies_remaining`
is `0`, `on_room_cleared()` fires immediately, and two doors spawn. The run is
walkable from the hub to the boss and back, with nothing in it. The clearing
machinery itself is correct and will work the moment an enemy is present — see
[P19](known-problems.md#p19--nothing-can-kill-anything-and-no-run-room-has-an-enemy-left).

`01_combat_room.tscn` still carries a **second floor slab** (`CSGBox3D2` at
`x = -10`), a leftover from when the spawn point had to sit beside the slime. The
two slabs are adjacent but disconnected.

Two consequences are already handled — `BaseRoom` counts its own enemies with
`find_children` and connects `Enemy.killed`, so a room with an enemy in it clears
correctly. What is missing is an enemy to put in one.

None of the six run rooms has a `NavigationRegion3D`, so an enemy dropped into one
could not path even with the `look_at` bug fixed — see
[P39](known-problems.md#p39--no-run-room-has-a-navigation-mesh-so-enemies-cannot-path-anywhere).

## The hub

`Scenes/Levels/hub.tscn` is the prototype arena: a large hexagonal `Ground`, a
`Cube`, six `Wall` static bodies, one extra `StaticBody3D` platform using the
"Horse" easter-egg material, its own `WorldEnvironment` plus two
`DirectionalLight3D`s, the **`Door3D` hub door** (`is_hub_door = true`,
`starting_room_data = Resources/Rooms/Combat/01Combat.tres`), the `Shopkeeper`,
and a `SpawnPoint`.

The `Slime` that used to stand here was removed in `01bbb2b`. The player is
**not** part of the hub — it is owned by `GameManager`.

## devroom

`Scenes/Levels/devroom.tscn` is a standalone sandbox: a floor, four walls, a box,
a player, and one Slime. It is **referenced by nothing**; open it manually from
the editor to use it. It is now the only place where both of the following hold:

- it is the **only** scene with a baked `NavigationRegion3D`, and
- it is the **only** scene that still contains an enemy.

So it is the only scene where the enemy's pathfinding can work at all, and the
only place the `look_at` error can be observed.

Note two things about it. The `Slime` and the floor are both parented **under** the
`NavigationRegion3D`, which is not the usual arrangement — regions normally contain
source geometry, not agents — and that parentage is why the agent's next path
point coincides with its own position, so the `look_at` guard is still needed even
here. And it contains its own copy of the player scene, so loading it alongside
`game_manager.tscn` would give you two players sharing one `PlayerStats`
resource — see
[Save & stats → Shared resources](save-and-stats.md#playerstats-is-a-shared-resource).
