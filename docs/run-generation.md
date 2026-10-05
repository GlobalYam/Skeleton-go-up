# Run generation

How a run is described, chosen and walked: `RoomData`, `RunManager`, `BaseRoom`,
`Door3D`, and every room scene.

This is split out of [Architecture](architecture.md) because it is a self-contained
subsystem with five live defects, and because it is the part of the game most
likely to be the next thing you change.

---

## The shape of a run

A run never replaces the SceneTree. It happens *inside* the `GameManager` world,
by swapping children of `LevelContainer`:

```
Hub  ──(hand-placed hub door)──►  RunManager.start_new_run()
                                        │  current_depth = 1
                                        │  is_run_active = true
                                        ▼
                              request_room_change(random COMBAT room)
                                        │
                                        ▼  signal room_change_requested(data)
                        GameManager._on_room_change_requested(data)
                                        │  1. queue_free() every LevelContainer child
                                        │  2. instantiate data.room_scene, add it
                                        │  3. move the player to the room's SpawnPoint
                                        ▼
                              BaseRoom._ready() finds 0 enemies
                                        │  → on_room_cleared()
                                        ▼
                              RunManager.get_next_choices(2)
                                        │  → two Door3D on the spawn markers
                                        ▼
                              player walks into a door
                                        │  current_depth += 1
                                        │  request_room_change(door.target_room_data)
                                        │  queue_free()   ← the door
                                        └──► back to the top
```

Nothing in that loop touches the `Player` node except step 3, which only moves it.

---

## RunManager

`Scripts/Utility/Generation/run_manager.gd` (`extends Node`, no `class_name`; the
autoload node is `RunManager`, scene root `Scenes/Managers/run_manager.tscn`) is
the single source of run state.

| Member | Meaning |
| --- | --- |
| `signal room_change_requested(next_room_data: RoomData)` | The decoupled way to change rooms. `GameManager` listens and does the swap |
| `@export room_pool: Array[RoomData]` | Ten room resources, filled in by hand in `run_manager.tscn`. A `#TODO` asks for filesystem scanning instead |
| `@export max_depth: int = 10` | Depth at which the generator forces a boss room |
| `current_depth: int = 1` | Where the player is. `Door3D` increments it |
| `current_room: RoomData` | The room most recently requested |
| `is_run_active: bool = false` | Set `true` by `start_new_run()`, **never reset** |
| `previous_room: RoomData` | **Declared and never used** |

`RunManager` holds no 3D state. Its scene root is a `Node3D` purely because
autoload scenes need a node and `Node3D` was the convenient choice.

### The room pool, as it actually is

Ten entries. **Verified** by grouping `RunManager.room_pool` by `room_type`:

| `room_type` | Count | Resources |
| --- | --- | --- |
| `0` COMBAT | 6 | `01Combat`–`06Combat` |
| `1` TREASURE | 1 | `01Treasure` |
| `2` ELITE | 1 | `01Elite` |
| `4` BOSS | 1 | `01Boss` |
| `5` HUB | 1 | `Hub` — **unreachable**, see below |

