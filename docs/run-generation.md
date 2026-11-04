# Run generation

Run generation decides which room appears next, how many doors the player can
choose from, and when the boss appears. It works, but the content pool is
incomplete: most rooms are empty, the boss is empty, and the boss repeats
forever.

---

## The room pool

`RunManager` is an autoload. On `_ready()` it calls:

```text
_load_rooms_from_path("res://Resources/Rooms/")
```

That function clears `room_pool` and recursively scans the folder. Every `.tres`
or `.res` file whose loaded resource `is RoomData` is appended to the pool. In
an exported game the folder holds `name.tres.remap` files instead (Godot converts
resources on export), so the scan drops the `.remap` ending before checking the
name; `ItemRegistery` does the same for items. Without that, an exported build
has no rooms and the hub door cannot start a run. It
does not read a hand-authored list. The exported `room_pool` array serialized in
`Scenes/Managers/run_manager.tscn` is overwritten at startup.

At the current commit the scan finds **11 resources**:

| Resource | Type | Room scene | Enemies | Door markers | Item markers | Loot table |
| --- | --- | --- | --- | --- | --- | --- |
| `Resources/Rooms/Boss/01Boss.tres` | Boss | `01_boss_room.tscn` | 0 | 2 | 0 | empty |
| `Resources/Rooms/Combat/01Combat.tres` | Combat | `01_combat_room.tscn` | 0 | 2 | 0 | empty |
| `Resources/Rooms/Combat/02Combat.tres` | Combat | `02_combat_room.tscn` | 0 | 2 | 0 | empty |
| `Resources/Rooms/Combat/03Combat.tres` | Combat | `03_combat_room.tscn` | 0 | 2 | 0 | empty |
| `Resources/Rooms/Combat/04Combat.tres` | Combat | `04_combat_room.tscn` | 1 bat | 2 | 0 | empty |
| `Resources/Rooms/Combat/05Combat.tres` | Combat | `05_combat_room.tscn` | 1 bat | **1** | 0 | empty |
| `Resources/Rooms/Combat/06Combat.tres` | Combat | `06_combat_room.tscn` | 1 bat | 2 | 0 | empty |
| `Resources/Rooms/Elite/01Elite.tres` | Elite | `01_elite_room.tscn` | 0 | 2 | 0 | empty |
| `Resources/Rooms/Elite/02Elite.tres` | Elite | `02_elite_room.tscn` | 0 | 2 | 0 | empty |
| `Resources/Rooms/Treasure/01Treasure.tres` | Treasure | `01_treasure_room.tscn` | 0 | 2 | 1 | 11 items |
| `Resources/Rooms/Hub/Hub.tres` | Hub | `hub.tscn` | 0 | hub door | 0 | empty |

