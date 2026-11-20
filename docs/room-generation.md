# Run generation: how to use and configure

> **Out of date since 2026-11-20.** The room route changed: every room offers one
> combat and one elite door, an elite door skips `elite_skip` (3) depths ahead,
> and treasure only comes after the boss. The current route is in
> [Run generation](run-generation.md#current-route-since-2026-11-20). In this
> guide, `rooms_per_floor`, `post_boss_treasure_rooms` and the two overrides
> still apply; everything about periodic treasure, `treasure_depths`, random
> treasure and the weighted combat/elite roll describes the old generator and
> no longer happens. The settings table and precedence list below are updated.

> **Status:** the configurable floor generator is active in the current project.
> This is a usage guide, not an implementation plan.
>
> The scheduling logic was exercised in a temporary project copy for the
> default 10/5 case, 10/10, 3/2, two-treasure rooms, explicit depths, and a
> two-room post-boss treasure chain. All produced the expected sequences. The
> A current headless boot loads 17 room resources. Door traversal still benefits
> from an in-game smoke test after generator changes.

The generator builds a linear chain of rooms. A **floor** is one boss cycle:

```text
normal rooms → guaranteed treasure every N rooms → boss
             → post-boss treasure → next floor
```

The player still chooses between doors in normal slots. Guaranteed treasure,
boss, and post-boss treasure rooms control the **type** of the next slot; they
do not force one exact room scene.

---

## 1. Quick start

1. Open `Resources/Run/run_generation_config.tres` in the Godot FileSystem
   panel.
2. Select the resource and use the Inspector.
3. Change `rooms_per_floor` and `treasure_every_n_rooms`.
4. Save the resource with **Ctrl+S**.
5. Start a run from the hub.

Config changes are read when the next room is generated, so they apply on the
next room transition. Adding or removing room resources requires a game restart
because the room pool is scanned only in `RunManager._ready()`.

With the current defaults (`rooms_per_floor = 10`,
`treasure_every_n_rooms = 5`) the first floor is:

```text
1 N, 2 N, 3 N, 4 N, 5 T, 6 N, 7 N, 8 N, 9 N, 10 B, 11 T→

Entering the T→ door starts floor 2 at room 1.
```

`N` = normal weighted room, `T` = treasure, `B` = boss, `T→` = post-boss
treasure whose exit starts the next floor.

The resource currently contains only its script reference. That means the
script defaults apply. Once you edit and save it, the changed values are stored
in the `.tres`.

---

## 2. Where to edit

| What | Where |
| --- | --- |
| Floor length, treasure cadence, counts, overrides | `Resources/Run/run_generation_config.tres` (`RunGenerationConfig`) |
| Assignment of the config to the autoload | `Scenes/Managers/run_manager.tscn` → `generation` |
| Room pool | every `RoomData` `.tres`/`.res` under `Resources/Rooms/` |
| Treasure loot table and loot count | `Resources/Rooms/Treasure/01Treasure.tres` |
| Treasure scene and markers | `Scenes/Levels/Rooms/Treasure/01_treasure_room.tscn` |
| Boss resource | `Resources/Rooms/Boss/01Boss.tres` |
| Boss scene | `Scenes/Levels/Rooms/Boss/01_boss_room.tscn` |
| Reusable room template | `Scenes/Levels/Rooms/base_room.tscn` |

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

All fields live in `Scripts/Resources/run_generation_config.gd` and are edited
on `Resources/Run/run_generation_config.tres`.

| Field | Default | Range | Effect |
| --- | --- | --- | --- |
| `rooms_per_floor` | `10` | 2–100 | The boss depth. Also the depth a boss door jumps to. |
| `elite_skip` | `3` | 1–10 | Depths an elite door moves on (a combat door is always 1). If the skip would reach the boss, the boss is offered instead. |
| `treasure_every_n_rooms` | `5` | 0–100 | **Unused since 2026-11-20.** Was: guaranteed treasure at depths 5, 10, 15, … |
| `treasure_depths` | `[]` | int array | **Unused since 2026-11-20.** Was: exact room numbers for treasure slots. |
| `treasure_rooms_per_trigger` | `1` | 1–10 | **Unused since 2026-11-20.** Was: treasure rooms back-to-back per trigger. |
| `post_boss_treasure_rooms` | `1` | 1–10 | Number of treasure rooms placed back-to-back after the boss. The last one exits the floor. |
| `random_treasure_chance` | `0.0` | 0.0–0.5 | **Unused since 2026-11-20.** Was: chance of an extra treasure room. |
| `combat_room_chance`, `elite_room_chance` | `75`, `25` | int | **Unused since 2026-11-20.** Was: the weighted roll per door. |
| `boss_room_override` | `null` | `RoomData` | Force one boss resource. If empty, a random room with `room_type = BOSS` is chosen. |
| `post_boss_treasure_override` | `null` | `RoomData` | Force a special treasure room after the boss. If empty, a random `TREASURE` room is used. |

### `rooms_per_floor`

The boss is the room at this depth. It is also the number of room slots in the
floor before the post-boss treasure.

Examples:

- `10`: boss at room 10, post-boss treasure at room 11, then floor 2.
- `20`: boss at room 20, post-boss treasure at room 21, then floor 2.

The minimum is 2 because room 1 is always the run's opening room.

### `treasure_every_n_rooms`

This is the interval setting:

| Value | Guaranteed treasure rooms before the boss |
| --- | --- |
| `5` | 5, 10, 15, … |
| `10` | 10, 20, 30, … |
| `3` | 3, 6, 9, … |
| `0` | none (the post-boss treasure still appears) |

If a treasure interval lands on the boss depth, the boss wins. See
[Precedence](#4-precedence-and-room-numbers).

### `treasure_depths`

Use this when you want editable, specific locations instead of an interval:

```text
treasure_depths = [3, 7, 12]
```

This places treasure at depths 3, 7, and 12. The modulo interval is ignored
while the list is non-empty.

Notes:

- Room 1 is always the opening `COMBAT` room, so depth 1 is not a usable
  treasure slot.
- Depths at or beyond `rooms_per_floor` are overridden by the boss.
- The list is per floor; it applies again after the depth resets.

### `treasure_rooms_per_trigger`

How many treasure rooms are placed in a row at each trigger.

```text
treasure_every_n_rooms = 5
treasure_rooms_per_trigger = 2

Floor 1: ... 5 T, 6 T, 7 N ...
```

If the chain reaches the boss depth, the boss interrupts it. The post-boss
treasure chain is controlled separately.

### `post_boss_treasure_rooms`

How many treasure rooms are placed after the boss.

```text
post_boss_treasure_rooms = 2

... 10 B, 11 T, 12 T→ next floor
```

Only the last post-boss treasure gets the floor-exit door. The earlier ones link
to the next treasure room.

### `random_treasure_chance`

This is an additional roll for normal rooms, not the guaranteed cadence.

- `0.0`: exact schedule. Normal rooms roll 50% combat / 50% elite.
- `0.25`: 50% combat / 25% extra treasure / 25% elite. This restores the old
  50/25/25 mix.
- `0.5`: 50% combat / 50% extra treasure, no elite.

If an extra random treasure is rolled, it does **not** consume or move the next
guaranteed treasure slot. Players can therefore see more treasure rooms than the
interval alone suggests. Set `0.0` when the rule is "exactly every 5".

### Overrides

`boss_room_override` and `post_boss_treasure_override` are optional. They are
useful for a hand-authored boss or a special post-boss reward room.

The boss override must point to a `RoomData` whose `room_type` is `BOSS`.
Otherwise the generator does not recognize the room as a boss and will not start
the post-boss treasure chain. This is an open issue; see
[Issues and fixes](#9-issues-and-fixes).

The post-boss override should use `room_type = TREASURE` so the icon and pool
semantics stay consistent, although the floor-exit flag is runtime state.

---

## 4. Precedence and room numbers

`current_depth` is the room the player is currently in. Entering a door moves
it on by `RunManager.advance_depth()`: +1 for combat, +`elite_skip` for elite,
straight to `rooms_per_floor` for the boss (since 2026-11-20).

The generator resolves the next doors in this order:

1. **Leaving a boss** → guaranteed post-boss treasure.
2. **Leaving a post-boss treasure** → another post-boss treasure, or the floor
   exit (combat or elite on the next floor) if this was the last one.
3. **Next depth is the boss** (`current_depth + 1 >= rooms_per_floor`) → boss only.
4. **An elite skip would reach the boss** → combat or boss.
5. **Otherwise** → combat or elite.

The rest of this section and the next ones describe the old generator.

The order matters:

- The boss wins over a periodic/exact treasure slot at the same depth.
- The post-boss treasure is separate from the periodic cadence and always
  appears after the boss.
- The floor exit is attached to the final post-boss treasure, not to the boss
  room itself.

### Boss and treasure at the same depth

| `rooms_per_floor` | `treasure_every_n_rooms` | Result |
| --- | --- | --- |
| `10` | `5` | Treasure at 5; boss at 10; post-boss treasure at 11. |
| `10` | `10` | No periodic treasure before the boss; boss at 10; post-boss treasure at 11. |
| `10` | `3` | Treasure at 3, 6, 9; boss at 10; post-boss treasure at 11. |
| `11` | `10` | Treasure at 10; boss at 11; post-boss treasure at 12. |
| `20` | `5` | Treasure at 5, 10, 15; boss at 20; post-boss treasure at 21. |

If you want both a treasure at 10 and a boss at 10, you need to move one of
them: use `rooms_per_floor = 11`, use `treasure_depths = [5, 10]` with a boss at
11, or accept that the boss replaces the treasure at 10 and rely on the
post-boss treasure.

### Floor cadence

The interval is **per floor**, not per run. `increase_floor()` resets
`current_depth` to 1, so room 5 of floor 2 is a new treasure slot. This is the
normal floor-based behaviour. If you want a run-wide cadence, that requires a
separate counter that is not reset at the floor transition.

### How many doors appear

`BaseRoom` asks for `2` choices and activates one placed door per choice, up to
the number of `Door3D` children of `Doors` in the room.

- Normal slot: up to 2 doors.
- Boss slot: 1 door.
- Post-boss treasure: 1 door (the floor exit).
- Treasure slot: up to 2 doors, but there is currently only one `TREASURE`
  resource, so the generator returns 1 door.

The next-door type is decided before the door is entered. This is why the
post-boss treasure's exit can be marked as a floor exit while the player is
still in the treasure room.

---

## 5. Recipes

### Every 5 rooms, boss every 10 (current default)

```text
rooms_per_floor = 10
treasure_every_n_rooms = 5
treasure_depths = []
treasure_rooms_per_trigger = 1
post_boss_treasure_rooms = 1
random_treasure_chance = 0.0
```

```text
Floor 1: N N N N T N N N N B T→
Floor 2: N N N N T N N N N B T→
```

### Every 10 rooms, boss every 10

```text
rooms_per_floor = 10
treasure_every_n_rooms = 10
```

```text
Floor 1: N N N N N N N N N B T→
```

There is no periodic treasure before the boss because room 10 is the boss. The
post-boss treasure still appears. Use `rooms_per_floor = 11` if you want a
treasure at 10 and the boss at 11.

### Every 3 rooms, boss every 8

```text
rooms_per_floor = 8
treasure_every_n_rooms = 3
```

```text
Floor 1: N N T N N T N B T→
```

### Exact treasure locations

```text
rooms_per_floor = 10
treasure_depths = [3, 7]
treasure_every_n_rooms = 0
```

```text
Floor 1: N N T N N N T N N B T→
```

`treasure_depths` takes priority over the interval. Set the interval to `0` to
make it clear that the list is the source of truth.

### Two treasure rooms back-to-back

```text
rooms_per_floor = 10
treasure_every_n_rooms = 5
treasure_rooms_per_trigger = 2
```

```text
Floor 1: N N N N T T N N N B T→
```

### Two post-boss treasure rooms

```text
rooms_per_floor = 10
post_boss_treasure_rooms = 2
```

```text
Floor 1: ... 10 B, 11 T, 12 T→
```

### No periodic treasure

```text
treasure_every_n_rooms = 0
treasure_depths = []
```

```text
Floor 1: N N N N N N N N N B T→
```

The post-boss treasure is still guaranteed because
`post_boss_treasure_rooms` has a minimum of 1.

### Longer floors

```text
rooms_per_floor = 20
treasure_every_n_rooms = 5
```

```text
Floor 1: ... 5 T ... 10 T ... 15 T ... 20 B, 21 T→
```

### Special post-boss treasure room

1. Duplicate `Scenes/Levels/Rooms/Treasure/01_treasure_room.tscn`.
2. Rename it, for example `02_post_boss_treasure_room.tscn`.
3. Keep the root as `Node3D` with `base_room.gd`.
4. Keep a direct child `SpawnPoint`.
5. Keep `Doors` with one `Door1`. One exit is enough.
6. Add as many `ItemSpawnMarkers` as you want loot items.
7. Create a `.tres` under `Resources/Rooms/Treasure/` with
   `room_type = TREASURE`.
8. Set its `loot_table` and `loot_count`.
9. Assign it to `post_boss_treasure_override`.
10. Save both the resource and the config.

Do not place a `Door3D` manually. `BaseRoom` creates the post-boss exit after
the room clears.

### Custom loot amount

`RoomData` has:

```gdscript
@export var loot_table: Array[ItemData] = []
@export var loot_count: int = 1
@export_range(1, 5, 1) var loot_choice_count: int = 3

# Planned automatic pool; not usable until the registry pool is implemented.
@export var loot_tags: Array[StringName] = []
@export var loot_tags_match_all: bool = true
@export var loot_exclude_ids: Array[String] = []
```

`BaseRoom` handles loot by `RoomData.loot_mode`:

- `PICKUPS`: spawn up to `min(loot_count, item_spawners.size())` pickups.
- `CHEST`: spawn one `LootChest` at the first marker. The chest offers up to
  `loot_choice_count` distinct item choices and the player claims one.

The current treasure resource uses `CHEST`, has all 12 item resources in its
loot table, and defaults to three choices. Its single `ItemSpawn` marker is
enough for the chest. Changing `loot_count` does not change the chest's offers;
change `loot_choice_count` instead.

Each chest offer and room pickup is created through `ItemFactory.create()`, so
an item with `stat_rolls` gets its own per-instance values. See
[Inventory](inventory.md#per-instance-random-stats). Tag-based selection
(`loot_tags`) is scaffolded but currently errors because
`ItemRegistery.get_pool()` is a stub; use `loot_table`.

For a pickup-mode room, `loot_count` is capped by marker count. To spawn three
pickup items:

1. Open `01_treasure_room.tscn`.
2. Add three direct `Marker3D` children under `ItemSpawnMarkers`.
3. Set `loot_count = 3` on `01Treasure.tres` or on the post-boss override.
4. Check that the markers do not overlap and that the pickups have floor
   collision beneath them.

### Two treasure doors

The current pool has one `TREASURE` resource. A treasure slot asks for two
choices but receives one distinct room, so it creates one door.

To get two treasure doors:

1. Duplicate `01_treasure_room.tscn` and `01Treasure.tres`.
2. Give the new resource `room_type = TREASURE`.
3. Keep both resources under `Resources/Rooms/`.
4. Make sure each room scene has at least two doors under `Doors`.

The generator will return two distinct treasure resources when they exist.

### Custom amount: which field?

"Custom amount" can mean three different things:

| What you mean | Field |
| --- | --- |
| Number of rooms between treasures | `treasure_every_n_rooms` |
| Number of treasure rooms placed in a row | `treasure_rooms_per_trigger` or `post_boss_treasure_rooms` |
| Number of pickup-mode items | `RoomData.loot_count` plus enough `ItemSpawnMarkers` |
| Number of options offered by a chest | `RoomData.loot_choice_count` |

Use the first for "every 5/10/custom rooms", the second for multiple treasure
rooms, and the last two for reward quantity/choice.

---

## 6. Adding or changing room content

The room pool is folder-based. Any `.tres`/`.res` under `Resources/Rooms/` that
loads as `RoomData` is appended at startup. The current pool has 17 resources,
including the hub.

### Room scene contract

A run-room scene needs:

- a root `Node3D` with `base_room.gd`;
- a direct child `SpawnPoint` (`Marker3D`);
- a direct child `Doors` containing one or more `door_3d.tscn` instances;
- optionally `ItemSpawnMarkers` with `Marker3D` children;
- enemies as descendants if the room should wait for a clear.

`BaseRoom` handles enemy counting, loot, and activating the doors. Do not add a
second player, camera, UI or run manager.

`Scenes/Levels/Rooms/base_room.tscn` is a minimal template with a floor, two
doors, a spawn point, and one item marker.

### Adding a normal room

1. Duplicate an existing room scene.
2. Keep the root script and marker structure.
3. Add or remove enemies.
4. Create a `RoomData` under the matching `Resources/Rooms/` subfolder.
5. Set `room_name`, `room_type` and `room_scene`. (`reward_icon` is no longer
   shown anywhere; banners under the doors show the room type instead.)
6. For treasure or loot rooms, set `loot_table` and `loot_count`.
7. Restart the game session; `RunManager._ready()` rescans the folder. Starting
   a new run alone does not rescan the pool.

The boot log should show the new count:

```text
Loaded 14 rooms into the pool.
```

### Adding a boss

There is currently one `BOSS` resource. Either:

- add a boss enemy to `01_boss_room.tscn`; or
- duplicate the boss scene/resource and assign the new resource to
  `boss_room_override`.

The boss room has authored gargoyles plus the room's normal enemy spawns. There
is no unique boss character or terminal win condition yet; see
[Issues and fixes](#9-issues-and-fixes).

### Adding a treasure room

Follow the treasure section above. Remember:

- `room_type` must be `TREASURE` for normal treasure slots;
- at least two doors are needed for two choices;
- the number of item markers limits the loot count.

---

## 7. Testing the schedule

### Fast smoke test

Set the config to:

```text
rooms_per_floor = 3
treasure_every_n_rooms = 2
treasure_rooms_per_trigger = 1
post_boss_treasure_rooms = 1
random_treasure_chance = 0.0
```

Expected route:

```text
Floor 1: room 1 N, room 2 T, room 3 B,
         room 4 T→ next floor

Floor 2: room 1 N
```

Verify:

- room 2 is a treasure room;
- room 3 is the boss;
- the boss has one exit;
- the boss exit leads to a treasure room;
- the treasure room has one exit;
- entering that exit shows floor 2, room 1;
- floor 2 room 1 is not a boss.

Then restore the target values.

### Sequence matrix

`N` is a normal weighted room. The exact room scene is random; only the type is
guaranteed.

| `rooms_per_floor` | `treasure_every_n_rooms` | Amount | Expected floor 1 |
| --- | --- | --- | --- |
| 10 | 5 | 1 | `N N N N T N N N N B T→` |
| 10 | 10 | 1 | `N N N N N N N N N B T→` |
| 8 | 3 | 1 | `N N T N N T N B T→` |
| 10 | 0 | 1 | `N N N N N N N N N B T→` |
| 10 | 5 | 2 | `N N N N T T N N N B T→` |
| 10 | explicit `[3, 7]` | 1 | `N N T N N N T N N B T→` |
| 10 | 5 | 1, post-boss 2 | `... B T T→` |

After the floor exit, the same schedule should repeat on floor 2 with the depth
reset to 1.

### Manual run checklist

1. Start from the hub.
2. Watch the debug console (`§`) if you add a temporary log. Do not commit the
   log.
3. Confirm the sequence against the table.
4. Die with `R` and start a new run. Floor and depth should reset.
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
Loaded 17 rooms into the pool.
```

The headless check verifies parsing and room loading. It does not drive doors or
player movement, so the in-game smoke test is still required.

If this is a fresh clone without a `.godot` cache, let Godot import the project
once first (open it in the editor, or run
`godot --headless --editor --path . --quit`) before the boot check. Without the
import cache, the autoload UIDs may not resolve yet.

### What was verified

The scheduling functions were exercised in a temporary project copy for:

- default 10/5/1;
- 10/10/1;
- 3/2/1;
- `treasure_rooms_per_trigger = 2`;
- explicit `[3, 7]`;
- `post_boss_treasure_rooms = 2`.

All produced the expected sequences and floor exits. Actual door scene
interaction, loot pickup, and death/reset still require a manual pass.

---

## 8. Behaviour notes and limitations

### The cadence is per floor

Because `increase_floor()` resets `current_depth`, treasure intervals restart on
each floor. This is intentional for a floor-based run. A run-wide cadence would
need a separate `rooms_since_treasure` counter.

### The boss wins over a treasure slot

At the same depth, the boss replaces the periodic treasure. The post-boss
treasure still appears. Move the boss later or the treasure earlier if you need
both.

### Default normal rooms have no random treasure

`random_treasure_chance = 0.0` by default. Normal rooms are 50% combat and 50%
elite. Set `0.25` to restore the old 50/25/25 mix.

### Encounter population

Combat, elite, and boss room scenes have `EnemySpawnArea` nodes. `BaseRoom`
spawns `RunManager.current_depth * RunManager.current_floor` default enemies
(bats) in a room with at least one spawn area. Elite rooms additionally spawn
`maxi(1, floori(current_depth / 5.0)) * current_floor` extra enemies (ghosts, walking gargoyles). Selected
scenes also contain authored gargoyles; see [Enemies](enemies.md).

Gargoyle instances expose `counts_toward_room_clear` and
`despawn_when_room_cleared`. Non-counted gargoyles can remain active after the
counted encounters finish, or be removed automatically when the room clears.
The treasure room has no enemy spawn area and remains an enemy-free reward room.
The boss room is populated but does not have a unique boss character.

### The hub still has `base_room.gd`

`Scenes/Levels/hub.tscn` has `base_room.gd` on its root. `BaseRoom` now returns
early when `room_data == null`, so the hub does not run the run-generation path.
Removing the script from the hub would be cleaner, but it is currently guarded.

### No floor/room HUD

`current_floor` and `current_depth` are tracked but not displayed. Add a HUD
label if you want to verify the schedule without the console.

### Run progress is not saved

`current_floor`, `current_depth`, and transition flags live on the `RunManager`
autoload. Death calls `end_run()` and resets them. There is no resume. Extending
`SaveGame`/`GameData` is a separate feature.

### Changing the config mid-run

The generator reads the resource on each call. Changing it while a run is active
can produce a mixed schedule, especially if a treasure chain or boss transition
is in progress. Set the config before starting a run, or restart the run after
editing.

---

## 9. Issues and fixes

The requested scheduling is implemented. The core pieces are in place:

- `RunGenerationConfig` is assigned to `RunManager` and exposes the floor,
  treasure, and post-boss settings;
- `RunManager.get_next_choices()` handles boss, periodic treasure, post-boss
  treasure, and floor exits;
- `Door3D.is_floor_exit` replaces the old depth-based `is_final_door` check;
- `BaseRoom` passes the floor-exit flag to the spawned door;
- the hub guard prevents the hub from running the run-generation path;
- the scheduling matrix in [Testing the schedule](#7-testing-the-schedule)
  produced the expected sequences in a temporary simulation.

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

### RG-02 — `Door3D` logs a null target but continues (Medium, open)

**Where:** `Scripts/Utility/Generation/door_3d.gd:34-45`

**Issue:** The null-target path calls `push_error()` but does not return. It then
sets `is_active = false`, changes depth (or advances the floor), calls
`RunManager.request_room_change(null)`, and frees the door. `GameManager`
ignores a null room request, so the player can be left in a room with no exit.

**Fix:** Return before changing state:

```gdscript
if target_room_data == null:
    push_error("Door3D: no target room.")
    return
```

Optionally free the door or keep it inactive after the error, but do not mutate
floor/depth or request a null room.

### RG-03 — Unused `hub_room` variable (Low, open)

**Where:** `Scripts/Utility/Generation/door_3d.gd:5`

**Issue:** `@onready var hub_room: RoomData` is never read.

**Fix:** Delete the line.

### RG-04 — Comment typo `get_next_choises` (Low, open)

**Where:** `Scripts/Utility/Generation/run_manager.gd:25`

**Issue:** The comment spells the method `get_next_choises()`.

**Fix:** Change it to `get_next_choices()`.

### RG-05 — Duplicate-clear guard in `BaseRoom` (Fixed)

**Where:** `Scripts/Utility/Generation/base_room.gd:44`

`BaseRoom.on_room_cleared()` now returns when `is_cleared` is already true, so a
second call does not spawn a second set of loot or doors.

**Resolution:** The existing `is_cleared` flag is the one-shot guard.

### RG-06 — `generation` is dereferenced without a guard (Low, open)

**Where:** `Scripts/Utility/Generation/run_manager.gd:9`, used from line 76
onward

**Issue:** If the `generation` resource is removed or fails to load, the first
`get_next_choices()` call crashes on a null dereference.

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

**Where:** `Scripts/Utility/Generation/run_manager.gd:112-124` and
`Scripts/Resources/run_generation_config.gd:27`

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

### RG-08 — Only one treasure resource means one treasure door (Low, content)

**Where:** `Resources/Rooms/Treasure/01Treasure.tres`

**Issue:** `BaseRoom` asks for two choices, but `_pick_distinct()` can only
return the single `TREASURE` resource. Treasure slots therefore show one door.
This is not a crash, but it is less choice than normal rooms.

**Fix:** Add a second `TREASURE` room/resource. See
[Two treasure doors](#two-treasure-doors).

### RG-09 — Loot amount is capped by item markers (Medium, content)

**Where:** `Scenes/Levels/Rooms/Treasure/01_treasure_room.tscn` (one
`ItemSpawn`), `Resources/Rooms/Treasure/01Treasure.tres` (default `loot_count`)

**Issue:** Raising `RoomData.loot_count` above 1 has no effect because there is
only one `ItemSpawn` marker. This is the most likely reason "custom amount" does
not seem to work.

**Fix:** Add more `Marker3D` children under `ItemSpawnMarkers` and set
`loot_count` to the number of markers you want to use.

### RG-10 — No unique boss encounter or shop room (Medium content, open)

**Where:** `Scenes/Levels/Rooms/Boss/01_boss_room.tscn`,
`Scenes/Levels/Rooms/Elite/01_elite_room.tscn`,
`Scenes/Levels/Rooms/Elite/02_elite_room.tscn`

**Issue:** Boss and elite rooms now have normal enemy spawns, and selected rooms
contain authored gargoyles. There is still no dedicated boss character, unique
elite encounter system, or `SHOP` room resource/scene. The boss room is an
encounter, but not a distinct boss fight.

**Next step:** Add a distinct boss encounter and implement/register a shop room
if those systems are in scope. The current schedule itself is implemented.

### RG-11 — No floor/room HUD (Low, UX)

**Where:** HUD/UI scenes

**Issue:** The floor and depth are tracked but not visible. Testers have to use
the debug console.

**Fix:** Add a label bound to `RunManager.current_floor` and
`RunManager.current_depth`, or expose a `floor_changed` signal.

### RG-12 — Run progress is not saved (High known limitation, out of scope)

**Where:** `Scripts/Resources/save_game.gd`,
`Scripts/Resources/game_data.gd`, `Scripts/Resources/save_manager.gd`

**Issue:** `current_floor`, `current_depth`, `current_room`, and transition
flags are not in the save file. Death resets the run. There is no resume.

**Fix:** Extend `SaveGame`/`GameData` with floor, depth, and a serializable run
state, then restore `RunManager` after load. This is larger than the generation
feature and should be planned separately.

### RG-13 — Rooms without doors can trap the player (Low/Medium, content)

**Where:** `BaseRoom.on_room_cleared()` in
`Scripts/Utility/Generation/base_room.gd`

**Issue:** If a room resource points to a scene with no `Doors`, or fewer doors
than intended choices, no door (or fewer doors) is activated. There
is no warning. Empty rooms therefore clear and leave the player with nowhere to
go.

**Fix:** Validate content:

```gdscript
if doors.is_empty():
    push_error("BaseRoom: no Doors in " + name)
```

Add the check in `_ready()` or before activating doors. Keep at least one
`Door1` in every run room.

### RG-14 — `treasure_depths` silently ignores unusable depths (Low, config)

**Where:** `RunManager.get_next_choices()` and `_is_treasure_slot()`

**Issue:** Depth 1 is always the opening combat room, and depths at or beyond
`rooms_per_floor` are intercepted by the boss. A list value in those positions
does not produce a treasure room and does not warn.

**Fix:** Document the valid range (2 through `rooms_per_floor - 1`) and/or log a
warning when a configured depth is outside it.

### RG-15 — No automated generator test (Low, process)

**Where:** test suite (none)

**Issue:** The only checks are the headless boot and manual play. The sequence
logic is easy to regress when changing boss/treasure rules.

**Fix:** Keep the temporary simulation approach as a project test scene, or
extract the schedule resolution into a pure helper and test it without doors.
At minimum, keep the matrix in [Testing the schedule](#7-testing-the-schedule)
in the pull-request checklist.
