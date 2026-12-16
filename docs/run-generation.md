# Run generation

`RunManager` chooses a sequence of rooms from `Resources/Rooms/`. The active
configuration is `Resources/Run/run_generation_config.tres`; the detailed
configuration reference, recipes, and troubleshooting guide is
[Run generation: how to use and configure](room-generation.md).

## Current route (since 2026-11-20)

A floor is 10 depths (`rooms_per_floor`), with the boss at depth 10. Every room
offers **two doors, one combat and one elite**, except where the boss or a
multi-room post-boss treasure chain is forced. The doors move depth on by
different amounts (`RunManager.advance_depth`, called by `DoorPortal.enter()`):

| Door | Depth |
| --- | --- |
| Combat room | +1 |
| Elite room | +`elite_skip` (3): it skips ahead, so it is harder and the boss comes sooner |
| Boss room | straight to `rooms_per_floor` (10) |
| Floor exit (a door from the last post-boss treasure) | floor +1, depth to 0, then the door's own +1 or +3 |

What the doors of a cleared room offer (`RunManager.get_next_choices()`):

| Situation | Doors |
| --- | --- |
| The run's first room (from the hub door) | one combat room at depth 1 |
| Next depth would be the boss (at depth 9) | the **boss** only |
| An elite skip would reach the boss (depth 7–8) | **combat** or the **boss** |
| Any other combat or elite room | **combat** or **elite** |
| The boss room | the **treasure** room only (`post_boss_treasure_rooms`, 1 by default) |
| A non-final post-boss treasure | another **treasure** room |
| The final treasure room | **combat** or **elite** on the next floor (depth 1 or 3) |

The treasure room has two **healing pools** (`HealingPool`,
`Scripts/Utility/Generation/healing_pool.gd`, on the Area3D zones `healing_pool` and
`healing_pool2`). While the player stands in one it heals every `tick_interval` (0.5 s),
the first heal on stepping in, without limit. The heals grow the longer the player stays, so a
large late-run health pool fills quickly too: the first is `heal_amount` (1) and each next one
is `ramp_per_tick` (1.25) times the last, rounded: 1, 1, 2, 2, 2, 3, 4, 5, 6, 7, 9 ... (about
40 health in 5 s). Stepping out starts over. The script sets the area to see only the Player
layer. Every heal plays the `HEAL` sound, a placeholder (the coin ding pitched up) until a real
heal sound is added in `audio_manager.tscn`.

Treasure rooms only come after the boss. A door never leads back into the room
the player is in, and the two doors lead to different rooms (unless the pool is
too small). Examples:

```text
fastest floor 1 (from the hub):   1 → E4 → E7 → B10 → T
fastest later floor:          T → E3 → E6 → E9 → B10 → T
all combat:                   T → 1 → 2 → … → 9 → B10 → T
```

`C` is a combat door, `E` an elite door, `B` the boss-room resource, and `T` a
post-boss treasure room. The cycle repeats indefinitely; there is no terminal
win state. The room pool currently loads **18** resources, including the hub and
the debug-only enemy gallery.

The script defaults are `rooms_per_floor = 10`, `elite_skip = 3`,
`post_boss_treasure_rooms = 1`, and `treasure_every_n_rooms = 5`. The checked-in
`Resources/Run/run_generation_config.tres` overrides `treasure_every_n_rooms = 0`,
but that field is unused. Read the `.tres` before testing a schedule.

`RunGenerationConfig` still has the older fields `treasure_every_n_rooms`,
`treasure_depths`, `treasure_rooms_per_trigger`, `random_treasure_chance`,
`combat_room_chance`, and `elite_room_chance`. They are **unused** since
2026-11-20 and kept only so their values stay in the `.tres`.

## Rooms are picked by size (since 2026-12-07)

Combat and elite doors share **one pool: every COMBAT and ELITE room**. The type
on a room's `.tres` (and its folder) only tells the artists which room is which;
a player who only takes elite doors still sees every room. What a door picks is
decided by size (`RunManager._pick_fight_room`):