`RoomType.SHOP` (3) exists in the enum but has **no** room behind it and is never
rolled. See [P35](known-problems.md#p35--shop-and-hub-room-types-have-no-reachable-rooms).

### Methods

**`start_new_run()`** — resets `current_depth` to `1`, sets `is_run_active`, and
requests a **random combat room**. Called only by the hub door.

```gdscript
func start_new_run() -> void:
    current_depth = 1
    is_run_active = true
    var start_rooms = _get_rooms_by_type(RoomData.RoomType.COMBAT)
    if start_rooms.size() > 0:
        request_room_change(start_rooms.pick_random())
```

Note that `01`–`06` are all candidates, so a run can start in any of the six.

**`request_room_change(data)`** — stores `current_room` and emits
`room_change_requested(data)`. No validation: it will happily emit a `null`.

**`get_next_choices(count = 2)`** — the rooms offered as the next doors.

```gdscript
func get_next_choices(count: int = 2) -> Array[RoomData]:
    var next_depth = current_depth + 1
    if next_depth >= max_depth:
        return [_get_rooms_by_type(RoomData.RoomType.BOSS).pick_random()]
    var choices: Array[RoomData] = []
    var attempts = 0
    while choices.size() < count and attempts < 20:
        attempts += 1
        var type = _roll_weighted_type(next_depth)
        var valid_rooms = _get_rooms_by_type(type)
        if valid_rooms.size() > 0:
            var selected = valid_rooms.pick_random()
            if not choices.has(selected):
                choices.append(selected)
    return choices
```

**`_roll_weighted_type(depth)`** — always `COMBAT` below depth 3, then
50 % combat / 25 % treasure / 25 % elite. (It computes `var roll = randf()`
*before* the early return, so the RNG is advanced on shallow depths for no
reason. Harmless, but it makes seeded runs harder to reproduce.)

**`_get_rooms_by_type(type)`** — `room_pool.filter(...)`. Returns a fresh array
every call, so it allocates on every door spawn.

### Depth progression

The boss is forced when `current_depth + 1 >= max_depth`, i.e. when the player is
standing in the **depth-9** room.

| Player is in depth | Doors offer |
| --- | --- |
| 1, 2 | Combat only (`_roll_weighted_type` early-returns below depth 3) |
| 3 – 8 | 50 % combat / 25 % treasure / 25 % elite, two unique rooms |
| 9 | `[01Boss]` — a **single** door |
| 10, 11, … | `[01Boss]` — **forever** |

**Verified** by driving the real autoload:

```
current_depth = 2  →  get_next_choices(2) -> ["01Elite", "01Combat"]
current_depth = 8  →  get_next_choices(2) -> ["03Combat", "01Treasure"]
current_depth = 9  →  ["01Boss"]
```

**There is no win condition.** The `next_depth >= max_depth` branch has no "you
beat the run" case, so clearing the boss room simply offers another boss room.
Nothing in the project can ever increment `GameData.runs_beaten`, and there is no
escape screen. See
[P20](known-problems.md#p20--there-is-no-win-condition-the-boss-room-repeats-forever).

Three generator gaps:

- **`RoomType.HUB` is unreachable.** `start_new_run()` picks from `COMBAT` only,
  and `_roll_weighted_type()` returns `COMBAT`, `TREASURE` or `ELITE` only. So a
  room type sits in the pool that the generator cannot select — and because
  `hub.tscn` is not a `BaseRoom`, selecting it would crash
  `GameManager._on_room_change_requested`. See
  [P47](known-problems.md#p47--room-generation-cannot-reach-the-hub-and-the-generator-has-dead-members).
- **`previous_room` is dead.** No read, no write. It was presumably meant to
  prevent the generator from sending you back to the room you just left.
- **`get_next_choices()` cannot fail.** It retries 20 times and returns whatever it
  has. A pool with fewer rooms of the rolled type than `count` silently yields
  fewer doors and the remaining spawn markers stay empty. The treasure and elite
  pools currently hold exactly one room each, so a depth-3+ roll that picks the
  same type twice returns a single door.

---

## RoomData

`Scripts/Resources/room_data.gd` (`class_name RoomData`, `extends Resource`) is
the data container, and the single source of truth for the `RoomType` enum:

```gdscript
enum RoomType { COMBAT, TREASURE, ELITE, SHOP, BOSS, HUB}

@export var room_name: String
@export var room_type: RoomType
@export var room_scene: PackedScene
@export var reward_icon: Texture2D
```

There is no `loot_table`, no `min_depth`/`max_depth`, no weight, and no
`enemies` field. Depth gating lives in `RunManager._roll_weighted_type`, and
room contents live in the `.tscn`. That split is the main obstacle to tuning the
generator without hand-editing scenes.

Room resources live in `Resources/Rooms/`:

| Resource | `room_type` | Scene | Reward icon |
| --- | --- | --- | --- |
| `Combat/01Combat.tres` | `0` (Combat — **default, unset**) | `Combat/01_combat_room.tscn` | `ImScaredOfTheDark.jpg` |
| `Combat/02Combat.tres` | `0` (Combat — **default, unset**) | `Combat/02_combat_room.tscn` | `ImScaredOfTheDark.jpg` |
| `Combat/03Combat.tres` | `0` (Combat — **default, unset**) | `Combat/03_combat_room.tscn` | `ImScaredOfTheDark.jpg` |
| `Combat/04Combat.tres` | `0` (Combat — **default, unset**) | `Combat/04_combat_room.tscn` | `Bedtime.jpg` |
| `Combat/05Combat.tres` | `0` (Combat — **default, unset**) | `Combat/05_combat_room.tscn` | `Berserk.jpg` |
| `Combat/06Combat.tres` | `0` (Combat — **default, unset**) | `Combat/06_combat_room.tscn` | `Floorboards.jpg` |
| `Treasure/01Treasure.tres` | `1` (Treasure) | `Treasure/01_treasure_room.tscn` | `SkeletonSmokin.jpg` |
| `Elite/01Elite.tres` | `2` (Elite) | `Elite/01_elite_room.tscn` | `MindBogglingEffects.png` |
| `Boss/01Boss.tres` | `4` (Boss) | `Boss/01_boss_room.tscn` | `SkeletonSmokin.jpg` |
| `Hub/Hub.tres` | `5` (Hub) | `Scenes/Levels/hub.tscn` | *none set* |

Traps:

- **The six combat `.tres` files never set `room_type`** and rely on the enum
  defaulting to `COMBAT`. "Unset" and "combat" are therefore indistinguishable, so
  a room with a typo in its type silently becomes a combat room instead of
  erroring. Note `03Combat` also has a malformed `[ext_resource ... id=]` line —
  the id is missing, which Godot tolerates but which you should not copy.
- **`reward_icon` is only ever used by `Door3D`**, and only if the data survives
  the round trip through the generator. There is a standing
  `#FIXME: Fix icon loading on doors` on `BaseRoom.on_room_cleared`.
- `Hub.tres` was added in `5659325` so the hub has a data representation as well
  as a scene instance. It is in the pool but unreachable.

---

## BaseRoom

`Scripts/Utility/Generation/base_room.gd` (`class_name BaseRoom`, `extends Node`)
is on every room scene's root **except the hub**.

```gdscript
var door_scene: PackedScene = preload("uid://l1hkqg6kdcou")
@onready var door_spawn_markers: Node3D = $DoorSpawnMarkers
var door_spawners: Array[Marker3D] = []
var enemies_remaining: int = 0

func _ready() -> void:
    for i in door_spawn_markers.get_children():
        if i is Marker3D:
            door_spawners.append(i)

    var enemies = find_children("*", "Enemy", true, false)
    enemies_remaining = enemies.size()
    for enemy in enemies:
        if not enemy.killed.is_connected(on_enemy_killed):
            enemy.killed.connect(on_enemy_killed)

    if enemies_remaining <= 0:
        on_room_cleared()
    DebugUI.print(name)

func on_enemy_killed() -> void:
    enemies_remaining -= 1
    if enemies_remaining <= 0:
        on_room_cleared()

func on_room_cleared() -> void:
    var choices = RunManager.get_next_choices(2)
    for i in range(choices.size()):
        if i < door_spawners.size():
            var door_instance = door_scene.instantiate() as Door3D
            door_spawners[i].add_child(door_instance)
            door_instance.setup_door(choices[i])
```

Points worth understanding:

- **`preload` is safe here.** `Door3D` sits *below* `BaseRoom` in the graph and
  references nothing back up, so there is no cycle. See
  [Conventions → Scene dependency cycles](conventions.md#never-create-a-scene-dependency-cycle).
- **`find_children` scopes the query to this room**, so a room no longer inherits
  the outgoing room's enemy count during the frame it is freed. It matches by
  **`Enemy` class**, not by the `enemy` group.
- **`on_room_cleared()` can be called more than once.** It is called from
  `_ready()` when the room starts empty *and* from `on_enemy_killed()`. Nothing
  guards it, so an enemy that spawns into an already-cleared room adds a **second
  pair of doors on top of the first pair**, at the same markers. Two overlapping
  `Area3D`s at the same spot is the shape of
  [P48](known-problems.md#p48--run-depth-increments-twice-per-room-entry).
- **The doors are added as children of the `Marker3D`**, and `setup_door()` is
  called *after* `add_child()`. So `_ready()` has already run by the time the
  door is configured — which is why `setup_door()` no longer sets `is_active`
  itself and the `Timer` in the door scene is what arms it.
- **There is no teardown logic.** A room being `queue_free()`d can still spawn
  doors or fire them during the frame it dies.
- If fewer choices come back than markers exist — as with a forced boss room — the
  extra markers stay empty, and the `if i < door_spawners.size()` guard means the
  choice is silently dropped rather than deferred to the next marker.

### No run room has an enemy, so every room clears on entry

**Verified** for all ten pool entries: `devroom.tscn` is the only scene in the
project that instances `Slime.tscn`. The `Slime` was removed from
`01_combat_room.tscn` in `5659325` and from `hub.tscn` in `01bbb2b`.

So `enemies_remaining` is `0`, `on_room_cleared()` fires from `_ready()`, and two
doors appear before you have finished walking in. The run is walkable from the hub
to the boss and back, and completely empty. The clearing machinery itself is
correct and will work the moment an enemy is present — see
[P19](known-problems.md#p19--the-run-has-no-combat-and-nothing-can-die).

---

## Door3D

`Scripts/Utility/Generation/door_3d.gd` (`class_name Door3D`, `extends Area3D`).

Scene composition: a capsule `CollisionShape3D` (radius `1.0`, default height
`2.0`, centred at `y = 1`), a `Sprite3D` at `y = 1.5` for the reward icon, a box
mesh with the "Horse" easter-egg material, and a `Timer` with
`wait_time = 0.5`, `one_shot = true`, `autostart = true`. `collision_mask = 2`
(player only). `body_entered` and `timeout` are wired in the scene file.

```gdscript
@export var is_hub_door: bool = false
@export var starting_room_data: RoomData
@onready var icon_sprite: Sprite3D = $Sprite3D
@onready var hub_room: RoomData          # <-- declared, never assigned; resolves to null

var target_room_data: RoomData
var is_active: bool = false
var is_final_door: bool = false           # <-- set in _ready, read by nobody

func _ready() -> void:
    if is_hub_door:
        setup_door(starting_room_data)
    if RunManager.current_depth == RunManager.max_depth:
        is_final_door = true

func setup_door(data: RoomData) -> void:
    target_room_data = data
    if data and icon_sprite and data.reward_icon:
        icon_sprite.texture = data.reward_icon
        icon_sprite.visible = true
    elif icon_sprite:
        icon_sprite.visible = false

func _on_body_entered(body: Node3D) -> void:
    if not is_active or not body.is_in_group("player"):
        return
    if is_hub_door:
        RunManager.start_new_run()
        return
    is_active = false
    RunManager.current_depth += 1
    RunManager.request_room_change(target_room_data)
    DebugUI.print(str(RunManager.current_depth) + ":Depth Body to body ")
    queue_free()

func _on_timer_timeout() -> void:
    is_active = true
```

### The 0.5-second activation delay, and what it broke

`934ba3d` removed `is_active = true` from `setup_door()` and added the `Timer`,
so that a door spawned under the player cannot be walked into on the frame it
appears. That was the right instinct, and it fixed the "instantly deleted room"
symptom at the source.

It introduced a new one. **`body_entered` fires once per entry.** If the player is
already overlapping a door when it spawns — or walks into it during the 0.5 s
window — `_on_body_entered` returns early, and because the body never *re-enters*
the area, the door stays inert forever. **Verified**: entering a door immediately
after the room loads left `current_depth` unchanged, and the door only became
live after `is_active` was forced to `true` by hand.

```gdscript
func _on_timer_timeout() -> void:
    is_active = true
    # The player may already be standing in here.
    for body in get_overlapping_bodies():
        _on_body_entered(body)
```

See [P50](known-problems.md#p50--the-door-activation-delay-permanently-strands-a-door-you-are-already-inside).

### On `body_entered`

- **Hub door** → `RunManager.start_new_run()`. The actual first room is the random
  combat pick *inside* `start_new_run()`; `starting_room_data` only pre-displays
  the door's icon. `starting_room_data` is `01Combat.tres`, but the door you are
  actually sent to is uniformly random over all six combat rooms — the icon lies.
- **Normal door** → sets `is_active = false`, increments `RunManager.current_depth`,
  requests the room change, then `queue_free()`s itself.

The guard is `if not is_active or not body.is_in_group("player")`, so an inactive
door ignores everything and an active door only reacts to the player. `or` was
corrected from `and` in `e123347`; before that an active door fired on *any* body.

Two residual issues:

- **The hub door never sets `is_active = false`,** which is harmless only because
  `start_new_run()` synchronously causes the hub — and this door — to be freed.
- **`queue_free()` is deferred,** so for the rest of the frame a spent door is
  still in the tree with `is_active == false`.

### Dead members

`hub_room` (`@onready` with no assignment — resolves to `null` and reads as a
mistake) and `is_final_door` (set when `current_depth == max_depth`, read by
nobody). `is_final_door` looks like the start of a win condition.

### The capsule radius

`e123347` narrowed the capsule from `1.0` to `0.2686` because a radius of 1.0 made
doors feel sticky to walk into. `a38d196` put it back to `1.0`. A
`collision_mask = 2` `Area3D` with a 1.0 m capsule covers a comfortably walkable
area, which is presumably why it came back — but it is now a documented
regression rather than an open question. See
[P26](known-problems.md#p26--the-door-capsule-radius-fix-was-reverted).

---

## Spawn markers, and the origin trap

`GameManager` looks for a child named exactly `SpawnPoint`:

```gdscript
if new_level.has_node("SpawnPoint"):
    ...
else:
    player.global_position = Vector3.ZERO
```

**Verified** across all ten pool entries:

| Room | Marker | Result on entry |
| --- | --- | --- |
| `01Combat`, `02Combat`, `03Combat` | `SpawnPoint` at `(0, 0.12, 4.43)` | correct |
| `01Treasure`, `01Elite`, `01Boss` | `SpawnPoint` at `(0, 0.12, 4.43)` | correct |
| **`04Combat`** | **`SpawnPosition`** at `(0, 1, 9)` | **player at `Vector3.ZERO`** |
| **`05Combat`** | **`SpawnPosition`** at `(0, 0.60, 14)` | **player at `Vector3.ZERO`** |
| **`06Combat`** | **`SpawnPosition`** at `(0.08, 0.63, 15.43)` | **player at `Vector3.ZERO`** |

The three combat rooms added in `934ba3d` were copied from each other, and all
three inherited `SpawnPosition`. The player drops into the middle of those rooms
instead of at the entrance — in `06Combat` that is roughly 15 units past the
spawn, in front of the coffins.

**This regressed.** An earlier documentation pass recorded "`SpawnPoint` added to
all six real rooms" as a resolved fix; adding three more rooms reintroduced it in
a third of the pool. See
[P49](known-problems.md#p49--three-combat-rooms-name-their-spawn-marker-spawnposition).

The template `Scenes/Levels/Rooms/base_room.tscn` has it right — its marker is
`SpawnPoint`. It used to be `SpawnPosition`, which is where the mistake came from.

---

## Room scenes

`Scenes/Levels/Rooms/` all share one contract: root with `base_room.gd`, a
`DoorSpawnMarkers` node with two `Marker3D` children (`DoorSpawn1` /
`DoorSpawn2`), and a spawn marker.

| Scene | Floor | Layout | Doors at |
| --- | --- | --- | --- |
| `Combat/01_combat_room` | `CSGBox3D` 10×1×10 red, plus a second slab at `x = -10` | Two disconnected slabs | `(-1.92, 0.63, -3.57)` / `(2.64, 0.55, -3.81)` |
| `Combat/02_combat_room` | Same, plus a slab at `(6, -0.5, -10)` | Two slabs | same |
| `Combat/03_combat_room` | Same, plus a rotated slab at `(8, 0.5, 0)` | Two slabs | same |
| `Combat/04_combat_room` | `CSGBox3D` "floor" with three children, a `back_wall`, a `frog_statue` scaled 1100× | Pillars, pots, an arch | `(-9.92, 0.63, -25.57)` / `(10.03, 0.55, -25.81)` |
| `Combat/05_combat_room` | `CSGCylinder3D` "room" with 14 child shapes | Coffins, arches, pillars | `(0.08, 0.63, -27.57)` / `(0.03, 0.55, -36.81)` |
| `Combat/06_combat_room` | `CSGBox3D` "room" with children | Six coffins, pots | `(0.08, 0.63, -20.57)` / `(0.03, 0.55, -35.81)` |
| `Elite/01_elite_room` | 10×1×10 **orange** | Bare room, identical door markers to `01`–`03` | same as `01`–`03` |
| `Treasure/01_treasure_room` | 10×1×10 **purple** | Bare room, identical door markers to `01`–`03` | same as `01`–`03` |
| `Boss/01_boss_room` | 10×1×10 red | Bare room, identical door markers to `01`–`03` | same as `01`–`03` |

Two structural problems with this set:

- **`01`, `02`, `03`, `Elite`, `Treasure` and `Boss` are all the same room** with
  a different floor colour. The elite and treasure rooms are distinguished *only*
  by a material and a reward icon — there is no elite enemy, no chest, no shop
  counter. The boss room is a red floor and two door markers.
- **The second floor slab in `01`–`03` is a leftover.** It used to sit under the
  spawn point so the player had ground next to the slime. The slime is gone, and
  the two slabs are adjacent but disconnected — walking off the edge drops you
  into the void.

None of the run rooms has a `NavigationRegion3D`, so an enemy dropped into one
could not path even with the `look_at` bug fixed. See
[P39](known-problems.md#p39--no-run-room-has-a-navigation-mesh-so-enemies-cannot-path-anywhere).

---

## Run depth counts two per room entry

Two doors spawn per room, and a single player capsule (radius 0.5) inside a door
capsule (radius 1.0) has to be within 1.5 units of a marker to trigger it. In
`01`–`03`, `Elite`, `Treasure` and `Boss` the two markers are 4.57 units apart, so
one player *cannot* normally be inside both.

It still happens. **Verified**, driving the real world: entering a freshly loaded
room's two doors in the same frame produced

```
changes = ["02Combat", "05Combat"]   depth 1 → 3   (two rooms instantiated, one freed unseen)
```

The mechanism is `GameManager._on_room_change_requested` being called twice in one
frame. Each call `queue_free()`s the current children (deferred) and `add_child()`s
a new room (immediate), so the room added by the first call is freed at the end of
the frame having never been drawn. That is the "first one is instantly deleted"
symptom, and the depth counter has already incremented twice.

The most likely trigger in normal play is `on_room_cleared()` running twice and
stacking two doors on top of each marker — see [BaseRoom](#baseroom). See
[P48](known-problems.md#p48--run-depth-increments-twice-per-room-entry).

`SkeletonGoUp.txt` in the repo root records this from the author's side:

> Room generation tries spawning 2 rooms, the first one being instantly deleted,
> but the depth increases by 2 every room entry, only the hub door goes to 1 room

That note is accurate, and the `SkeletonGoUp.txt` file is gitignored — so the
finding lives nowhere else until this document.

A minimal fix is to guard the swap against re-entry:

```gdscript
var _changing_room := false

func _on_room_change_requested(data: RoomData) -> void:
    if _changing_room:
        return
    _changing_room = true
    ...
    _changing_room = false
```

Better still: make the door consume the transition rather than the manager, and
have depth advance in `RunManager.request_room_change()` instead of in `Door3D`,
so the counter and the room can never disagree.

---

## Checklist: adding a room

1. Duplicate `Scenes/Levels/Rooms/base_room.tscn` (it is a template, not a room).
2. Name the spawn marker **`SpawnPoint`**, exactly.
3. Keep the two `Marker3D` children under `DoorSpawnMarkers`.
4. Make the root `unique_id` different from the template's, or you will fight the
   editor over scene ownership.
5. Save the `.tscn` under `Scenes/Levels/Rooms/<Type>/`.
6. Create `Resources/Rooms/<Type>/<n><Type>.tres` and **set `room_type` explicitly**
   even for combat — the default is a trap.
7. Set `room_scene` to the new `.tscn` and pick a `reward_icon`.
8. Add the `.tres` to `RunManager.room_pool` in `Scenes/Managers/run_manager.tscn`.
9. Bake a `NavigationRegion3D` over the floor if an enemy will ever stand in it.
10. Put an enemy in the room, or it clears instantly — and that is currently all
    ten of them.