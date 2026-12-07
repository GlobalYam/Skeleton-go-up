# Adding a room

This is an editor workflow for adding a new run room. It uses the existing
`BaseRoom` script, door scene, enemy scenes, and `RoomData` resource; it does not
require writing a new script or editing an existing scene by hand.

> **Scope:** this guide changes scenes and resources only through the Godot
> editor. Do not add a second player, camera, UI, or run manager to a room. The
> game manager owns those, and `BaseRoom` supplies the rest at runtime.

Before starting, read [Run generation](../run-generation.md) for what the pool
actually selects and [Conventions](../conventions.md#room-content-contract) for the
contract in list form.

---

## 1. Decide what the room is for

Every `.tres` resource under `Resources/Rooms/` is scanned into the run pool at
startup. The pool is filtered by `room_type`.

The current run uses floors. `RunGenerationConfig.rooms_per_floor` is 10, so the
boss is room 10 of each floor. Each cleared normal room offers **one combat room
and one elite room**, in random door order. An elite room advances 3 depths, a
combat room advances 1. When an elite skip would land on the boss, the second
door offers the boss instead. Treasure is no longer on the normal door roll: it
comes after a boss.

| Type | Inspector value | Selected by the run? | Current content |
| --- | --- | --- | --- |
| `COMBAT` | `0` | Yes: the first room and one door choice every floor | Combat 01–11 |
| `TREASURE` | `1` | Only after a boss, as the post-boss reward room | Treasure 01 |
| `ELITE` | `2` | Yes: the other door choice every floor, skipping 3 depths | Elite 01–03 |
| `SHOP` | `3` | **No**; no code returns a `SHOP` room yet | None |
| `BOSS` | `4` | At depth 10 and every floor after it | Boss 01 |
| `HUB` | `5` | **No**; the hub is loaded directly | `Hub.tres` |
| `DEBUG` | `6` | **No**; only the debug room picker (`L`) can load it | `EnemyGallery.tres` |

Consequences for a new room:

- a new `COMBAT` room can appear as a run's first room or behind either door;
- a new `ELITE` room can appear from depth 2 onward;
- a new `BOSS` room can be chosen when the next depth would be 10 (or later floors);
- a new `TREASURE` room is only selected for the post-boss slot;
- a new `SHOP` room will never be selected until the roll changes;
- the hub is not a run room and must not be built from this workflow;
- a `DEBUG` room is only reachable through the debug picker, never a normal run.

There is no per-room weight, depth scaling on the room itself, or "never repeat"
filter beyond not leading straight back into the room you are in.
`RunManager.max_depth` is currently unused. See
[NP-039](../known-problems.md#np-039-boss-and-elite-rooms-lack-unique-encounters),
[NP-038](../known-problems.md#np-038-room-pool-is-runtime-scanned-and-includes-the-hub),
and [NP-048](../known-problems.md#np-048-room-pool-order-is-filesystem-dependent).

---

## 2. Choose names and paths

Use the existing numbering pattern:

| Thing | Example | Rule |
| --- | --- | --- |
| Scene | `Scenes/Levels/Rooms/Combat/12_combat_room.tscn` | Keep the type folder; the scene path is not scanned |
| Resource | `Resources/Rooms/Combat/12Combat.tres` | Must stay under `Resources/Rooms/` |
| `room_name` | `12Combat` | Unique label; keep it stable |
| Root node | `Room12` | Any name; the script matters, not the node name |

The next free combat number is **12**. Combat 01–11 already have scenes and
resources. Do not reuse an existing resource name.

The current resources contain one naming trap: `09Combat.tres` declares
`room_name = "10Combat"`, and `10Combat.tres` declares `room_name = "09Combat"`.
Do not copy that. Give the file and `room_name` the same number.

Use **FileSystem → Duplicate** rather than copying files in the OS. Godot then
keeps UIDs and resource references consistent.

---

## 3. Create the room scene

### Recommended: duplicate a working room

1. In the FileSystem dock, duplicate the closest existing scene:
   - a combat room with item markers: `Scenes/Levels/Rooms/Combat/07_combat_room.tscn`;
   - another combat room: `Scenes/Levels/Rooms/Combat/04_combat_room.tscn`;
   - treasure: `Scenes/Levels/Rooms/Treasure/01_treasure_room.tscn`;
   - elite or boss: the matching folder.
2. Rename the duplicate and move it into the right type folder.
3. Open it and replace the geometry, keeping the required nodes listed below.
4. If you duplicate a room with a `NavigationRegion3D`, rebake the navigation
   mesh after moving geometry.

Duplicating a scene does **not** create or update its `RoomData`; do that in
step 8.

### From scratch

1. **Scene → New Scene**.
2. Choose **Node3D** as the root and rename it (for example `Room12`).
3. In the Inspector, attach `res://Scripts/Utility/Generation/base_room.gd`.
   The script extends `Node`, so it can be attached to a `Node3D` root.
4. Save the scene under the matching `Scenes/Levels/Rooms/<Type>/` folder.

A root without `base_room.gd` causes `GameManager` to cast the room to
`BaseRoom` and fail. This is not optional.

---

## 4. Required node hierarchy

The names and parent relationships below are exact where noted. `BaseRoom` looks
up `Doors` and `ItemSpawnMarkers` as **direct children**, then counts only their
direct `DoorPortal` and `Marker3D` children. `EnemySpawnArea`, `KillPlane`,
`NavigationRegion3D`, and enemies can be anywhere under the room root.

```text
RoomRoot (Node3D, base_room.gd)
├── SpawnPoint (Marker3D)
├── Doors (Node3D)
│   ├── Door1 (door_portal.tscn)
│   │   └── RoomBanner...              # optional; shows where the door leads
│   └── Door2 (door_portal.tscn)
├── ItemSpawnMarkers (Node3D)          # optional for pickups; required for a chest
├── KillPlane (kill_plane.tscn)        # recommended; under the floor
├── EnemySpawnArea... (enemy_spawn_area.tscn)  # where enemies spawn; none = no spawned enemies
├── NavigationRegion3D                 # required for chasing enemies
│   ├── floor / walls / obstacles
│   └── NavigationMesh (baked)
└── Enemies...                         # optional; any descendant of class Enemy
```

Do **not** add:

- a player, camera, `GameUI`, or `RunManager`;
- a hub door;
- an `ItemPickup` for normal room loot (use markers and a loot config);
- a second `SpawnPoint` or a differently named spawn marker.

### EnemySpawnArea

- Instance `Scenes/Utility/Generation/enemy_spawn_area.tscn` (a 6 × 1 × 6 m box
  the editor shows) slightly above the floor, and scale the node to cover floor
  where enemies may appear. Use as many as the room needs; keep them away from
  `SpawnPoint`.
- When the room loads, `BaseRoom` spawns all its enemies at once, each at a
  random spot in a random area. A spot closer than `spawn_spacing` (1.5 m) to an
  earlier one is re-picked, up to 10 tries. Enemies fall to the floor from there.
- How many: regular enemies = depth × floor, each picked at random from
  `spawn_enemies` (bat, wizard, knight, rogue). Elite rooms add
  `max(1, depth / 5) × floor` extras from `elite_extra_enemies` (ghost, walking
  gargoyle). Boss rooms spawn half the usual regular enemies plus 4 elites per
  floor.
- Every boss room also spawns one Big Guy brute (`boss_enemy_scene`) on its `BossSpawnPoint`
  marker (a `Marker3D` directly under the room root; give each boss room one). Every 5
  floors it is the **big boss**, with extra scaling, ×10 health, ×2 size and reach,
  and more attack speed and velocity. With `big_boss_keeps_other_enemies` off, it is alone.
- A room without spawn areas spawns nothing from this system. Hand-placed enemies
  still count on top.
- Enemies, whether spawned or hand-placed, get `enemy_scaling` for
  `current_floor - 1`; the shared resource is `Resources/Run/enemy_scaling.tres`.

### KillPlane

- Instance `Scenes/Utility/Generation/kill_plane.tscn` and put it below the
  floor, under everything a character could fall off. The editor shows its box
  (100 × 2 × 100 m by default); scale the node to fit the room.
- Any character that falls into it (player, enemy or prop) loses all its health
  and dies the normal way, so a fallen enemy still counts toward clearing the
  room. It watches the Player and Enemy layers only; other bodies are ignored.
- Props are on the Enemy layer. They do not call `move_and_slide`, so they do not
  fall on their own today.

### SpawnPoint

- Type: `Marker3D`.
- Parent: the room root.
- Position: on the floor, facing into the room. The player is placed at the
  marker's position **and rotation**.
- Keep it away from doors and enemy spawn positions. A door activated while the
  player stands in it does not trigger until the player leaves and re-enters; see
  [NP-036](../known-problems.md#np-036-doors-activated-on-the-player-do-not-trigger-until-re-entered).
- If the marker is missing, the player is placed at `Vector3.ZERO`, which is
  usually inside geometry or outside the floor.

### Doors

- Type: `Node3D`, direct child of the room root.
- Add **two** instances of `Scenes/Utility/Generation/door_portal.tscn` named
  `Door1` and `Door2` for a normal two-choice room. `Door1` gets the first choice.
  The boss room uses one door because it has one next room.
- Each door is an `Area3D` with a visible door asset, bars, a trigger and a debug
  plane. The door asset is visible in game; only the debug plane appears when the
  debug menu is open. Its origin is the bottom middle, so put it on the floor in
  the doorway; the plane faces the door's Z axis.
- Resize by **scaling the `DoorPortal` node**: the door asset, bars, trigger and
  debug plane are children and scale together. The trigger and plane are fitted
  to the door asset's opening in `door_portal.tscn`.
- The doors do nothing until the room is cleared. `BaseRoom` then gives each door
  one room, capped by the number of choices; a door without a room stays
  inactive.
- To show where a door leads, add `Scenes/Utility/Generation/room_banner.tscn`
  instances as children of the door and place them by hand. In game they start
  as a plain banner rolled up on its rod. When the room is cleared, each one is
  swapped for the banner of the room type behind the door (combat, challenge for
  elite, treasure, boss), which starts rolled up and unrolls (the model's
  `open_anim_`, 0.75 s). A door without banners gives no hint.
- Combat 05 currently has only one door; that is a content bug, not the pattern
  to copy ([NP-006](../known-problems.md#np-006-combat-room-05-has-only-one-door)).

### ItemSpawnMarkers (optional)

- Type: `Node3D`, direct child of the room root.
- Each direct `Marker3D` child is one possible loot position.
- Position markers on the floor, clear of walls. The pickup is instantiated at
  the marker's origin; its model may have its own offset.
- `loot_count` on the `RoomData` is capped by the number of markers.
- A `CHEST` room needs only one marker; the chest uses the first.
- A room with a non-empty loot config but no markers spawns nothing, and a chest
  with no marker logs an error.

---

## 5. Build geometry and collision

- The player is a `CharacterBody3D` with gravity. The floor needs collision, not
  just a visible mesh. `CSGBox3D` with **Use Collision** enabled works, as in the
  existing rooms; `StaticBody3D` + `CollisionShape3D` also works.
- Keep walls and large props as collision so the player cannot leave the room.
- For a pot, place `Scenes/Characters/Props/pot_0X_prop.tscn`, which can be broken,
  rather than the decorative asset scene.
- Do not use the enemy layer for world geometry. World geometry stays on layer 1
  (`World`).
- The camera is isometric and follows from above. Avoid ceilings and tall props
  that block the view between the camera and the player.
- The game manager owns the directional light. Room-specific lights are allowed,
  but do not add another directional light that changes the whole scene.
- Existing rooms use `Assets/Materials/` and modular dungeon scenes. Reuse them;
  do not create a one-off art pipeline for a test room.

The player spawns with the room's `SpawnPoint` transform, so test the first few
steps in each direction. A spawn point facing a wall is a common mistake.

---

## 6. Add enemies and navigation

Every current run room with enemies has at least one `EnemySpawnArea`, so rooms no
longer clear instantly just because they have no hand-placed enemy. Several rooms
(including Combat 04, 07, 08 and Elite 02) also contain hand-placed enemies or
gargoyle variants.

### Place an enemy

1. Instance `Scenes/Characters/Enemies/bat_enemy.tscn` under the room root or
   under a grouping node.
2. Position it above the floor, inside the navigation mesh.
3. Confirm the instanced root is of class `Enemy` (the scene root script) and
   exposes the `killed` signal. A plain `Node3D` with the bat model is ignored.
4. Place all enemies **in the scene**. Enemies spawned after `_ready()` are not
   counted; see
   [NP-042](../known-problems.md#np-042-enemies-added-after-room-ready-are-not-counted).
5. Set `counts_toward_room_clear` off only for an enemy that should not block the
   clear; set `despawn_when_room_cleared` to remove it when the room clears.

The ghost, wizard, knight, rogue, walking gargoyle and wild-card scenes exist
under `Scenes/Characters/Enemies/`. They use the same `Enemy` class and kill
signal, so they are countable. Balance them before adding one to a run room.

### Bake navigation

A chasing enemy needs a navigation mesh. Every current combat, elite and boss
room contains a `NavigationRegion3D`.

1. Add a `NavigationRegion3D` to the room.
2. Put the floor, walls, and obstacles that should shape the path under it, or
   configure the region's geometry source to include them.
3. Select the region. In the Inspector, create a new `NavigationMesh` resource.
4. Set the agent radius/height if the defaults do not fit the enemy; the small
   enemies use the defaults.
5. Click **Bake NavigationMesh** (toolbar or Inspector, depending on the editor
   layout).
6. Save the scene. The baked mesh is stored in the scene; moving geometry after a
   bake requires another bake.

Without a baked mesh, `EnemyCombatPursue` gets no useful next path point and the
enemy stands still (`choose_point_in_range` has no ground to snap to). See
[NP-024](../known-problems.md#np-024-enemy-windup-can-spam-look-at-errors).

### Room clear rules

- `BaseRoom._ready()` spawns its `EnemySpawnArea` enemies, then counts every
  descendant of class `Enemy` whose `counts_toward_room_clear` is on, and connects
  each `killed` signal.
- Zero counted enemies clears the room immediately, including before the player
  sees it. This is why the treasure room is cleared on entry.
- When the last counted enemy dies, the room spawns loot and then sets up doors.
- An enemy added later is not counted.
- A room with no doors traps the player after the clear.
- `combat_tokens` (default 2) lets that many enemies chase directly; the rest
  circle. Elites get a token first. This is behaviour, not a clear rule.

For a combat test, place at least one bat and two doors.

---

## 7. Loot (optional)

Loot is data-driven, not placed by hand:

1. Add `ItemSpawnMarkers` and at least one `Marker3D` for the reward spawn. A
   chest uses one marker; pickup mode uses one per item it may spawn.
2. Create or edit the room's `RoomData` resource.
3. Set `loot_tags` (preferred) or put item resources into `loot_table`.
4. Choose `loot_mode`: `PICKUPS` uses `loot_count`; `CHEST` uses
   `loot_choice_count`.

`BaseRoom._spawn_room_loot()` runs on room clear and asks
`ItemFactory.pick_room_items()` for the items:

- a non-empty `loot_tags` uses `ItemRegistery.pick_weighted()` and **ignores**
  `loot_table`;
- `loot_tags_match_all` (default true) requires every listed tag;
- `loot_exclude_ids` removes specific IDs;
- `loot_weight` on each item controls its chance; `0` excludes it;
- empty player slots are preferred, except weapons, so weapons stay rare;
- when every pool slot is full, one offer is forced to a hat because hats stack;
- in `PICKUPS` mode it spawns at most `min(loot_count, marker_count)` items;
- in `CHEST` mode it creates a `LootChest` with up to `loot_choice_count`
  distinct offers at the first marker; the player selects one;
- chest offers and pickups are created through `ItemFactory.create()`, so any
  `stat_rolls` on the item become per-instance values;
- no loot config returns silently now (the old "Loot table is empty!" warning is
  gone);
- a configured pool that returns nothing logs a warning;
- a missing `RoomData` logs "RoomData is missing!" and spawns nothing;
- a `CHEST` room with no marker logs an error.

The current treasure room uses `CHEST` mode, `loot_tags = ["treasure"]`, and the
default three choices. It appears after the boss. One marker is sufficient. For
pickup mode, add markers and raise `loot_count` to spawn more items.

The explicit `loot_table` still works, but tags win when both are set. Loot
belongs to the room resource, not the scene. A copy of a scene with the same
`RoomData` uses the same table. Conversely, a new resource can point at an old
scene with different loot.

---

## 8. Create the RoomData resource

1. In the FileSystem dock, right-click `Resources/Rooms/<Type>/`.
2. Choose **Create New → Resource…** and search for `RoomData`.
   If the class is not listed, duplicate an existing room `.tres` instead.
3. Save it as `<Name>.tres`, for example `12Combat.tres`.
4. Set the exported fields in the Inspector:

| Field | What to set |
| --- | --- |
| `room_name` | Unique name, matching the file (`12Combat`) |
| `room_type` | The enum value from step 1 (`COMBAT` = 0, `TREASURE` = 1, `ELITE` = 2, `SHOP` = 3, `BOSS` = 4, `HUB` = 5, `DEBUG` = 6) |
| `room_scene` | Drag the room scene from FileSystem into this field |
| `reward_icon` | Preview picture only in the debug room picker; not shown in normal play |
| `loot_mode` | `PICKUPS` (0) or `CHEST` (1). Default `PICKUPS` |
| `loot_choice_count` | Number of chest offers in `CHEST` mode, 1–5, default 3 |
| `loot_table` | Optional explicit `ItemData` array; ignored when `loot_tags` is non-empty |
| `loot_count` | Number of items to spawn in `PICKUPS` mode, capped by markers; default 1 |
| `loot_tags` | Tags for the automatic pool (preferred) |
| `loot_tags_match_all` | True = every tag must match; false = any tag |
| `loot_exclude_ids` | Item IDs the pool must not offer |

The existing `01Combat.tres` leaves `room_type` at its default of `COMBAT` (0).
The treasure resource sets `room_type = 1` and `loot_mode = 1`, elite `= 2`,
boss `= 4`, hub `= 5`, and the enemy gallery `= 6`.

Save the resource. It is picked up by the recursive scan at the next boot; no
list needs editing. The `room_pool` array exported on `run_manager.tscn` is
cleared and rebuilt at startup, so editing it does nothing. See
[NP-038](../known-problems.md#np-038-room-pool-is-runtime-scanned-and-includes-the-hub).

---

## 9. Test the room

Run the **full game**, not the room scene alone. A standalone room has no
`room_data` assigned by `GameManager`, so loot does not spawn and the run state is
not representative.

1. Save the scene and resource.
2. Run `godot --headless --path . --quit-after 5` from the repository root. The
   boot log should show one more room than before:
   `Loaded 19 rooms into the pool.` (18 before your room).
3. Press **F5**, click **Play Game**, and use debug menu **0** then **L** to load
   the room directly. The debug picker loads a room without changing depth or
   floor, and can change the floor it previews.
   - a new combat room can also be the first room of a run;
   - elite rooms need a few doors;
   - the boss room needs depth 10;
   - a treasure room only appears after a boss.
4. In the room, check:
   - the player starts at `SpawnPoint`, not at the origin or inside a wall;
   - the player faces into the room and can walk in every direction;
   - the floor has collision and the player does not fall through;
   - the camera still frames the room;
   - enemies spawn, chase and can be killed;
   - the room does not clear while a counted enemy is alive;
   - doors appear at both markers after the clear and are enterable;
   - loot appears at the item markers (if configured);
   - the debug console shows no new `look_at`, navigation, or null errors.
5. Walk through a door and confirm the next room loads and depth increases. On
   later floors, confirm scaling and the big boss.

`R` kills the player and reloads the last save; it is the fastest way to leave a
bad test run. The run itself is not saved.

### If the room never appears

| Symptom | Check |
| --- | --- |
| Room count did not increase | Resource is outside `Resources/Rooms/`, is not a `.tres`/`.res`, or is not a `RoomData` |
| Count increased, room never selected | `room_type` is `SHOP`, `HUB`, or `DEBUG` (never rolled), or `room_scene` is empty |
| Treasure room never appears | It is now post-boss only; clear the boss or use debug `L` |
| Room selected, player at origin | Root has no direct `SpawnPoint` |
| Player falls through the floor | Floor has no collision |
| Room clears instantly | No counted `Enemy` descendants; spawn areas may be missing, or `counts_toward_room_clear` is off |
| No doors | No `Doors` node or no direct `DoorPortal` children |
| One door only | Only one door, or one of the choices returned null |
| Door does not trigger | Player was already standing in it when the room cleared; move the spawn or the door; see NP-036 |
| Enemy stands still | Navigation missing, not baked, or geometry not included in the bake |
| Loot never spawns | No `ItemSpawnMarkers`, no loot tags/table, or `loot_count = 0` |
| Chest is empty | No item matches the tags, all weights are 0, or every candidate is excluded |
| Loot is always the same | The pool has one item, or the table has one entry |
| `look_at` errors every frame | Navigation target coincides with the enemy; check the bake and marker positions |

---

## 10. Checklist

- [ ] Scene saved under `Scenes/Levels/Rooms/<Type>/`.
- [ ] Root is `Node3D` with `base_room.gd`.
- [ ] Direct child `SpawnPoint` on the floor, facing into the room.
- [ ] Direct child `Doors` with two `door_portal.tscn` instances, sized with the portal's scale.
- [ ] `room_size` (Small / Medium / Large) set on the root for combat and elite rooms: doors pick rooms by it, from the enemy count. Unset means Medium.
- [ ] Optional direct child `ItemSpawnMarkers` with one marker per loot item (one for a chest).
- [ ] Floor and walls have collision.
- [ ] Every enemy is present before the scene loads and is class `Enemy`.
- [ ] A baked `NavigationRegion3D` covers every chasing enemy's floor.
- [ ] `RoomData` saved under `Resources/Rooms/` with a unique `room_name`.
- [ ] `room_type` matches the intended roll.
- [ ] `room_scene` points at the new scene.
- [ ] Loot set with tags (preferred) or `loot_table`; mode and counts match.
- [ ] Headless boot count increased by one (`18` → `19` rooms).
- [ ] Full-run test passed; no new console errors.

---

## Known traps

- **The root script is mandatory.** Without `base_room.gd`, `GameManager` cannot
  cast the scene and the room fails.
- **`Doors` and `ItemSpawnMarkers` must be direct children.** Their children must
  be direct `DoorPortal` / `Marker3D` nodes; nesting a marker one node deeper
  silently drops it.
- **A room with no doors traps the player after the clear.**
- **Zero counted enemies clears the room instantly.** An intended combat room
  needs at least one counted enemy, from a spawn area or placed by hand.
- **Enemies added after `_ready()` do not count** toward the clear.
- **A `CHEST` room with no marker errors and spawns no chest.** One marker is
  enough; position it on the floor.
- **Tags override `loot_table`.** If `loot_tags` is non-empty, the explicit table
  is ignored.
- **`room_name` should match the file.** `09Combat.tres` / `10Combat.tres` are
  swapped today; do not copy that.
- **Room scan order is filesystem-dependent** ([NP-048](../known-problems.md#np-048-room-pool-order-is-filesystem-dependent)).
- **A door triggered while the player stands in it waits until re-entry**
  ([NP-036](../known-problems.md#np-036-doors-activated-on-the-player-do-not-trigger-until-re-entered)).
- **A combat room with only one door is a current content bug**
  ([NP-006](../known-problems.md#np-006-combat-room-05-has-only-one-door)).
- **Boss rooms are no longer empty.** They spawn scaled regulars and elites, and
  a big boss every 5 floors; expect a much longer clear than an old boss test.

*China #1*