1. The door's type and the depth and floor it leads to give the enemy count the
   room will spawn (`RunManager.enemy_count_for`): regular enemies, plus elite
   enemies behind an elite door.
2. The count chooses a size from `RunGenerationConfig`: up to
   `small_room_max_enemies` (12) a **small** room, up to `medium_room_max_enemies`
   (26) a **medium** room, more a **large** room. The limits were chosen on
   2026-12-07 from in-game shots of each room filled with enemies.
3. A random room of that size (`BaseRoom.room_size` on the scene root, read by
   `RoomData.get_room_size()`; a room that never set it is medium). If no room
   has that size, the nearest size that has one.

The door gets a copy of the room's `RoomData` with the **door's** type, so the
elite door still skips depth, spawns elites and shows the elite banner whatever
room it leads to. `BaseRoom` spawns with the same count functions, so a room
always gets the count it was picked for.

With the default thresholds (S small, M medium, L large):

| Floor | Combat door, depth 1 → 9 | Elite door, first depth → 9 |
| --- | --- | --- |
| 1 | all S | (4) all S |
| 2 | S S S S S S M M M | (3) S S S M M M M |
| 3 | S S S S M M M M L | (3) S M M M M L L |
| 4 | S S S M M M L L L | (3) M M M L L L L |
| 5 | S S M M M L L L L | (3) M M L L L L L |
| 6 | S S M M L L L L L | (3) M L L L L L L |

Floor 1 is small rooms only; medium rooms start on floor 2 and large rooms on
floor 3. From floor 4 on, elite doors no longer lead to small rooms.

## Loot and item rolls

`BaseRoom._spawn_room_loot()` asks `ItemFactory.pick_room_items()` for the
room's items when it clears. Two selection paths work:

- `RoomData.loot_tags` (with `loot_tags_match_all` and `loot_exclude_ids`) uses
  the implemented `ItemRegistery.get_pool()` and `pick_weighted()` pool. The
  current treasure room uses the single `treasure` tag, which every item carries;
  items are weighted by `loot_weight`, prefer empty equipment slots, and offer a
  hat when every other slot is full.
- `RoomData.loot_table` remains an explicit, shuffled source list.

`CHEST` rooms build one `LootChest` at the first `ItemSpawn` marker. `PICKUPS`
rooms create one pickup per available marker. Chest offers and pickup items are
created through `ItemFactory.create()`, which rolls any `ItemData.stat_rolls`
into per-instance `InventoryItem.rolled_stats`. The tooltip and equipment panel
show the rolled values, and equipped rolls are saved in `PlayerStats.item_rolls`
(save v8). A rolled item never stacks.

