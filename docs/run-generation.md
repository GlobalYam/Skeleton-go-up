# Run generation

`RunManager` chooses a sequence of rooms from `Resources/Rooms/`. The active
configuration is `Resources/Run/run_generation_config.tres`; the detailed
configuration reference, recipes, and troubleshooting guide is
[Run generation: how to use and configure](room-generation.md).

## Current route (since 2026-11-20)

A floor is 10 depths (`rooms_per_floor`), with the boss at depth 10. Every room
offers **two doors, one combat and one elite**, except where the boss or the
post-boss treasure is forced. The doors move depth on by different amounts
(`RunManager.advance_depth`, called by `DoorPortal.enter()`):

| Door | Depth |
| --- | --- |
| Combat room | +1 |
| Elite room | +`elite_skip` (3): it skips ahead, so it is harder and the boss comes sooner |
| Boss room | straight to `rooms_per_floor` (10) |
| Floor exit (from the post-boss treasure) | floor +1, depth to 0, then the door's own +1 or +3 |

What the doors of a cleared room offer (`RunManager.get_next_choices()`):

| Situation | Doors |
| --- | --- |
| The run's first room (from the hub door) | one combat room at depth 1 |
| Next depth would be the boss (at depth 9) | the **boss** only |
| An elite skip would reach the boss (depth 7–8) | **combat** or the **boss** |
| Any other combat or elite room | **combat** or **elite** |
| The boss room | the **treasure** room only (`post_boss_treasure_rooms`, 1) |
| The treasure room | **combat** or **elite** on the next floor (depth 1 or 3) |

Treasure rooms only come after the boss. A door never leads back into the room
the player is in (unless it is the only room of its type). Examples:

```text
fastest floor 1 (from the hub):   1 → E4 → E7 → B10 → T
fastest later floor:          T → E3 → E6 → E9 → B10 → T
all combat:                   T → 1 → 2 → … → 9 → B10 → T
```

`N` is a weighted combat or elite room, `T` a treasure room, `B` the boss-room
resource, and `T→` the post-boss treasure exit that starts the next floor. The
cycle repeats indefinitely; there is no terminal win state. The room pool
currently loads 17 resources, including the hub.

The script defaults are 10/5, but `Resources/Run/run_generation_config.tres` can
override them; read that file before testing a schedule.


`RunGenerationConfig` still has the older fields `treasure_every_n_rooms`,
`treasure_depths`, `treasure_rooms_per_trigger`, `random_treasure_chance`,
`combat_room_chance` and `elite_room_chance`. They are **unused** since
2026-11-20 and kept only so their values stay in the `.tres`.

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
The cycle repeats indefinitely; there is no terminal win state. Depth starts
again each floor (so an elite skip only helps on that floor); the floor number
keeps raising the enemy counts.

## Encounters and room clear

Combat, elite, and boss scenes have `EnemySpawnArea` nodes. `BaseRoom` creates
`current_depth * current_floor` default enemies (bats) in rooms with spawn
areas. Elite rooms add `max(1, depth / 5) * floor` elite enemies, each picked
from `elite_extra_enemies` (ghost, walking gargoyle), so every elite room has at
least one. An elite door's skip raises depth, so the elite room itself and every
room after it on that floor spawn more. Boss rooms spawn fewer regular enemies
and many more elites: `boss_regular_share` (0.5) of the usual `depth * floor`
bats and `boss_elites_per_floor` (4) × floor elites, both exports on
`BaseRoom` (Boss room group), so floor 1's boss has 5 bats and 4 elites. Some scenes also
contain authored gargoyles; the treasure room is enemy-free. The boss room has
combat encounters, but no unique boss character.

**Big boss placeholder (every 5th floor).** On floors 5, 10, 15… the boss room spawns one
**big boss** instead of its usual enemies: a wild-card lil guy (random enemy-allowed hat and
weapon) with 10 extra stacks of `enemy_scaling`, ×10 max health, ×2 body size, ×2 attack size,
+50 % attack speed and +2 attack velocity, marked elite. Every number is an export in the
`BaseRoom` Boss room group (`big_boss_*`); `big_boss_keeps_other_enemies` keeps the usual
spawns as well. Authored gargoyles in the scene still appear. In debug mode its health shows
above its head (`Enemy.show_debug_health`). To test it, open the room picker (L in the debug
menu), press **Floor +1** to floor 5 and load the boss room. It is a stand-in for real boss
fights and plays badly so far, see [NP-071](known-problems.md#np-071-the-big-boss-is-too-easy-to-kite).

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