`Scenes/Levels/Rooms/Combat/07_combat_room.tscn` exists and has a `BaseRoom`
script, two door markers, a spawn point, and one item marker, but there is no
`Resources/Rooms/Combat/07Combat.tres`. The scene is therefore **not in the
pool** and cannot be reached in normal play. See
[NP-008](known-problems.md#np-008-combat-room-07-is-unreachable).

The hub resource is scanned into the pool but its type (`HUB`) is never returned
by the weighted roll, so it is not a run room. The hub is loaded directly as a
child of `GameManager`.

The scan order is filesystem-dependent. It does not affect play because all room
choices are random, but it makes log output and debugging order unstable.

---

## Starting a run

The hub's `Door3D` has `is_hub_door = true`. When the player enters it,
`RunManager.start_new_run()` runs:

1. `current_depth = 1`.
2. `is_run_active = true`.
3. All `RoomData` resources with type `COMBAT` are collected.
4. One is chosen with `pick_random()` and requested.

The first room is therefore random among **all six combat resources**, including
the three empty ones. The hub door's `starting_room_data` (`01Combat.tres`) only
supplies the door icon; it is ignored by `start_new_run()`.

`GameManager` receives `room_change_requested`, frees the old level and item
pickups, instantiates the room, assigns `room_data`, adds it, and moves the
player to the room's `SpawnPoint`.

---

## Depth

`current_depth` starts at **1**. Entering a run door increments it before the
next room is requested:

```text
Door entered → current_depth += 1 → request target room
```

The target room was already chosen when the previous room was cleared. That
choice was based on `next_depth = current_depth + 1` at the time the doors were
spawned.

### Boss threshold

`get_next_choices()` checks:

```text
if next_depth >= max_depth:
    return [a random BOSS room]
```

With the default `max_depth = 10`:

| Current room depth | Next target | Result |
| --- | --- | --- |
| 1–8 | 2–9 | Weighted combat / treasure / elite |
| 9 | 10 | Boss |
| 10 | 11 | Boss again |
| 11+ | 12+ | Boss again, forever |

The boss appears at depth 10 as intended, but nothing stops the run afterward.
`Door3D.is_final_door` is set when a door is created while
`current_depth == max_depth`, but no code reads that flag. There is no victory
check and no return to the hub. See
[NP-002](known-problems.md#np-002-boss-repeats-forever-and-there-is-no-win-state).

---

## Weighted room choice

For every non-boss choice, `_roll_weighted_type()` rolls `randf()`:

| Roll | Room type | Probability |
| --- | --- | --- |
| `< 0.50` | `COMBAT` | 50% |
| `0.50 – 0.75` | `TREASURE` | 25% |
| `>= 0.75` | `ELITE` | 25% |

The `depth` argument is only used for a `depth < 1` branch that cannot occur in
the current flow (`current_depth` starts at 1, so `next_depth` is at least 2).
There is **no depth scaling**: enemy stats, room weights, loot, and room
difficulty do not change with depth. Depth only controls when the boss is
requested.

`get_next_choices(count = 2)` then:

1. Rolls a type.
2. Collects all rooms of that type.
3. Picks one at random.
4. Adds it if it is not already in the result.
5. Repeats up to 20 attempts or until it has `count` choices.

If the selected type has only one room and it is rolled twice, the duplicate is
discarded and the loop can return fewer than two choices. Treasure has exactly
one room, so two treasure rolls in a row (6.25% of a two-choice pair) produce a
single door. The loop does not fall back to another type. This is recorded as
[NP-007](known-problems.md#np-007-room-choice-can-return-fewer-than-two-options).

There is no immediate-repeat filter: the same room can appear on consecutive
depths. `previous_room` is declared but never used.

---

## Doors

Doors are `Door3D` planes placed by hand under each room's `Doors` node. They
are inactive until the room is cleared. `BaseRoom.on_room_cleared()` then
requests two choices and hands them out in child order:

```text
for i in min(choices, doors):
    doors[i].setup_door(choice i)       # activates the door
    show the RoomBanners under doors[i] as choice i's room type
```

Consequences:

- The number of usable doors is `min(number_of_choices, number_of_doors)`. A
  door without a choice stays inactive and its banners stay plain and rolled up.
- Combat room 05 has only **one** door, so it can only ever show one of
  the two choices. See
  [NP-006](known-problems.md#np-006-combat-room-05-has-only-one-door-marker).
- The boss branch returns one choice, so one boss door is expected.
- If a room has zero doors and clears, the player is trapped with no exit. No
  current room has zero doors.
- If `room_scene` is null, `GameManager` cannot instantiate it. No current
  resource has this problem.

`Door3D` details:

- It is an `Area3D` that reacts to a body in the `player` group, placed by hand
  in the room as a flat plane. The plane is invisible in game unless the debug
  menu is open.
- It is inactive until `setup_door(data)` stores the target and activates it.
- The door shows nothing about its target. `RoomBanner`s placed under it show
  the room type once the room is cleared.
- On entry it asks `RunManager` for the target room.
- The hub door calls `start_new_run()`.

The room chooses the target **before** the player enters the door. The depth
increment happens on entry, not on room clear.

---

## Enemy spawns

`BaseRoom._ready()` spawns enemies in the room's `EnemySpawnArea`s before it
counts enemies, all at once:

- bats = `current_depth × current_floor`;
- elite rooms also get ghosts = `floor(current_depth / 5) × current_floor`.

Depth restarts at 1 on every floor, so the floor multiplier keeps later floors
harder. Rooms without spawn areas spawn nothing. See the EnemySpawnArea section
of the [adding rooms guide](guides/adding-rooms.md).

## Room clearing

`BaseRoom._ready()` finds enemies with:

```text
find_children("*", "Enemy", true, false)
```

This is a recursive type search for the `Enemy` class. It:

- counts the results;
- connects each enemy's `killed` signal to `on_enemy_killed`;
- clears the room immediately if the count is zero.

`on_enemy_killed()` decrements `enemies_remaining` and clears at zero. It does
not check which enemy died, so duplicate signals can decrement twice. In
practice each enemy emits `killed` once in `EnemyDeath.enter()`.

An enemy that is **added to the room after `BaseRoom._ready()`** is not counted
and is not connected. An enemy that is not a class `Enemy` (for example, a
plain `CharacterBody3D` with the script attached but without the class, or a
node of another type) is ignored, and the room will clear as if it were empty.

Current rooms:

| Room | Behaviour on entry |
| --- | --- |
| Combat 04 | One bat; doors after the bat dies |
| Combat 05 | One bat; one door after the bat dies |
| Combat 06 | One bat; doors after the bat dies |
| Combat 01–03 | No enemies → clear immediately |
| Elite 01–02 | No enemies → clear immediately |
| Treasure 01 | No enemies → clear immediately; loot spawns immediately |
| Boss 01 | No enemies → clear immediately; boss door spawns immediately |

This is why most of a run is walking through empty rooms and picking doors. See
[NP-003](known-problems.md#np-003-most-run-rooms-are-empty).

---

## Loot

Loot is spawned by `BaseRoom.on_room_cleared()`, not by enemies. Enemy death
gives cash only; it does not roll a drop.

`_spawn_room_loot()`:

1. Returns if `room_data` is null.
2. Returns if `loot_table` is empty.
3. For `i` from 0 to `min(loot_count, item_spawners.size()) - 1`:
   - picks a random item from `loot_table` **with replacement**;
   - instantiates `item_pickup.tscn`;
   - assigns `item_data`;
   - adds it under item marker `i`.

Consequences:

- Only the treasure room has a non-empty loot table.
- `loot_count` defaults to 1, and the treasure room has one item marker, so it
  spawns exactly **one** random item from its 11 entries.
- The 11-entry table creates an expectation of more loot than the scene can
  support. Increasing `loot_count` alone does nothing beyond the marker count.
- Duplicate picks are possible when multiple markers exist.
- If `loot_table` is empty, the debug log says "Loot table is empty!" and no
  pickup appears. On a normal launch the debug console is hidden, so the player
  sees nothing.
- Combat rooms have empty loot tables, so they never drop items.
- The treasure loot table does not include the two ring resources. Rings are not
  obtainable anywhere in normal play.

The treasure table contains 11 items: axe, sword, helmet, glasses, chestplate,
belt, skirt, shoes, boots, bottle, and can. The hub has **12** pickups: those
same 11 plus the Hat. The two ring resources (`id` 4 and 5) exist only in
`Resources/Items/Rings/`.

---

## Reproduced run behaviour

A headless run of `game_manager.tscn` with the real `RunManager` produced this
sequence. Enemies were killed programmatically to clear rooms; doors were
entered programmatically.

| Depth | Room | Enemies | Doors | Choices |
| --- | --- | --- | --- | --- |
| 1 | `01Combat` | 0 | 2 | `01Combat`, `02Elite` |
| 2 | `01Combat` | 0 | 2 | `02Combat`, `01Elite` |
| 3 | `02Combat` | 0 | 2 | `01Treasure`, `02Combat` |
| 4 | `01Treasure` | 0 | 2 | `01Elite`, `01Combat` |
| 5 | `01Elite` | 0 | 2 | `02Elite`, `01Elite` |
| 6 | `02Elite` | 0 | 2 | `02Combat`, `01Treasure` |
| 7 | `02Combat` | 0 | 2 | `03Combat`, `05Combat` |
| 8 | `03Combat` | 0 | 2 | `05Combat`, `01Elite` |
| 9 | `05Combat` | 1 | **1** | `01Boss` |
| 10 | `01Boss` | 0 | 1 | `01Boss` |
| 11 | `01Boss` | 0 | 1 | `01Boss` |
| 12+ | `01Boss` | 0 | 1 | `01Boss` |

This demonstrates the two most important run defects directly: empty rooms are
common, and the boss repeats indefinitely.

---

## Rules for changing run generation

- The room pool is the folder, not the inspector array. Add a `RoomData` under
  `Resources/Rooms/` to make a room eligible.
- `room_type` must match the intended roll. Combat resources omit the field and
  therefore use the default `COMBAT` (enum value 0).
- Non-boss rooms need at least two doors to show two choices. One door silently
  limits the choice.
- Add `ItemSpawnMarkers` and set `loot_count` if the room should spawn loot.
  `loot_count` is capped by the number of item markers.
- Add a `NavigationRegion3D` with a baked navigation mesh if the room contains
  chasing enemies.
- Add enemies as descendants of class `Enemy`; they are counted recursively.
- Keep `SpawnPoint` as a direct child of the room root.
- The boss branch assumes at least one `BOSS` resource exists. Deleting the boss
  resource makes `pick_random()` return null and breaks door setup.
- The hub is special: it is loaded directly by `GameManager`, not selected from
  the pool. Changing `Hub.tres` does not change which scene the game starts in.

For the complete editor workflow, see [Adding a room](guides/adding-rooms.md).

*China #1*
