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
startup. The pool is filtered by `room_type`:

| Type | Inspector value | Selected by the run? | Current content |
| --- | --- | --- | --- |
| `COMBAT` | `0` | Yes, including the first room and ~50% of choices | Combat 01–06 (only 04–06 have a bat) |
| `TREASURE` | `1` | Yes, ~25% of choices | Treasure 01 (one random item) |
| `ELITE` | `2` | Yes, ~25% of choices | Elite 01–02 (both empty) |
| `SHOP` | `3` | **No**; the weighted roll never returns it | None |
| `BOSS` | `4` | Only when `next_depth >= max_depth` (depth 10+) | Boss 01 (empty, repeats) |
| `HUB` | `5` | **No**; the hub is loaded directly | `Hub.tres` |

Consequences for a new room:

- a new `COMBAT` room can appear as a run's first room;
- a new `ELITE` or `TREASURE` room can appear from depth 2 onward;
- a new `BOSS` room is only chosen at depth 10 or later;
- a new `SHOP` room will never be selected until the roll changes;
- the hub is not a run room and must not be built from this workflow.

There is no depth scaling, weighting per room, or "never repeat" filter. See
[NP-003](../known-problems.md#np-003-most-run-rooms-are-empty),
[NP-007](../known-problems.md#np-007-room-choice-can-return-fewer-than-two-options),
and [NP-039](../known-problems.md#np-039-boss-elite-and-shop-rooms-have-no-encounters).

---

## 2. Choose names and paths

Use the existing numbering pattern:

| Thing | Example | Rule |
| --- | --- | --- |
| Scene | `Scenes/Levels/Rooms/Combat/08_combat_room.tscn` | Keep the type folder; the scene path is not scanned |
| Resource | `Resources/Rooms/Combat/08Combat.tres` | Must stay under `Resources/Rooms/` |
| `room_name` | `08Combat` | Unique label used by the hub light check; keep it stable |
| Root node | `Room08` | Any name; the script matters, not the node name |

Combat scene `07_combat_room.tscn` already exists but has no `.tres`, so it is
unreachable. Either create `07Combat.tres` for it or start a new scene at `08`.
Do not reuse the name of an existing resource.

Use **FileSystem → Duplicate** rather than copying files in the OS. Godot then
keeps UIDs and resource references consistent.

---

## 3. Create the room scene

### Recommended: duplicate a working room

1. In the FileSystem dock, duplicate the closest existing scene:
   - combat with a bat: `Scenes/Levels/Rooms/Combat/04_combat_room.tscn`;
   - empty combat: `01_combat_room.tscn`;
   - treasure with a marker: `Scenes/Levels/Rooms/Treasure/01_treasure_room.tscn`;
   - elite or boss: the matching folder.
2. Rename the duplicate and move it into the right type folder.
3. Open it and replace the geometry, keeping the required nodes listed below.
4. If you duplicate a room with a `NavigationRegion3D`, rebake the navigation
   mesh after moving geometry.

Duplicating a scene does **not** create or update its `RoomData`; do that in
step 8.

### From scratch

1. **Scene → New Scene**.
2. Choose **Node3D** as the root and rename it (for example `Room08`).
3. In the Inspector, attach `res://Scripts/Utility/Generation/base_room.gd`.
   The script extends `Node`, so it can be attached to a `Node3D` root.
4. Save the scene under the matching `Scenes/Levels/Rooms/<Type>/` folder.

A root without `base_room.gd` causes `GameManager` to cast the room to
`BaseRoom` and fail. This is not optional.

---

## 4. Required node hierarchy

The names and parent relationships below are exact. `BaseRoom` looks up
`Doors` and `ItemSpawnMarkers` as **direct children**, then counts only their
direct `Door3D` and `Marker3D` children.

```text
RoomRoot (Node3D, base_room.gd)
├── SpawnPoint (Marker3D)
├── Doors (Node3D)
│   ├── Door1 (door_3d.tscn)
│   │   └── RoomBanner...              # optional; shows where the door leads
│   └── Door2 (door_3d.tscn)
├── ItemSpawnMarkers (Node3D)          # optional
├── KillPlane (kill_plane.tscn)        # recommended; under the floor
├── EnemySpawnArea... (enemy_spawn_area.tscn)  # where enemies spawn; none = no spawns
│   └── ItemSpawn (Marker3D)           # one per possible loot drop
├── NavigationRegion3D                 # required if enemies chase
│   ├── floor / walls / obstacles
│   └── NavigationMesh (baked)
└── Enemies...                         # optional; any descendant of class Enemy
```

Do **not** add:

- a player, camera, `GameUI`, or `RunManager`;
- a hub door;
- an `ItemPickup` for normal room loot (use markers and a loot table);
- a second `SpawnPoint` or a differently named spawn marker.

### EnemySpawnArea

- Instance `Scenes/Utility/Generation/enemy_spawn_area.tscn` (a 6 × 1 × 6 m box
  the editor shows) slightly above the floor, and scale the node to cover floor
  where enemies may appear. Use as many as the room needs; keep them away from
  `SpawnPoint`.
- When the room loads, `BaseRoom` spawns all its enemies at once, each at a
  random spot in a random area. A spot closer than `spawn_spacing` (1.5 m) to an
  earlier one is re-picked, up to 10 tries. Enemies fall to the floor from there.
- How many: bats = depth × floor; elite rooms add extras = max(1, depth / 5) × floor,
  each picked at random from `elite_extra_enemies` (ghost and walking gargoyle).
  The scenes are `BaseRoom` exports (`spawn_enemies`, `elite_extra_enemies`).
- A room without spawn areas spawns nothing. Hand-placed enemies still count
  on top.

### KillPlane

- Instance `Scenes/Utility/Generation/kill_plane.tscn` and put it below the
  floor, under everything a character could fall off. The editor shows its box
  (100 × 2 × 100 m by default); scale the node to fit the room.
- Any character that falls into it (player, enemy or prop) loses all its health
  and dies the normal way, so a fallen enemy still counts toward clearing the
  room. It watches the Player and Enemy layers only; other bodies are ignored.
- Props never call `move_and_slide`, so they do not fall on their own today.

### SpawnPoint

- Type: `Marker3D`.
- Parent: the room root.
- Position: on the floor, facing into the room. The player is placed at the
  marker's position **and rotation**.
- Keep it away from doors and enemy spawn positions. A door activated while the
  player stands in it does not trigger until the player leaves and re-enters; see
  [NP-036](../known-problems.md#np-036-doors-spawned-on-the-player-do-not-activate-until-re-entered).
- If the marker is missing, the player is placed at `Vector3.ZERO`, which is
  usually inside geometry or outside the floor.

### Doors

- Type: `Node3D`, direct child of the room root.
- Add **two** instances of `Scenes/Utility/Generation/door_3d.tscn` named `Door1`
  and `Door2` for a normal two-choice room. `Door1` gets the first choice.
- Each door is a flat plane, visible in the editor. In game it is invisible
  unless the debug menu is open. Its origin is the bottom middle of the plane,
  so put it on the floor in the doorway; the plane faces the door's Z axis.
- Set the doorway size with the door's `size` (width, height) and the trigger's
  thickness with `depth`. Do not scale the door: that would also stretch the
  banners under it.
- The doors do nothing until the room is cleared. `BaseRoom` then gives each door
  one room, capped by the number of choices; a door without a room stays
  inactive.
- To show where a door leads, add `Scenes/Utility/Generation/room_banner.tscn`
  instances as children of the door and place them by hand. In game they start
  as a plain banner rolled up on its rod. When the room is cleared, each one is
  swapped for the banner of the room type behind the door (combat, challenge for
  elite, treasure, boss), which starts rolled up and unrolls (the model's
  `open_anim_`, 0.75 s). A door without banners gives no hint.

### ItemSpawnMarkers (optional)

- Type: `Node3D`, direct child of the room root.
- Each direct `Marker3D` child is one possible loot position.
- Position markers on the floor, clear of walls. The pickup is instantiated at
  the marker's origin; its model may have its own offset.
- `loot_count` on the `RoomData` is capped by the number of markers.
- A room with a non-empty `loot_table` but no markers spawns nothing.

---

## 5. Build geometry and collision

- The player is a `CharacterBody3D` with gravity. The floor needs collision, not
  just a visible mesh. `CSGBox3D` with **Use Collision** enabled works, as in the
  existing rooms; `StaticBody3D` + `CollisionShape3D` also works.
- Keep walls and large props as collision so the player cannot leave the room.
- For a pot, place `Scenes/Characters/Props/pot_0X_prop.tscn`, which can be broken,
  rather than the decorative `Assets/3D/asset_scenes/pot_0X.tscn`.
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

Only combat rooms 04, 05, and 06 currently contain an enemy: one bat each.
Combat rooms 01–03, both elite rooms, the boss room, and the treasure room have
none, so `BaseRoom` clears them immediately on entry.

### Place an enemy

1. Instance `Scenes/Characters/Enemies/bat_enemy.tscn` under the room root or
   under a grouping node.
2. Position it above the floor, inside the navigation mesh.
3. Confirm the instanced root is of class `Enemy` (the scene root script) and
   exposes the `killed` signal. A plain `Node3D` with the bat model is ignored.
4. Place all enemies **in the scene**. Enemies spawned after `_ready()` are not
   counted; see
   [NP-042](../known-problems.md#np-042-enemies-added-after-room-ready-are-not-counted).

The ghost scene exists at `Scenes/Characters/Enemies/ghost_enemy.tscn` but is not
placed in any room. It uses the same `Enemy` class and kill signal, so it should
be countable if you add it, but it has not been balanced for a run.

### Bake navigation

A chasing enemy needs a navigation mesh. The three bat rooms contain a
`NavigationRegion3D` whose children include the floor and walls.

1. Add a `NavigationRegion3D` to the room.
2. Put the floor, walls, and obstacles that should shape the path under it, or
   configure the region's geometry source to include them.
3. Select the region. In the Inspector, create a new `NavigationMesh` resource.
4. Set the agent radius/height if the defaults do not fit the enemy; the bat uses
   the defaults.
5. Click **Bake NavigationMesh** (toolbar or Inspector, depending on the editor
   layout).
6. Save the scene. The baked mesh is stored in the scene; moving geometry after a
   bake requires another bake.

Without a baked mesh, `EnemyCombatPursue` gets no useful next path point and the
enemy stands still (`choose_point_in_range` has no ground to snap to). See
[NP-024](../known-problems.md#np-024-enemy-chase-can-spam-look-at-errors) and
[NP-049](../known-problems.md#np-049-navigation-is-baked-only-in-the-three-bat-rooms).

### Room clear rules

- `BaseRoom._ready()` counts every descendant of class `Enemy` and connects each
  `killed` signal.
- Zero enemies clears the room immediately, including before the player sees it.
- When the last counted enemy dies, the room spawns loot and then doors.
- An enemy added later is not counted.
- A room with no doors traps the player after the clear.

For a combat test, place at least one bat and two doors.

---

## 7. Loot (optional)

Loot is data-driven, not placed by hand:

1. Add `ItemSpawnMarkers` and at least one `Marker3D` for the reward spawn.
2. Create or edit the room's `RoomData` resource.
3. Put item resources into `loot_table`.
4. Choose `loot_mode`: `PICKUPS` uses `loot_count`; `CHEST` uses
   `loot_choice_count`.

`BaseRoom._spawn_room_loot()` runs on room clear and asks
`ItemFactory.pick_room_items()` for the items:

- in `PICKUPS` mode it spawns at most `min(loot_count, marker_count)` items;
- in `CHEST` mode it creates a `LootChest` with up to `loot_choice_count`
  distinct offers at the first marker; the player selects one;
- chest offers and pickups are created through `ItemFactory.create()`, so any
  `stat_rolls` on the item become per-instance values;
- a room with no `loot_table` and no `loot_tags` currently logs
  "Loot table is empty!"; ignore it for combat rooms or add the planned early
  return;
- a missing `RoomData` logs "RoomData is missing!" and spawns nothing.

The current treasure room uses `CHEST` mode, has all 12 items in its table, and
offers three choices by default. One marker is sufficient for a chest. For
pickup mode, add markers and raise `loot_count` to spawn more items.

The tag fields `loot_tags`, `loot_tags_match_all`, and `loot_exclude_ids` are
scaffolded but **not usable yet**: `ItemRegistery.get_pool()` is a stub and
`pick_weighted()` does not exist. Use an explicit `loot_table` until the
registry pool is implemented.

Loot belongs to the room resource, not the scene. A copy of the treasure scene
with the same `RoomData` uses the same table. Conversely, a new resource can point
at an old scene with a different table.

---

## 8. Create the RoomData resource

1. In the FileSystem dock, right-click `Resources/Rooms/<Type>/`.
2. Choose **Create New → Resource…** and search for `RoomData`.
   If the class is not listed, duplicate an existing room `.tres` instead.
3. Save it as `<Name>.tres`, for example `08Combat.tres`.
4. Set the exported fields in the Inspector:

| Field | What to set |
| --- | --- |
| `room_name` | Unique name, matching the file (`08Combat`) |
| `room_type` | The enum value from step 1 (`COMBAT` = 0, `TREASURE` = 1, `ELITE` = 2, `SHOP` = 3, `BOSS` = 4, `HUB` = 5) |
| `room_scene` | Drag the room scene from FileSystem into this field |
| `reward_icon` | Not shown anywhere any more; leave empty |
| `loot_table` | Optional array of `ItemData` resources |
| `loot_count` | Number of items to spawn in `PICKUPS` mode, capped by markers |
| `loot_choice_count` | Number of chest offers in `CHEST` mode |
| `loot_tags`, `loot_tags_match_all`, `loot_exclude_ids` | Scaffolded automatic pool; not usable until the registry pool exists |

The existing `04Combat.tres` leaves `room_type` at its default of `COMBAT` (0).
The treasure resource sets `room_type = 1`, elite `= 2`, boss `= 4`, and the hub
`= 5`.

Save the resource. It is picked up by the recursive scan at the next boot; no
list needs editing. The `room_pool` array exported on `run_manager.tscn` is
cleared and rebuilt at startup, so editing it does nothing. See
[NP-038](../known-problems.md#np-038-room-pool-has-an-inspector-scan-mismatch-and-includes-the-hub).

---

## 9. Test the room

Run the **full game**, not the room scene alone. A standalone room has no
`room_data` assigned by `GameManager`, so loot does not spawn and the run state is
not representative.

1. Save the scene and resource.
2. Run `godot --headless --path . --quit-after 5` from the repository root. The
   boot log should show one more room than before:
   `Loaded 18 rooms into the pool.` (17 before your room).
3. Press **F5**, click **Play Game**, and start runs until the room appears:
   - a new combat room can be the first room, so repeated runs are enough;
   - treasure and elite rooms need a few doors;
   - a boss room needs depth 10.
4. In the room, check:
   - the player starts at `SpawnPoint`, not at the origin or inside a wall;
   - the floor has collision and the player does not fall through;
   - the camera still frames the room;
   - enemies chase and can be killed;
   - the room does not clear while a counted enemy is alive;
   - doors appear at both markers after the clear and are enterable;
   - loot appears at the item markers (if configured);
   - the debug console shows no new `look_at`, navigation, or null errors.
5. Walk through a door and confirm the next room loads and depth increases.

`R` kills the player and reloads the last save; it is the fastest way to leave a
bad test run. The run itself is not saved.

### If the room never appears

| Symptom | Check |
| --- | --- |
| Room count did not increase | Resource is outside `Resources/Rooms/`, is not a `.tres`/`.res`, or is not a `RoomData` |
| Count increased, room never selected | `room_type` is `SHOP` or `HUB` (never rolled), or `room_scene` is empty |
| Room selected, player at origin | Root has no direct `SpawnPoint` |
| Player falls through the floor | Floor has no collision |
| Room clears instantly | No descendant of class `Enemy`, or you expected an empty elite/boss room to fight |
| No doors | No `Doors` node or no direct `Door3D` children |
| One door only | Only one door, or the room choice returned one option |
| Door does not trigger | Player was already standing in it when the room cleared; move the spawn or the door; see NP-036 |
| Enemy stands still | Navigation missing, not baked, or geometry not included in the bake |
| Loot never spawns | No `ItemSpawnMarkers`, empty `loot_table`, or `loot_count = 0` |
| Loot is always the same | Table has one entry, or the explicit-table shuffle is biased by the current bug |
| `look_at` errors every frame | Navigation target coincides with the enemy; check the bake and marker positions |

---

## 10. Checklist

- [ ] Scene saved under `Scenes/Levels/Rooms/<Type>/`.
- [ ] Root is `Node3D` with `base_room.gd`.
- [ ] Direct child `SpawnPoint` on the floor, facing into the room.
- [ ] Direct child `Doors` with two `door_3d.tscn` instances, sized to the doorways.
- [ ] Optional direct child `ItemSpawnMarkers` with one marker per loot item.
- [ ] Floor and walls have collision.
- [ ] Every enemy is present before the scene loads and is class `Enemy`.
- [ ] A baked `NavigationRegion3D` covers every chasing enemy's floor.
- [ ] `RoomData` saved under `Resources/Rooms/` with a unique `room_name`.
- [ ] `room_type` matches the intended roll.
- [ ] `room_scene` points at the new scene.
- [ ] Optional `loot_table` set; do not rely on `loot_tags` yet.
- [ ] Headless boot count increased by one.
- [ ] Full-run test passed; no new console errors.

*China #1*
