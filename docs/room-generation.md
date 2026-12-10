# Run generation: how to use and configure

> **Status: current since 2026-11-20.** Every cleared room offers one combat and
> one elite door. An elite door skips `elite_skip` (3) depths ahead, and a
> treasure room comes only after the boss. The route is summarised in
> [Run generation](run-generation.md#current-route-since-2026-11-20).
>
> The settings table, precedence, recipes, and issue list below describe this
> generator. Fields and recipes from the old periodic-treasure generator are
> marked **obsolete** rather than silently deleted.
>
> **Status:** the configurable floor generator is active. This is a usage guide,
> not an implementation plan. A current headless boot loads **18 room resources**
> and **55 item resources**. Door traversal still benefits from an in-game smoke
> test after generator changes.

The generator builds a linear chain of rooms. A **floor** is one boss cycle:

```text
combat / elite rooms → boss at rooms_per_floor
                     → post-boss treasure → next floor
```

The player chooses between doors in normal slots. Boss and post-boss treasure
rooms control the **type** of the next slot; they do not force one exact room
scene.

---

## 1. Quick start

1. Open `Resources/Run/run_generation_config.tres` in the Godot FileSystem
   panel.
2. Select the resource and use the Inspector.
3. Change `rooms_per_floor`, `elite_skip`, or `post_boss_treasure_rooms`.
4. Save the resource with **Ctrl+S**.
5. Start a run from the hub.

Config changes are read when the next room is generated, so they apply on the
next room transition. Adding or removing room resources requires a game restart
because the room pool is scanned only in `RunManager._ready()`.

With the current defaults (`rooms_per_floor = 10`, `elite_skip = 3`,
`post_boss_treasure_rooms = 1`) the doors are:

```text
Floor 1:  C1 → (C2 or E4) → … → B10 → T → next floor
Floor 2:  (C1 or E3) → … → B10 → T → next floor
```

`C` = combat, `E` = elite, `B` = boss, `T` = post-boss treasure. A choice such
as `C2 or E4` is two doors; the player takes one.

The resource currently stores only its script reference and
`treasure_every_n_rooms = 0`. The other values are script defaults. Once you
edit and save it, the changed values are stored in the `.tres`.

---

## 2. Where to edit

| What | Where |
| --- | --- |
| Floor length, elite skip, post-boss treasure count, overrides | `Resources/Run/run_generation_config.tres` (`RunGenerationConfig`) |
| Assignment of the config to the autoload | `Scenes/Managers/run_manager.tscn` → `generation` |
| Room pool | every `RoomData` `.tres`/`.res` under `Resources/Rooms/` |
| Treasure loot tags and choice count | `Resources/Rooms/Treasure/01Treasure.tres` |
| Treasure scene and markers | `Scenes/Levels/Rooms/Treasure/01_treasure_room.tscn` |
| Boss resource | `Resources/Rooms/Boss/01Boss.tres` |
| Boss scene | `Scenes/Levels/Rooms/Boss/01_boss_room.tscn` |
| Reusable room template | `Scenes/Levels/Rooms/base_room.tscn` |
| Per-floor enemy scaling | `Resources/Run/enemy_scaling.tres` |

### Do not edit these

- **`RunManager.room_pool`**: it is cleared and rebuilt by scanning
  `Resources/Rooms/` in `RunManager._ready()`. Editing the serialized array has
  no effect.
- **`RunManager.max_depth`**: it is a leftover export. It is not used by the
  current generator. Use `RunGenerationConfig.rooms_per_floor` instead. This is
  also listed in [Issues and fixes](#9-issues-and-fixes).

### Config assignment

`Scenes/Managers/run_manager.tscn` contains:

```text
RunManager
    generation = res://Resources/Run/run_generation_config.tres
```

If you replace the `.tres`, select the `RunManager` root in
`run_manager.tscn`, assign the new resource to `generation`, and save the scene.
If `generation` is empty, the generator cannot run.

---

## 3. Settings reference

All current fields live in `Scripts/Resources/run_generation_config.gd` and are
edited on `Resources/Run/run_generation_config.tres`.

| Field | Default | Range | Effect |
| --- | --- | --- | --- |
| `rooms_per_floor` | `10` | 2–100 | The boss depth. Also the depth a boss door jumps to. |
| `elite_skip` | `3` | 1–10 | Depths an elite door moves on (a combat door is always 1). If the skip would reach the boss, the boss is offered instead. |
| `post_boss_treasure_rooms` | `1` | 1–10 | Number of treasure rooms placed back-to-back after the boss. The last one exits the floor. |
| `boss_room_override` | `null` | `RoomData` | Force one boss resource. If empty, a random room with `room_type = BOSS` is chosen. |
| `post_boss_treasure_override` | `null` | `RoomData` | Force a special treasure room after the boss. If empty, a random `TREASURE` room is used. |
| `treasure_every_n_rooms` | `5` (`0` in the active `.tres`) | 0–100 | **Unused since 2026-11-20.** Old periodic-treasure interval. |
| `treasure_depths` | `[]` | int array | **Unused since 2026-11-20.** Old exact room numbers for treasure slots. |
| `treasure_rooms_per_trigger` | `1` | 1–10 | **Unused since 2026-11-20.** Old back-to-back treasure count. |
| `random_treasure_chance` | `0` | int, no editor range | **Unused since 2026-11-20.** Old extra-treasure roll. |
| `combat_room_chance`, `elite_room_chance` | `75`, `25` | int | **Unused since 2026-11-20.** Old weighted roll per door. |

### `rooms_per_floor`

The boss is the room at this depth. It is also the number of room slots in the
floor before the post-boss treasure.

Examples:

- `10`: boss at depth 10, post-boss treasure after it, then the next floor.
- `20`: boss at depth 20, post-boss treasure after it, then the next floor.

The minimum is 2 because room 1 is always the run's opening room.

### `elite_skip`

An elite door adds this many depths. A combat door always adds 1.

| Value | Elite door from depth 1 | Effect |
| --- | --- | --- |
| `1` | depth 2 | Elite and combat doors advance equally; elites are just harder encounters. |
| `3` | depth 4 | Elites skip two normal rooms and bring the boss closer. |
| `5` | depth 6 | Very fast route; the boss is reached in fewer doors. |

If the skip would reach or pass `rooms_per_floor`, the boss is offered instead
of an elite room. At depth 7 with the default skip of 3, the doors are combat or
boss; at depth 9 they are boss only.

### `post_boss_treasure_rooms`

How many treasure rooms are placed after the boss.

```text
post_boss_treasure_rooms = 2

... B10 → T → T → next-floor combat/elite
```

Only the last post-boss treasure gets the floor-exit doors. The earlier ones link
to the next treasure room.

### `treasure_every_n_rooms`

**Obsolete since 2026-11-20.** This was the guaranteed-treasure interval. It is
not read by the generator; the active `.tres` value (`0`) has no effect.

### `treasure_depths`

**Obsolete since 2026-11-20.** This was the exact-depth treasure list. Treasure
now comes only from the post-boss chain, so the field is ignored.

### `treasure_rooms_per_trigger`

**Obsolete since 2026-11-20.** This was the number of back-to-back treasure rooms
at each periodic trigger. Use `post_boss_treasure_rooms` for the only remaining
treasure chain.

### `random_treasure_chance`

**Obsolete since 2026-11-20.** This was the extra-treasure roll for normal
rooms. Normal slots now always offer combat or elite.

### Overrides

`boss_room_override` and `post_boss_treasure_override` are optional. They are
useful for a hand-authored boss or a special post-boss reward room.

The boss override must point to a `RoomData` whose `room_type` is `BOSS`.
Otherwise the generator does not recognize the room as a boss and will not start
the post-boss treasure chain. This is an open issue; see
[Issues and fixes](#9-issues-and-fixes).

The post-boss override should use `room_type = TREASURE` so the icon and pool
semantics stay consistent, although the floor-exit flag is runtime state on the
door.

`combat_room_chance` and `elite_room_chance` are also **obsolete**: every room
now offers one combat and one elite door instead of rolling weights.

---

## 4. Precedence and room numbers

`current_depth` is the depth of the room the player is currently in. Entering a
door moves it on by `RunManager.advance_depth()`: +1 for combat, +`elite_skip`
for elite, straight to `rooms_per_floor` for the boss. A floor exit first calls
`increase_floor()`, which raises `current_floor` and resets `current_depth` to
**0**; the door then adds its own +1 or +`elite_skip`.

The generator resolves the next doors in this order:

1. **Leaving a boss** → guaranteed post-boss treasure. The count is
   `max(post_boss_treasure_rooms, 1)`.
2. **Leaving a post-boss treasure** → another post-boss treasure if any remain;
   otherwise the floor exit, offering combat or elite on the next floor.
3. **Next depth is the boss** (`current_depth + 1 >= rooms_per_floor`) → boss
   only.
4. **An elite skip would reach the boss** → combat or boss.
5. **Otherwise** → combat or elite.

### Boss and treasure at the same depth

The boss and treasure are no longer competing slots. The boss is always at
`rooms_per_floor`; treasure comes only after the boss. There is no periodic
treasure at depth 5, 10, or anywhere else before it.

### Floor cadence

The schedule is **per floor**. `increase_floor()` sets `current_depth` to 0, and
the first door of the new floor moves it to 1 (combat) or `elite_skip` (elite).
There is no run-wide treasure counter.

### How many doors appear

`BaseRoom` asks for 2 choices and activates one `DoorPortal` per choice, up to
the number of `DoorPortal` children under `Doors`. `Door1` receives the first
choice.

- Normal combat or elite slot: up to 2 doors (combat + elite). `05_combat_room.tscn`
  is currently the only run room with a single `DoorPortal`, so it shows 1 choice.
  This is [NP-006](known-problems.md#np-006-combat-room-05-has-only-one-door).
- Boss slot: 1 door.
- Non-final post-boss treasure: 1 door to the next treasure.
- Final post-boss treasure: 2 doors, both floor exits (combat or elite).

The next-door type is decided before the door is entered. This is why the final
treasure's exit can be marked as a floor exit while the player is still in the
treasure room. `DoorPortal.setup_door(data, floor_exit)` stores the runtime flag;
there is no `Door3D` class in the current build.

---

## 5. Recipes

### Current default: boss every 10, elite skip 3

```text
rooms_per_floor = 10
elite_skip = 3
post_boss_treasure_rooms = 1
```

```text
Floor 1: C1 → E4 → E7 → B10 → T → next floor
```

The same floor can instead take combat doors:

```text
Floor 1: C1 → C2 → C3 → … → C9 → B10 → T
```

From a later floor's treasure, the fastest route is:

```text
T → E3 → E6 → E9 → B10 → T
```

### Shorter floors

```text
rooms_per_floor = 4
elite_skip = 1
```

```text
Floor 1: C1 → (C2 or E2) → (C3 or E3) → B4 → T → next floor at C1/E1
```

With `elite_skip = 3` and `rooms_per_floor = 4`, the first elite door would reach
or pass the boss, so depth 1 offers combat or boss instead.

### Longer floors

```text
rooms_per_floor = 20
elite_skip = 3
```

The boss is at depth 20. Elite doors still skip three depths at a time, and the
door logic switches to combat-or-boss when the next skip would reach depth 20.

### Two post-boss treasure rooms

```text
rooms_per_floor = 10
post_boss_treasure_rooms = 2
```

```text
... B10 → T (one door) → T (combat/elite floor exit) → next floor
```

### Custom loot amount

`RoomData` has:

```gdscript
@export var loot_mode: LootMode = LootMode.PICKUPS
@export_range(1, 5, 1) var loot_choice_count: int = 3
@export var loot_table: Array[ItemData] = []
@export var loot_count: int = 1
@export var loot_tags: Array[StringName] = []
@export var loot_tags_match_all: bool = true
@export var loot_exclude_ids: Array[String] = []
```

`BaseRoom` handles loot by `RoomData.loot_mode`:

- `PICKUPS`: spawn up to `min(loot_count, item_spawners.size())` pickups.
- `CHEST`: spawn one `LootChest` at the first marker. The chest offers up to
  `loot_choice_count` distinct item choices and the player claims one.

The current treasure resource uses `CHEST`, `loot_tags = [&"treasure"]`, and the
default three choices. Its single `ItemSpawn` marker is enough for the chest.
Changing `loot_count` does not change the chest's offers; change
`loot_choice_count` instead.

Each chest offer and room pickup is created through `ItemFactory.create()`, so
an item with `stat_rolls` gets its own per-instance values. See
[Inventory](inventory.md#per-instance-random-stats).

For a pickup-mode room, `loot_count` is capped by marker count. To spawn three
pickup items:

1. Open the room scene.
2. Add three direct `Marker3D` children under `ItemSpawnMarkers`.
3. Set `loot_count = 3` on the room's `.tres`.
4. Check that the markers do not overlap and that the pickups have floor
   collision beneath them.

### Treasure loot by tag

The checked-in treasure room asks `ItemRegistery` for every item tagged
`treasure` (currently all 55 items). Weights come from each item's
`loot_weight`; the factory prefers items for empty slots and adds a hat when the
other slots are full. To use an explicit list instead, fill `loot_table` and
leave `loot_tags` empty.

### Custom amount: which field?

"Custom amount" can mean three different things:

| What you mean | Field |
| --- | --- |
| Number of pickup-mode items | `RoomData.loot_count` plus enough `ItemSpawnMarkers` |
| Number of options offered by a chest | `RoomData.loot_choice_count` |
| Number of post-boss treasure rooms | `post_boss_treasure_rooms` |

### Obsolete recipes

These recipes described the pre-2026-11-20 generator and no longer work:
periodic treasure every N rooms, exact `treasure_depths`, multiple treasure
rooms per periodic trigger, random treasure chance, and two treasure doors in a
normal slot. Treasure now comes only from the post-boss chain.

---

## 6. Adding or changing room content

The room pool is folder-based. Any `.tres`/`.res` under `Resources/Rooms/` that
loads as `RoomData` is appended at startup. The current pool has **18** resources:
11 combat, 3 elite, 1 boss, 1 treasure, 1 hub, and 1 debug gallery. The hub and
debug rooms are never picked for a run.

### Room scene contract

A run-room scene needs:

- a root `Node3D` with `base_room.gd`;
- a direct child `SpawnPoint` (`Marker3D`);
- a direct child `Doors` containing one or more `DoorPortal` instances
  (`Scenes/Utility/Generation/door_portal.tscn`, still instanced under the
  legacy `door_3d` ext-resource id in some scenes);
- optionally `ItemSpawnMarkers` with `Marker3D` children;
- optionally `EnemySpawnArea` nodes;
- enemies as descendants if the room should wait for a clear.

`BaseRoom` handles enemy counting, loot, and activating the doors. Do not add a
second player, camera, UI or run manager.

`Scenes/Levels/Rooms/base_room.tscn` is a minimal template with a floor, two
doors, a spawn point, and one item marker.

### Adding a normal room

1. Duplicate an existing room scene.
2. Keep the root script and marker structure.
3. Add or remove enemies and `EnemySpawnArea` nodes.
4. Create a `RoomData` under the matching `Resources/Rooms/` subfolder.
5. Set `room_name`, `room_type` and `room_scene`. (`reward_icon` is no longer
   shown anywhere; banners under the doors show the room type instead.)
6. For a combat or elite room, leave `room_type` at `COMBAT` or `ELITE`.
7. Restart the game session; `RunManager._ready()` rescans the folder. Starting
   a new run alone does not rescan the pool.

The boot log should show the new count:

```text
Loaded 18 rooms into the pool.
```

### Adding a boss

There is currently one `BOSS` resource. Either:

- add a boss enemy to `01_boss_room.tscn`; or
- duplicate the boss scene/resource and assign the new resource to
  `boss_room_override`.

The boss room has authored gargoyles plus the room's normal enemy spawns and one Big Guy;
the every-fifth-floor big boss placeholder is turned off (off since 2026-12-10: `big_boss_every_floors` is 0). There is no unique boss
character or terminal win condition yet; see
[Issues and fixes](#9-issues-and-fixes).

### Adding a treasure room

Treasure rooms are used only after the boss. Remember:

- `room_type` must be `TREASURE`;
- `loot_mode = CHEST` needs `loot_choice_count` and one `ItemSpawn` marker;
- `loot_mode = PICKUPS` needs enough markers for `loot_count`;
- the final post-boss treasure scene needs two doors for the floor-exit choice.

---

## 7. Testing the schedule

### Fast smoke test

Set the config to:

```text
rooms_per_floor = 4
elite_skip = 1
post_boss_treasure_rooms = 1
```

Expected route:

```text
Floor 1: C1 → (C2 or E2) → (C3 or E3) → B4 → T → next floor
Floor 2: C1 or E1
```

Verify:

- room 1 is a combat room (the run always starts with one);
- depths 1–2 each offer combat and elite;
- depth 3 offers only the boss once the next depth would be 4;
- the boss has one exit;
- the boss exit leads to a treasure room;
- the final treasure room offers combat and elite;
- entering either exit shows floor 2 at depth 1;
- floor 2 room 1 is not a boss.

Then restore the target values.

### Sequence matrix

`C` and `E` are room types; the exact room scene is random.

| `rooms_per_floor` | `elite_skip` | Expected floor 1 |
| --- | --- | --- |
| 10 | 3 | `C1; C/E at 1–6; C/B at 7–8; B only at 9; B10; T; next floor C1/E3` |
| 10 | 1 | `C1; C/E at 1–8; B only at 9; B10; T; next floor C1/E1` |
| 4 | 1 | `C1; C/E at 1–2; B only at 3; B4; T; next floor C1/E1` |
| 4 | 3 | `C1; C/B at 1–2; B only at 3; B4; T; next floor C1/E3` |
| 6 | 2 | `C1; C/E at 1–3; C/B at 4; B only at 5; B6; T; next floor C1/E2` |

After the floor exit, the same schedule repeats on floor 2 with the depth reset
and the door's own step applied.

### Manual run checklist

1. Start from the hub.
2. Watch the debug console (`0`) if you add a temporary log. Do not commit the
   log.
3. Confirm the sequence against the table.
4. While the debug console is visible, `R` kills the player. Start a new run;
   floor and depth should reset.
5. Quit to the menu and start a new game. `start_new_run()` resets the schedule
   state even though `RunManager` is an autoload.
6. Confirm the room count in the boot log.

A useful temporary log in `RunManager.get_next_choices()` is:

```gdscript
print("floor=", current_floor, " depth=", current_depth,
    " next=", current_depth + 1)
```

### Headless boot check

```bash
godot --headless --path . --quit-after 3
```

In the current project this should report:

```text
Loaded 18 rooms into the pool.
ItemRegistery: 55 items, 8 tags
```

The headless check verifies parsing and room loading. It does not drive doors or
player movement, so the in-game smoke test is still required.

If this is a fresh clone without a `.godot` cache, let Godot import the project
once first (open it in the editor, or run
`godot --headless --editor --path . --quit`) before the boot check. Without the
import cache, the autoload UIDs may not resolve yet.

### What was verified

The current door logic was checked against `RunManager.get_next_choices()` and a
headless boot on 2026-12-04: 18 rooms, 55 items, 8 tags. The old temporary
simulation described in earlier versions of this guide predates the 2026-11-20
route and is not evidence for it. There is still no automated generator test. A
manual pass should confirm actual door interaction, loot pickup, and death/reset.

---

## 8. Behaviour notes and limitations

### The schedule is per floor

Because `increase_floor()` resets `current_depth` to 0, every floor starts again
from the first depth. The elite skip only helps on its own floor. A run-wide
schedule would need a separate counter that is not reset at the floor transition.

### The boss is the only depth-`rooms_per_floor` room

There is no periodic treasure before the boss, so the old "boss wins over a
treasure slot" rule no longer applies. The boss is always at
`rooms_per_floor`, and treasure is always after it.

### Normal rooms have no random treasure

Every normal slot offers exactly one combat and one elite door (or fewer if the
room scene has only one door). There is no extra random treasure roll. Both doors
pick from the same pool of every combat and elite room, by the size that fits the
enemy count behind the door; see
[Rooms are picked by size](run-generation.md#rooms-are-picked-by-size-since-2026-12-07).

### Encounter population

Combat, elite, and boss room scenes have `EnemySpawnArea` nodes. `BaseRoom`
spawns `RunManager.regular_enemy_count(floor, depth)` = `depth * floor` regular enemies
(picked from bat, wizard, knight, rogue) in a room with at least one spawn area.
Elite rooms additionally spawn
`maxi(1, floori(current_depth / 5.0)) * current_floor` extra enemies (ghost,
walking gargoyle). Selected scenes also contain authored gargoyles; see
[Enemies](enemies.md).

Boss rooms spawn only the boss (`boss_alone`, on); with it off they use `boss_regular_share = 0.5` and
`boss_elites_per_floor = 4`, plus one Big Guy brute (`boss_enemy_scene`). The every-fifth-floor big boss (the Big Guy scaled up) is turned off (off since 2026-12-10: `big_boss_every_floors` is 0); with it on,
the usual spawns stay unless `big_boss_keeps_other_enemies` is turned off.

Gargoyle instances expose `counts_toward_room_clear` and
`despawn_when_room_cleared`. Non-counted gargoyles can remain active after the
counted encounters finish, or be removed automatically when the room clears.
The treasure room has no enemy spawn area and remains an enemy-free reward room.
The boss room is populated but does not have a unique boss character.

Enemy scaling is per floor, not per depth: `Resources/Run/enemy_scaling.tres`
adds +40 % max health, +30 % damage, +5 attack speed, +0.5 attack velocity, and
+0.25 move speed per floor after the first.

### The hub still has `base_room.gd`

`Scenes/Levels/hub.tscn` has `base_room.gd` on its root. `BaseRoom` returns
early from `on_room_cleared()` when `room_data == null`, so the hub does not run
the run-generation path. Removing the script from the hub would be cleaner, but
it is currently guarded.

### The HUD now shows floor and room

`HUD` displays `Floor: N` and `Room: depth/rooms_per_floor` (or `Room:
Treasure`). This used to be a limitation; it is now implemented.

### Run progress is not saved

`current_floor`, `current_depth`, and transition flags live on the `RunManager`
autoload. Death calls `end_run()` and resets them. There is no resume. Extending
`SaveGame`/`GameData` is a separate feature.

### Changing the config mid-run

The generator reads the resource on each call. Changing it while a run is active
can produce a mixed schedule, especially if the post-boss treasure chain or a
boss transition is in progress. Set the config before starting a run, or restart
the run after editing.

### Some room scenes have fewer doors than choices

`05_combat_room.tscn` has only one `DoorPortal`, so a two-choice slot silently
becomes a one-choice slot there. Add a second door to restore the choice. See
[NP-006](known-problems.md#np-006-combat-room-05-has-only-one-door).

---

## 9. Issues and fixes

The requested scheduling is implemented. The core pieces are in place:

- `RunGenerationConfig` is assigned to `RunManager` and exposes the floor, elite,
  and post-boss settings;
- `RunManager.get_next_choices()` handles the boss, post-boss treasure chain,
  and floor exits;
- `DoorPortal.is_floor_exit` carries the runtime floor-exit flag;
- `BaseRoom` passes the floor-exit flag to the spawned door;
- the hub guard prevents the hub from running the run-generation path.

The items below are the remaining cleanup, safety, and content gaps found while
checking the change. Fixes are recommended, not applied, so the guide remains
documentation-only.

### RG-01 — `max_depth` is still exported but ignored (Low, open)

**Where:** `Scripts/Utility/Generation/run_manager.gd:8`

**Issue:** `@export var max_depth: int = 10` remains in the Inspector, but the
generator uses `generation.rooms_per_floor`. Editing `max_depth` has no effect
and contradicts the old docs.

**Fix:** Remove the export. If you need compatibility, rename it to
`rooms_per_floor` on the config and delete all reads of `max_depth`. Search:

```text
max_depth
```

<a id="rg-02--door3d-logs-a-null-target-but-continues-medium-open"></a>
### RG-02 — `DoorPortal` used to log a null target and continue (Fixed)

**Where:** `Scripts/Utility/Generation/door_portal.gd:58`

**Resolution:** `DoorPortal.enter()` now returns immediately when
`target_room_data == null`:

```gdscript
if target_room_data == null:
    push_error("DoorPortal: no target room.")
    return
```

It no longer changes depth, advances the floor, requests a null room, or frees
the door.

<a id="rg-03--unused-hub_room-variable-low-open"></a>
### RG-03 — Unused `hub_room` variable (Obsolete)

**Where:** old `Scripts/Utility/Generation/door_3d.gd`

`Door3D` and its unused `@onready var hub_room: RoomData` are gone. The current
`DoorPortal` has no such variable.

### RG-04 — Comment typo `get_next_choises` (Low, open)

**Where:** `Scripts/Utility/Generation/run_manager.gd:31`

**Issue:** The comment spells the method `get_next_choises()`.

**Fix:** Change it to `get_next_choices()`.

### RG-05 — Duplicate-clear guard in `BaseRoom` (Fixed)

**Where:** `Scripts/Utility/Generation/base_room.gd`

`BaseRoom.on_room_cleared()` now returns when `is_cleared` is already true, so a
second call does not spawn a second set of loot or doors.

**Resolution:** The existing `is_cleared` flag is the one-shot guard.

### RG-06 — `generation` is dereferenced without a guard (Low, open)

**Where:** `Scripts/Utility/Generation/run_manager.gd:9`, used from line 116
onward

**Issue:** If the `generation` resource is removed or fails to load, the first
`get_next_choices()` / `advance_depth()` call crashes on a null dereference.

**Fix:** Validate it once:

```gdscript
func _ready() -> void:
    if generation == null:
        push_error("RunManager: generation config is not assigned")
    _load_rooms_from_path("res://Resources/Rooms/")
```

Also guard `get_next_choices()` with an early return if you want a recoverable
failure.

### RG-07 — Boss override is not type-validated (Medium, config trap)

**Where:** `Scripts/Utility/Generation/run_manager.gd:163-175` and
`Scripts/Resources/run_generation_config.gd:32`

**Issue:** `boss_room_override` accepts any `RoomData`. The post-boss branch
checks `current_room.room_type == BOSS`. If the override points to a non-BOSS
resource, the boss room clears, the branch does not fire, and the next depth is
still `>= rooms_per_floor`, so the generator can keep selecting the boss.

**Fix:** Validate the override:

```gdscript
var result: Array[RoomData] = []
if generation.boss_room_override != null:
    if generation.boss_room_override.room_type != RoomData.RoomType.BOSS:
        push_error("Boss override must have room_type = BOSS")
    else:
        result.append(generation.boss_room_override)
        return result
```

A more robust alternative is to track an explicit `is_in_boss_room` flag when
the boss target is selected, so the transition does not depend on the room
resource's type.

<a id="rg-08--only-one-treasure-resource-means-one-treasure-door-low-content"></a>
### RG-08 — Only one treasure resource means one post-boss room (Low, content)

**Where:** `Resources/Rooms/Treasure/01Treasure.tres`

**Issue:** `_pick_room(TREASURE)` can only return the single `TREASURE`
resource, so every post-boss treasure slot uses the same room. The final slot
still offers two combat/elite floor-exit doors. This is not a crash, but it is
less variety than normal rooms.

**Fix:** Add a second `TREASURE` room/resource and let `_pick_room` choose
between them.

<a id="rg-09--loot-amount-is-capped-by-item-markers-medium-content"></a>
### RG-09 — Pickup loot is capped by item markers (Medium, content)

**Where:** `Scenes/Levels/Rooms/Treasure/01_treasure_room.tscn` (one
`ItemSpawn`), `Resources/Rooms/Treasure/01Treasure.tres`

**Issue:** For `PICKUPS` mode, raising `RoomData.loot_count` above the marker
count has no effect. For `CHEST` mode the number of offers is
`loot_choice_count`, not `loot_count`, and one marker is enough.

**Fix:** For pickups, add more `Marker3D` children under `ItemSpawnMarkers` and
set `loot_count` to the number of markers you want to use. For chests, change
`loot_choice_count`.

<a id="rg-10--no-unique-boss-encounter-or-shop-room-medium-content-open"></a>
### RG-10 — No unique boss encounter or shop room (Medium, partially resolved)

**Where:** `Scenes/Levels/Rooms/Boss/01_boss_room.tscn`,
`Scenes/Levels/Rooms/Elite/01_elite_room.tscn`,
`Scenes/Levels/Rooms/Elite/02_elite_room.tscn`

**Issue:** Boss and elite rooms have normal enemy spawns; the big boss placeholder
is turned off. Selected rooms contain authored gargoyles.
There is still no dedicated boss character, unique elite encounter system, or
`SHOP` room resource/scene. The boss room is an encounter, but not a distinct
boss fight.

**Next step:** Add a distinct boss encounter and implement/register a shop room
if those systems are in scope. The current schedule itself is implemented.

<a id="rg-11--no-floorroom-hud-low-ux"></a>
### RG-11 — No floor/room HUD (Fixed)

**Where:** HUD/UI scenes

**Resolution:** `hud.gd` now has `FloorLabel` and `RoomLabel`, fed by
`RunManager.floor_changed` and `room_change_requested`. The floor and depth are
visible without the debug console.

### RG-12 — Run progress is not saved (High known limitation, out of scope)

**Where:** `Scripts/Resources/save_game.gd`,
`Scripts/Resources/game_data.gd`, `Scripts/Managers/save_manager.gd`

**Issue:** `current_floor`, `current_depth`, `current_room`, and transition
flags are not in the save file. Death resets the run. There is no resume.

**Fix:** Extend `SaveGame`/`GameData` with floor, depth, and a serializable run
state, then restore `RunManager` after load. This is larger than the generation
feature and should be planned separately.

### RG-13 — Rooms without doors can trap the player (Low/Medium, content)

**Where:** `BaseRoom.on_room_cleared()` in
`Scripts/Utility/Generation/base_room.gd`

**Issue:** If a room resource points to a scene with no `Doors`, or fewer doors
than intended choices, no door (or fewer doors) is activated. There is no
warning. Empty rooms therefore clear and leave the player with nowhere to go.

**Fix:** Validate content:

```gdscript
if doors.is_empty():
    push_error("BaseRoom: no Doors in " + name)
```

Add the check in `_ready()` or before activating doors. Keep at least two
`DoorPortal` nodes in every normal room.

<a id="rg-14--treasure_depths-silently-ignores-unusable-depths-low-config"></a>
### RG-14 — `treasure_depths` silently ignores unusable depths (Obsolete)

**Where:** old `RunManager.get_next_choices()` and `_is_treasure_slot()`

`treasure_depths` is no longer read. Treasure comes only from the post-boss
chain, so the old depth-range warning issue no longer applies.

### RG-15 — No automated generator test (Low, process)

**Where:** test suite (none)

**Issue:** The only checks are the headless boot and manual play. The sequence
logic is easy to regress when changing boss/treasure rules.

**Fix:** Keep a simulation approach as a project test scene, or extract the
schedule resolution into a pure helper and test it without doors. At minimum,
keep the matrix in [Testing the schedule](#7-testing-the-schedule) in the
pull-request checklist.
