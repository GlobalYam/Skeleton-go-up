# Run generation

`RunManager` chooses a sequence of rooms from `Resources/Rooms/`. The active
configuration is `Resources/Run/run_generation_config.tres`; the detailed
configuration reference, recipes, and troubleshooting guide is
[Run generation: how to use and configure](room-generation.md).

## Current default route

The default configuration is 10 room slots per floor, periodic treasure every 5
rooms, one boss at room 10, and one post-boss treasure before the next floor:

```text
Floor 1: N N N N T N N N N B T→
Floor 2: N N N N T N N N N B T→
```

`N` is a weighted combat or elite room, `T` a treasure room, `B` the boss-room
resource, and `T→` the post-boss treasure exit that starts the next floor. The
cycle repeats indefinitely; there is no terminal win state. The room pool
currently loads 17 resources, including the hub.

The script defaults are 10/5, but `Resources/Run/run_generation_config.tres` can
override them; read that file before testing a schedule.

## Loot and item rolls

`BaseRoom._spawn_room_loot()` asks `ItemFactory.pick_room_items()` for the
room's items when it clears. The explicit `RoomData.loot_table` path is the one
that works today: `CHEST` rooms build one `LootChest`, and `PICKUPS` rooms create
pickup instances.

Chest offers and pickup items are created through `ItemFactory.create()`, which
rolls any `ItemData.stat_rolls` into per-instance `InventoryItem.rolled_stats`.
The tooltip and equipment panel show the rolled values, and equipped rolls are
saved in `PlayerStats.item_rolls` (save v8). A rolled item never stacks.

The tag fields (`RoomData.loot_tags`, `ItemData.loot_tags`/`loot_weight`) are
scaffolded but not usable yet: `ItemRegistery.get_pool()` is a stub. Use
explicit `loot_table` entries. The hub shop also does not roll stats yet. See
[Inventory](inventory.md#per-instance-random-stats) and
[Adding an item](guides/adding-items.md#random-stat-ranges).

## Encounters and room clear

Combat, elite, and boss scenes have `EnemySpawnArea` nodes. `BaseRoom` creates
`current_depth * current_floor` default enemies (bats) in rooms with spawn
areas. Elite rooms can add ghosts based on depth and floor. Some scenes also
contain authored gargoyles; the treasure room is enemy-free. The boss room has
combat encounters, but no unique boss character.

`BaseRoom` counts only `Enemy` instances whose `counts_toward_room_clear` option
is enabled. Non-counted enemies do not hold the doors closed. A non-counted
gargoyle can either remain active after the counted enemies die, or be removed
on clear by enabling `despawn_when_room_cleared`.

New room resources are discovered by the recursive scan at game startup. Each
run-room scene needs a `BaseRoom` root, a `SpawnPoint`, doors, and—if it should
spawn chasers—an enemy spawn area and baked navigation. See [Adding a room](guides/adding-rooms.md)
for the scene contract.

## Verify

From the project root, run:

```bash
godot --headless --path . --quit-after 5
```

The current boot reports 17 rooms and 12 item resources. These counts change
when resources are added or removed. For a room-by-room schedule test, use the
matrix in [Run generation: how to use and configure](room-generation.md#7-testing-the-schedule).