The hub shop still creates stock items without per-instance rolls; see
[NP-059](known-problems.md#np-059-the-shop-does-not-roll-item-stats). For the
item model, see [Inventory](inventory.md#per-instance-random-stats) and
[Adding an item](guides/adding-items.md#random-stat-ranges).

## Encounters and room clear

Combat, elite, and boss scenes have `EnemySpawnArea` nodes. `BaseRoom` creates
`depth * floor` regular enemies (`RunManager.regular_enemy_count`, picked from
`spawn_enemies`: bat, wizard, knight, rogue) in rooms with spawn areas. Elite
rooms add `max(1, depth / 5) * floor` elite enemies, each picked from
`elite_extra_enemies` (ghost, walking gargoyle), so every elite room has at
least one. Both counts stop growing after floor 20
(`RunGenerationConfig.enemy_count_max_floor`, 2026-12-16): later floors count as
floor 20, and only the scaling keeps rising.

The regular pick is weighted by `BaseRoom.spawn_weights` (2026-12-16): bat 4,
wizard 2, knight 1, rogue 1, so half bats, a quarter wizards and a quarter melee.
**Run opening:** floor 1 combat rooms up to `early_until_depth` (5) pick from
`early_enemies` instead (bat 3, wizard 1 by `early_weights`), and the first room
(depth 1) always has exactly one bat. Elite rooms keep the usual mix. An elite door's skip raises depth, so the elite room itself and every
room after it on that floor spawn more.

Boss rooms spawn only their boss (`boss_alone`, on since 2026-12-10), the Big Guy
as its boss variant (see [Enemies](enemies.md#boss-variant-and-cycles)). With
`boss_alone` off they spawn fewer regular enemies and many more elites as before:
`boss_regular_share` (0.5) of the usual `depth * floor` regular enemies and
`boss_elites_per_floor` (4) × floor elites, both exports on `BaseRoom` (Boss
room group). At floor 1 that is 5 regular enemies (random from the regular pool,
not necessarily bats) and 4 elites. Some scenes also contain authored gargoyles;
the treasure room is enemy-free. The boss room has combat encounters, but no
unique boss character.

`Resources/Run/enemy_scaling.tres` gives every enemy a per-floor scaling source:
+25 % max health and +20 % damage per floor after the first, **compounding**
(each floor multiplies the last: floor 15 is ×23 health, ×13 damage), plus flat
+5 attack speed, +0.5 attack velocity and +0.25 move speed per floor. Until
2026-12-16 it was +40 % / +30 % added up, which barely changed late floors.
`BaseRoom` adds it to authored and spawned enemies. The boss uses
`Resources/Run/boss_scaling.tres` (`BaseRoom.boss_scaling`: +40 % health, +25 %
damage, compounding) instead.

**Coins:** a kill drops `cash_reward × (1 + cash_gain)` (`Player.get_kill_coins`).
Rewards are 1 for regular enemies and props, 2 for elites (ghost, walking
gargoyle), and `boss_coins_per_floor` (10) × floor for the boss, set by `BaseRoom`.

**Boss enemy and big boss (since 2026-12-07).** Every boss room also spawns one
**Big Guy brute** (`BaseRoom.boss_enemy_scene`) along with its usual enemies. It
stands on the room's `BossSpawnPoint` marker, placed by hand apart from the spawn
areas (in `01_boss_room` between the two pillars nearest the exit door); a boss
room without the marker puts it at a random spawn-area spot. The **big boss** is turned off since 2026-12-10 (`big_boss_every_floors = 0`;
set it to 5 to bring it back). When on, on
floors 5, 10, 15… that Big Guy is the **big boss**: 10 extra stacks of
`enemy_scaling`, ×10 max health, ×2 body size, ×2 attack size, +50 % attack speed
and +2 attack velocity, on top of its own stats. Every number is an export in the
`BaseRoom` Boss room group (`big_boss_*`); `big_boss_keeps_other_enemies` is on,
so the usual enemies spawn with it. The wild card was the big boss before. Authored gargoyles in the scene still appear. In debug mode
its health shows above its head (`Enemy.show_debug_health`). To test it, open the
room picker (`L` in the debug menu), press **Floor +1** until the header says
floor 5, and load the boss room. It is a stand-in for real boss fights and plays
badly so far, see
[NP-071](known-problems.md#np-071-the-big-boss-is-too-easy-to-kite).

`BaseRoom` counts only `Enemy` instances whose `counts_toward_room_clear` option
is enabled. Non-counted enemies do not hold the doors closed. A non-counted
gargoyle can either remain active after the counted enemies die, or be removed
on clear by enabling `despawn_when_room_cleared`.

New room resources are discovered by the recursive scan at game startup. Each
run-room scene needs a `BaseRoom` root, a `SpawnPoint`, `DoorPortal` doors, and—if
it should spawn chasers—an enemy spawn area and baked navigation. See
[Adding a room](guides/adding-rooms.md) for the scene contract.

## Verify

From the project root, run:

```bash
godot --headless --path . --quit-after 5
```

The current boot reports **18 rooms** and **55 item resources** (55 items in 8
tags). These counts change when resources are added or removed. For a
room-by-room schedule test, use the matrix in
[Run generation: how to use and configure](room-generation.md#7-testing-the-schedule).
