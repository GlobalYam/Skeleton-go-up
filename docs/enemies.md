# Enemies

The project's enemy bodies are the **bat**, **wizard**, **knight**, **rogue**,
**lil guy**, **wild card**, **ghost**, **walking gargoyle**, and **static
gargoyle**. The bat, wizard, knight and rogue are the default enemies spawned in
rooms with an `EnemySpawnArea`; elite rooms also spawn ghosts and walking
gargoyles. The lil guy is the base modular body the knight, rogue and wild card
extend. Static gargoyles are authored into selected combat, elite, and boss
scenes. Every boss room has one Big Guy brute; the every-fifth-floor big boss is turned off (off since 2026-12-10: `big_boss_every_floors` is 0).

Bats, wizards, knights, rogues, lil guys, wild cards, ghosts and walking
gargoyles chase and use melee attacks. Static gargoyles are stationary ranged
enemies with player-tracking and static-direction modes, and fire `Fireball3D`
projectiles.

Every enemy is scaled by `Resources/Run/enemy_scaling.tres` on later floors.
Room-clear counts, collision layers, and the gargoyle room-clear options are
described below. The run has encounters across combat, elite, and boss rooms,
but there is no unique scripted boss character or final win state; the "big boss"
(a scaled Big Guy) is turned off.

---

## Scenes and resources

| Asset | Path | Used by |
| --- | --- | --- |
| Bat body | `Scenes/Characters/Enemies/bat_enemy.tscn` | Spawned by `BaseRoom` in rooms with enemy spawn areas |
| Bat model | `Scenes/Characters/Enemies/Asset-Scenes/bat.tscn` | `bat_enemy.tscn` |
| Bat stats | `Resources/Characters/Enemy/bat_stats.tres` | `bat_enemy.tscn` |
| Wizard body | `Scenes/Characters/Enemies/wizard_enemy.tscn` (a copy of the bat with the lilGuy model) | Spawned by `BaseRoom` from `spawn_enemies` |
| Wizard model | `Scenes/Characters/Enemies/Asset-Scenes/lilGuy_enemy.tscn` (model only, despite the name) | `wizard_enemy.tscn` |
| Wizard stats and weapon | `Resources/Characters/Enemy/wizard_stats.tres` (4 health, speed 12), `Resources/Weapons/unarmed/wizard_unarmed.tres` (looping swirl, 18 m/s, 1 s lifetime, about 20 m reach, stops at walls) | `wizard_enemy.tscn` |
| Lil guy body | `Scenes/Characters/Enemies/lil_guy_enemy.tscn` | Base for the knight, rogue and wild card; not spawned directly |
| Modular model | `Scenes/Characters/Enemies/Asset-Scenes/ModularGuy_enemy.tscn` | `lil_guy_enemy.tscn` (shared by knight, rogue and wild card) |
| Lil guy weapon | `Resources/Weapons/unarmed/lil_guy_unarmed.tres` (2 damage, 1.5 × 1.5 m, 1 s, 18 m/s, 0.65 s windup, 0.35 s recovery) | `lil_guy_enemy.tscn` |
| Knight body | `Scenes/Characters/Enemies/knight_enemy.tscn` (inherits the lil guy) | Spawned by `BaseRoom` from `spawn_enemies` |
| Knight loadout | `Resources/Characters/Enemy/Loadouts/knight_loadout.tres` (Sword, a random knight helmet) | `knight_enemy.tscn`'s `EnemyEquipment` |
| Rogue body | `Scenes/Characters/Enemies/rogue_enemy.tscn` (inherits the lil guy) | Spawned by `BaseRoom` from `spawn_enemies` |
| Rogue loadout | `Resources/Characters/Enemy/Loadouts/rogue_loadout.tres` (Dagger, Scythian hat) | `rogue_enemy.tscn`'s `EnemyEquipment` |
| Wild card body | `Scenes/Characters/Enemies/wild_card_enemy.tscn` (inherits the lil guy) | Not spawned in runs (the gallery has a stand and a re-roll); was the big boss until 2026-12-07 |
| Wild card loadout | `Resources/Characters/Enemy/Loadouts/wild_card_loadout.tres` (`wild_card = true`: random allowed head item, random allowed weapon, random tint) | `wild_card_enemy.tscn`'s `EnemyEquipment` |
| Big guy body | `Scenes/Characters/Enemies/big_guy_enemy.tscn` (the lil guy's setup with the Big Guy model, 1.6 × 3.2 m collision, never retreats) | Base for Big Guy variants; not spawned directly |
| Big guy model | `Scenes/Characters/Enemies/Asset-Scenes/bigGuy.tscn` (`BigGuy.glb` + `AnimationTree`; `WeaponPoint` on the `BigGuy_Weapon` bone, set so the player's hand placement of a weapon fits the grip) | `big_guy_enemy.tscn` |
| Big guy stats | `Resources/Characters/Enemy/big_guy_stats.tres` (120 health, speed 4, stance 25) | `big_guy_enemy.tscn` |
| Big guy brute | `Scenes/Characters/Enemies/big_guy_brute.tscn` (the main variant, elite; `weapon_sound` `HIT_1`, `hit.wav`, at the slam) with `Resources/Characters/Enemy/Loadouts/big_guy_brute_loadout.tres` | Once in every boss room (`BaseRoom.boss_enemy_scene`); the big boss on every fifth floor |
| Big guy morningstar | `Resources/Characters/Enemy/Weapons/big_guy_morningstar_item.tres` (enemy-only: outside `Resources/Items`, so it never drops or sells) and `Resources/Weapons/big_guy_morningstar_weapon.tres`: overhand slam (`SlamAttack`, strike frame 45), 10 damage, a 9 × 9 m ring (`damage_aura_frames`) 2 m in front, 1.0 s windup, 1.6 s recovery | `big_guy_brute_loadout.tres` |
| Ghost body | `Scenes/Characters/Enemies/ghost_enemy.tscn` | Additional enemy in elite rooms |
| Ghost model | `Scenes/Characters/Enemies/Asset-Scenes/ghost.tscn` | `ghost_enemy.tscn` |
| Ghost stats and weapon | `Resources/Characters/Enemy/ghost_stats.tres`, `Resources/Weapons/unarmed/ghost_unarmed.tres` | `ghost_enemy.tscn` |
| Walking gargoyle body | `Scenes/Characters/Enemies/walking_gargoyle_enemy.tscn` | Additional enemy in elite rooms |
| Walking gargoyle model | `Scenes/Characters/Enemies/Asset-Scenes/walking_gargoyle.tscn` (instance of `gargoyle.glb` + `AnimationTree`) | `walking_gargoyle_enemy.tscn` |
| Walking gargoyle animation tree | `Assets/3D/import/Gargoyle/gargoyle_anim_tree.tres` | `walking_gargoyle.tscn` |
| Walking gargoyle stats and weapon | `Resources/Characters/Enemy/walking_gargoyle_stats.tres`, `Resources/Weapons/unarmed/walking_gargoyle_unarmed.tres` | `walking_gargoyle_enemy.tscn` |
| Static gargoyle enemy | `Scenes/Characters/Enemies/static_gargoyle_enemy.tscn` | Authored encounters in Combat 04, 07 and 08, Elite 02, and Boss 01 |
| Gargoyle statue prop | `Scenes/Characters/Props/gargoyle_statue.tscn` | Decorative placements; not counted as an enemy |
| Static gargoyle stats | `Resources/Characters/Enemy/gargoyle_enemy_stats.tres` | `static_gargoyle_enemy.tscn` |
| Fireball | `Scenes/Dynamics/fireball_3d.tscn`, `Scripts/Combat/fireball_3d.gd` | Gargoyle ranged attacks |
| Enemy equipment | `Scripts/Components/enemy_equipment.gd` | Lil guy, knight, rogue and wild card: draws a loadout and applies its item stats |
| Enemy loadout resource | `Scripts/Resources/enemy_loadout.gd` | `Resources/Characters/Enemy/Loadouts/*.tres` |
| Base script | `Scripts/Characters/Enemies/enemy_base.gd` | Every enemy body |
| State machine | `Scripts/Utility/state_machine.gd` (shared with the player) | Enemy state machines |

The enemy scenes are also warmed at startup by `LoadingScreen`; their paths are
in `Scripts/Effects/effect_catalog.gd`.

`Scenes/Characters/Enemies/Slime.tscn1858409884.tmp` and
`Scenes/Characters/Enemies/bat_enemy.tscn30637931781.tmp` are editor temporary
files, not usable scenes. See
[NP-047](known-problems.md#np-047-tracked-editor-temp-files-remain).

Every enemy body uses `collision_layer = 4` (Enemy) and
`collision_mask = 5` (World + Enemy). `Fireball3D` uses layer `0`, mask `3`
(World + Player), so enemy bodies do not block their own projectiles.

---

## Stats

Enemies use the same `CharacterStats` resource as the player
(`bat_stats.tres`, `ghost_stats.tres`, `wizard_stats.tres`, ...), assigned to the
`base` of their `StatsComponent` node. Since chunk W1 a melee enemy's damage,
reach and timing come from the `WeaponData` on its `Weapon`, see
[Combat](combat.md#weapons). The `attack` stat is then only a bonus, and
`windup_time`/`recovery_time` are only read by enemies without a `Weapon` (the
gargoyle). Strategies that add `attack`, `strength`, `damage_percent` or
`attack_speed` still apply on top of the weapon.

From floor 2 onward, every enemy in a room also gets a copy of
`Resources/Run/enemy_scaling.tres` from `BaseRoom`, with `floor - 1` stacks:

| Scaling per floor after the first | Default |
| --- | --- |
| `max_health` | +40% of its own |
| `damage_percent` | +30 |
| `attack_speed` | +5 |
| `attack_velocity` | +0.5 m/s (also lengthens melee reach) |
| `move_speed` | +0.25 |

Enemies also set `stats.stance_follows_max_health = true`, so stance rises with
the scaled health. The big boss adds 10 more stacks, ×10 max health, ×2 body size,
×2 attack size, +50 attack speed and +2 attack velocity on top.

### Bat

| Field | Value | Read? |
| --- | --- | --- |
| `max_health` | 5 | Yes |
| `move_speed` | 7 | Yes, chase speed |
| `attack` | 1 (default) | Only its bonus; damage 1 is on `bat_unarmed.tres` |
| `windup_time` | 0.35 s | No; 0.35 s is on `bat_unarmed.tres` |
| `recovery_time` | 0.25 s | No; 0.25 s is on `bat_unarmed.tres` |
| `attack_speed` | 0 (default) | Yes, shortens the weapon cooldown |
| `attack_size` | 1 (default) | Yes, multiplies the weapon's 2 × 2 m attack |
| `defence` | 1 (default) | No |
| `crit_chance` | 0 | Yes, but 0 here means the bat never crits |
| `crit_multi` | 1.5 (default) | Only the Broken Sword's fixed-damage crit |
| `iframes` | 10 (default) | No |
| `life_steal` | 0 (default) | No |
| `stance` | 1.0 | Yes, every hit of 1 damage or more staggers |

### Ghost

| Field | Value | Read? |
| --- | --- | --- |
| `max_health` | 15 | Yes |
| `move_speed` | 6 | Yes |
| `attack` | 5 | Only its bonus; damage 5 is on `ghost_unarmed.tres` |
| `windup_time` | 0.6 | No; on `ghost_unarmed.tres` |
| `recovery_time` | 1.2 | No; on `ghost_unarmed.tres` |
| `stance` | 5.0 | Yes |
| `crit_chance` | 0 | Yes, but 0 here means the ghost never crits |
| `cash_reward` | 2 (scene override) | Yes |
| `despawn_time` | 2.0 (scene override: lies 1 s, then dissolves 1 s) | Yes |
| weapon `attack_size` | 4 × 6 (`ghost_unarmed.tres`) | Yes |
| weapon `attack_distance` | 3.0 (`ghost_unarmed.tres`) | Yes |
| weapon `attack_velocity` | 3.0 (`ghost_unarmed.tres`) | Yes |

### Wizard, lil guy, knight, rogue and wild card

All five use `wizard_stats.tres` as a base: 4 health, move speed 12, stance 1,
crit chance 0, and the default 1 attack.

- **Wizard** uses `wizard_unarmed.tres` (2 damage, 1.5 × 1.5 m, 1 s lifetime,
  18 m/s, 0.8 s windup, 1.5 s recovery) and has no equipment.
- **Lil guy** uses `lil_guy_unarmed.tres` (2 damage, 1.5 × 1.5 m, 1 s, 18 m/s,
  0.65 s windup, 0.35 s recovery). It is the template, not spawned directly.
- **Knight** holds the Sword's `WeaponData` (2 damage, 0.6 s windup, 0.55 s
  recovery) and the Sword item's +2 attack and +10 attack speed, so it hits for
  4 before crits. Its random helmet can add +15 max health (teal), +5 max health
  and +5 strength (red), +10 attack speed and +5 crit chance (yellow), or +3
  attack velocity and a longer attack (purple; its purple tint does not show on enemies, whose
  attacks are always red). Its health is therefore
  4, 9 or 19 depending on the roll.
- **Rogue** holds the Dagger (1 damage, 0.4 s windup, 0.2 s recovery) and the
  Dagger item's +1 attack and +10 attack speed, so it hits for 2 very quickly.
  Its Scythian hat has no stat strategies.
- **Wild card** ignores its fixed loadout: each spawn gets a random enemy-allowed
  head item, a random enemy-allowed weapon and a random tint. As the big boss it
  also receives the `big_boss_*` scaling above.

The bat uses `stance = 1.0`, the default `cash_reward = 1`, and
`despawn_time = 1.25` (the `EnemyDeath` default: the body dissolves over the last
`dissolve_time` = 1.0 s, see docs/effects.md). Its scene overrides the hurt state's `stun_time` to 0.15;
the ghost uses the default 1.0. The knight, rogue, lil guy and wild card override
the hurt state to 0.3 s, and the walking gargoyle uses 0.15 s.

`Enemy._ready()` calls `health.fill()`. Every enemy has its own
`StatsComponent` and `HealthComponent`, so bats share their `bat_stats.tres` but
not their health. The resource is never written to.

---

## The `Enemy` body

`Enemy` extends `Character` (`Scripts/Characters/character.gd`), which gives it
`stats`, `health` and `state_machine`. It has:

| Member | Purpose |
| --- | --- |
| `signal killed` | Emitted once when the enemy dies; `BaseRoom` listens |
| `stats: StatsComponent` (from `Character`) | Max health, speed, attack, stance, timing |
| `health: HealthComponent` (from `Character`) | Current health, damage, stagger, death |
| `state_machine: StateMachine` (from `Character`) | The enemy's states |
| `@export var weapon: Weapon` | The shared attack spawner |
| `cash_reward`, `death_effect`, `area_radius` (from `Character`, Death group) | Cash paid on death, the death particles (empty: the shared burst), and the radius they emit from. See [Effects](effects.md) |
| `@export var counts_toward_room_clear: bool` | Whether `BaseRoom` waits for this enemy's `killed` signal; defaults to `true` |
| `@export var despawn_when_room_cleared: bool` | If not counted, whether `BaseRoom` removes it on clear; defaults to `false` |
| `@export var is_elite: bool` | Gets the first free combat token when an elite has none; ghosts, walking gargoyles and the big boss set it |
| `windup_sound`, `weapon_sound`, `death_sound`, `sound_volume_db` (Audio group) | Sounds at windup start, when the attack comes out, and on death; `sound_volume_db` is added to all three (the boss room's pillar gargoyles use −20) |
| `@export var show_debug_health: bool` | Shows current / max health above the enemy while the debug menu is open; the big boss sets it |
| `@export var bravery`, `too_close_share` | Retreat chance and the "too close" fraction of reach; see [Retreat](#retreat) |
| `has_token` | Whether this enemy holds one of its room's combat tokens, see [Combat idle](#combat-idle) |
| `@onready var nav_agent` | `$NavigationAgent3D` |
| `_physics_process()` | `move_and_slide()`, the debug kill key, path drawing, range rings and debug health text |
| `attack(direction)` | Plays the weapon sound, then calls `weapon.attack(direction)` |
| `get_attack_reach()` | How far the attack reaches: `weapon.get_reach()`, the gargoyle returns its `attack_range` |
| `target_in_reach(target)` | Whether `target` is within `get_attack_reach()` (3D distance) |
| `choose_point_in_range(target, reach, flank_angle, min_fraction, max_fraction)` | A random point on the navmesh to attack `target` from, see [Choosing a point](#choosing-a-point) |
| `face_point(point)` | `look_at` at the enemy's own height, skipped when the point is where it stands |
| `choose_random_point()` | A random point anywhere on the enemy's navmesh, spread evenly over its area |
| `@export position_outer_range`, `position_inner_range` | Positioning group, 18 m and 12 m by default; see [Combat position](#combat-position) |
| `outside_outer_range(target)`, `inside_inner_range(target)` | Flat-distance checks against those two ranges |
| `body_size` scaling (`_apply_body_size()`) | Scales `Model` and `CollisionShape3D` from the feet whenever the stats change |

`Enemy._ready()` also calls `stats.rebuild()` before `health.fill()`, turns on
stance-follows-max-health, and records the placed transforms of the model and
collision shape so `body_size` can scale them.

The root is in the `enemy` group, but room clear detection uses the `Enemy`
**class**, not the group. `BaseRoom` counts only enemies whose
`counts_toward_room_clear` is enabled. A non-counted gargoyle can remain as an
active hazard after the room clears, or set `despawn_when_room_cleared` to have
it removed when the counted enemies die. Both options are per instance.
`BaseRoom` removes it through `Enemy.despawn()` (default: `queue_free()`).

### Boss variant and cycles

An enemy with a `boss_variant` (`BossData`, `Scripts/Resources/boss_data.gd`) becomes a
boss when a boss room spawns it as its boss (`BaseRoom` calls `Enemy.become_boss()`);
elsewhere it is ordinary. Only the Big Guy brute has one (`Resources/Bosses/big_guy_boss.tres`),
and the boss room spawns nothing else (`BaseRoom.boss_alone`). `become_boss()` adds a
`BossComponent` (`Scripts/Components/boss_component.gd`) that:

- multiplies `body_size` by `size_multiplier` (1.5), max health by `health_multiplier` (0.85)
  and adds `damage_percent` (-15) to make the boss slightly easier on every floor, then refills
  health. The floor scaling comes on top (from floor 2), so on floor 1 the Big Guy boss has 102
  health instead of 120 and deals 15 % less damage;
- adds the aura: `aura` (default `dark_smoke.tscn`, a copy of `curse_smoke.tscn` with particles
  twice the size that stay fully opaque from 12 % to 75 % of their life instead of fading at once) tinted `aura_tint` (dark purple), radius
  `aura_radius` × size, following the boss until it dies;
- puts a ring timer (`timer_ring.tscn`, one arc, top level so it stays flat) on the floor under
  the boss, `ring_radius` (2 m) × size;
- runs the `cycles` one after another, from the first again after the last, starting
  `start_delay` (1.5 s) after spawning, until the boss dies.

A cycle is a `CycleData` (`Scripts/Resources/cycle_data.gd`): an ordinary `ConditionData`
(duration, `tick_interval`, `on_tick`, `on_expire`, see [Conditions](conditions.md)) plus
`ring_color`. The boss runs it on itself; when it ends the next starts, and the ring shows the
running cycle's time left in its colour. The three in `Resources/Bosses/Cycles/`, run in this order:

| Cycle | Duration | Ring | What it does |
| --- | --- | --- | --- |
| Long-range targeted | 1 s | purple | On end, `ShootBoltEffect`: the wizard's swirl (`swirl_attack_frames`, 7.5 × 7.5 m, 30 m/s, `lifetime` 1.0 s so about 30 m, the wizard's attack sound) along the ground toward where the player is, stopped by walls, 4 damage |
| Sweep-attack | 4 s | orange | Every 0.05 s (`tick_interval`) `SweepAttackEffect`: one halberd-sized swing (3 × 6 m, centre `distance` 2 m × size out), 3 damage, `WEAPON_SLASH` at −8 dB. The first lands opposite the player (`start_offset` 180°), each next one 360° × 0.05 / `sweep_time` (2 s) = 9° on, clockwise: two full rings |
| bullet-barrage | 4 s | pink | Every 0.1 s `ShootBoltEffect`: a 3 × 3 m swirl at 15 m/s, `lifetime` 5 s |
| Skull summon | 5 s | pale green | On end, `SpawnEnemiesEffect`: 3 skulls (below) evenly round the boss, 8 m out, each with a death burst |

Both attack effects have `tint` and `match_cycle_color` (on): run from a cycle, their attacks
take the cycle's `ring_color` (fully opaque unless the cycle's `attacks_use_ring_alpha` is on), so
they match the ring timer. Off, they use their own `tint`. Damage grows with the boss's
`damage_percent`. The boss's own AI (slam) keeps running during
the cycles. All numbers are first guesses for tuning.

### Boss skulls

`Scenes/Characters/Enemies/skull_enemy.tscn`: a small enemy the boss summons to add pressure and
make the player deal with it. The model is `Asset-Scenes/skull.tscn`: the team's
`skeleton_head_enemy.tscn` at 3× size, 1 m up, bobbing under a `FloatBob` node
(`Scripts/Effects/float_bob.gd`: `amplitude` 0.05 in model space, so 0.15 m, `period` 1.6 s,
random start), with an AnimationPlayer whose animations (idle,
move, attack, hurt, die_start, die_end) are empty and an AnimationTree wired like the bat's, so
`EnemyAnimation` runs and the artists can fill the animations in later. Stats
`skull_stats.tres`: 5 health, `move_speed` 4. A `dark_smoke` emitter (`Smoke`, tinted
like the boss aura) sits on it 1 m up. `cash_reward` 0, not counted for the room clear and
removed when the room clears.

Its states are `EnemyIdle`, `EnemyWander`, `EnemyHurt` (0.15 s) and `EnemyDeath` (gone in 0.8 s,
dissolving 0.6). `EnemyWander` (`states/enemy_wander.gd`) walks to random navmesh points between
`min_distance_share` and all of `wander_radius` away (default 0.3 × 8 m; the skull uses 0.5 ×
16 m and pauses 0.2–0.4 s); `Enemy.combat_state_name()` sends an enemy with
a wander state and no combat states there, so it never takes a combat token or melees.
`get_attack_reach()` is 0 without a weapon.

Its behaviour comes from the conditions the summon gives it (`Resources/Bosses/Skull/`):
`skull_lifetime.tres` (8 s, on end `KillHolderEffect`: it dies the normal way) and
`skull_barrage.tres` (every 0.8 s `ShootBoltEffect`: a pale green 1.5 × 1.5 m swirl at 12 m/s,
2 s lifetime, 1 damage).

Floor scaling: the boss gets the room's `enemy_scaling` like every placed enemy, and the cycle
effects multiply their damage by its `damage_percent` (+30 % per floor). Summoned skulls get it
from `SpawnEnemiesEffect` (`scale_with_floor`, on) through `BaseRoom.scale_enemy()`, but without
the health part (`scale_health_with_floor`, off), so they keep 5 health and their shots grow.

### Gargoyle crumble

A static gargoyle (`GargoyleEnemy`) is never simply removed: when it is killed
(`EnemyDeath` calls `Enemy.dissolve_away()`, which the gargoyle overrides) or its
room clears (`despawn()`, with its own dust burst from the death effect), it
calls `crumble()`. Its shots stop, the ruined statue (`broken_model`,
`Assets/3D/import/Gargoyle/gargoyle_broken.glb`) is put where its model is
(`model`, default the `gargoyle_static` child, at its 1.7 scale), a StaticBody3D
on the World layer with the statue's capsule keeps the spot solid, and the statue
dissolves away over the ruin. The ruin's meshes get a copy of the statue's
material (`gargoyle.tres`, toon shading) with their own texture, so both are lit
the same. The statue dissolves with `Dissolve` (`crumble_time` 0.8 s, dust-grey
`crumble_color`). `crumble_sound` is empty until the team's sound arrives. The
ruin stays until the room is unloaded. The walking gargoyle and the
`gargoyle_statue.tscn` prop do not crumble.

### Debug kill

When `DebugUI.visible` is true, pressing `interact` (`E`) inside
`Enemy._physics_process()` emits `killed` and calls `queue_free()` directly.
This does **not** go through the death state, award cash, or play an animation.
It exists so a developer can clear a room, and it ships in normal builds. See
[NP-023](known-problems.md#np-023-debug-console-cheats-ship-enabled).

### Stuck removal

Added 2026-12-16 for crowded rooms. `Enemy._check_stuck()` runs after
`move_and_slide()`: an enemy that counts toward the room clear and has been off
the floor, or more than `stuck_navmesh_distance` (1 m, flat) from its navmesh, for
`stuck_time` (3 s) in a row is removed the way the debug kill does it (`killed`,
then `queue_free()`): no coins, no on-kill effects, and the room count goes down.
A breadcrumb "Stuck enemy removed" is printed. Off with `removed_when_stuck`; the
stationary gargoyle turns it off itself. A room with no navmesh (the hub) never
removes anyone.

### Debug path

While `DebugUI.visible` is true, `Enemy._physics_process()` sets
`nav_agent.debug_enabled`, so Godot draws each enemy's navigation path to its
target. In `EnemyCombatPursue` and `EnemyCombatPosition` the path ends at the
chosen point; `EnemyCombat` heads straight for the player. Godot only draws it in
debug builds (run from the editor or a debug export).

### Debug range rings

While the debug menu is open, `Enemy._update_range_rings()` draws two rings on the
ground around the player for every enemy: **green** for `position_inner_range`,
**red** for `position_outer_range`. They draw through walls, and are rebuilt every
frame, so changing the ranges in the editor's Remote inspector shows at once.
Enemies with the same ranges draw on top of each other. The ring mesh is only
made the first time the menu opens.

### Debug health

An enemy with `show_debug_health` on shows `current / max` health as a billboard
above its collision shape while the debug menu is open. The label is made the
first time it is shown. The big boss (`BaseRoom._make_big_boss()`) enables it.

---

## State machine

`StateMachine` (`Scripts/Utility/state_machine.gd`) is shared by the player and
every enemy. Its states extend `State` (`Scripts/Utility/state.gd`).

1. `character = get_parent()` (the player or enemy body). States reach it as
   `get_parent().character`.
2. Every child that is a `State` is stored under its lower-case node name, and
   its `state_transitioned` signal is connected.
3. It connects to the character's `HealthComponent`: `staggered` switches to the
   exported `hurt_state` (ignored while already hurt or dead), `died` switches to
   the exported `death_state` from any state. No state wires damage itself.
4. The exported `initial_state` is entered.
5. `_process` and `_physics_process` call the current state's matching method.
6. A transition is accepted only from the current state and only to a known
   lower-case name. `change_to(state)` switches directly.
7. Every change emits `state_changed(state)`, which `EnemyAnimation` listens to.

Enemy scenes set `hurt_state = EnemyHurt` and `death_state = EnemyDeath`. Every
chaser starts in `EnemyIdle` (fall, then fight); the static gargoyle starts in its
custom `EnemyIdle` state. Its custom idle/combat/windup states do not navigate or
add gravity, while recovery, hurt, and death use the shared enemy scripts.

### States

| State | Script | Behaviour |
| --- | --- | --- |
| `EnemyCombatIdle` | `enemy_combat_idle.gd` | Stand facing the player; attack if in reach, walk back if beyond the outer range, chase with a token, else pursue when a random timer runs out |
| `EnemyCombatPursue` | `enemy_combat_pursue.gd` | Pick a point in reach of the player (or, sometimes, anywhere) and walk to it; attack if the player comes in reach, walk back if beyond the outer range, chase with a token |
| `EnemyCombatPosition` | `enemy_combat_position.gd` | Walk back toward the player until within the inner range, so the enemy is rarely off-screen; never attacks |
| `EnemyCombat` | `enemy_combat.gd` | **Token holder.** Chase straight at the player and attack on reach; returns to the normal loop if it has no token |
| `EnemyCombatRetreat` | `enemy_combat_retreat.gd` | Back away from a player who is too close, then return to idle. See [Retreat](#retreat) |
| `EnemyWindup` | `enemy_windup.gd` | Stop, face the player, wait `windup_time` |
| `EnemyRecovery` | `enemy_recovery.gd` | Strike once, stand still for `recovery_time`, then `EnemyIdle` |
| `EnemyHurt` | `enemy_hurt.gd` | Stop, wait `stun_time` |
| `EnemyDeath` | `enemy_death.gd` | Emit `killed`, award cash, remove collision, despawn |
| `EnemyIdle` | `enemy_idle.gd` | Fall to the floor, then ask `Enemy.combat_state_name()` for the next state |
| `EnemyIdle` (static gargoyle) | `gargoyle_enemy_idle.gd` | Stay still briefly, then enter stationary ranged combat |
| `EnemyCombat` (static gargoyle) | `gargoyle_enemy_combat.gd` | Track/check a player, or start static firing without a target |
| `EnemyWindup` (static gargoyle) | `gargoyle_enemy_windup.gd` | Telegraph; tracking rechecks line of sight, static mode needs no player |

The chaser loop for the melee enemies (being tuned in playtesting, will change):

```text
                         too close + bravery roll
EnemyIdle ── landed ──► combat_state_name() ───────────► EnemyCombatRetreat
    ▲                         │  ▲                              │ end
    │                         │  └──────────────────────────────┘
    │                         ├─ holds a token ─────────► EnemyCombat
    │                         └─ otherwise ─────────────► EnemyCombatIdle
    │                                                          │ timer
    │                                                          ▼
    │                                                   EnemyCombatPursue
    │      beyond outer range (from idle or pursue)             │ in reach
    │              ┌───────────────────────────────────────────┘
    │              ▼
    │      EnemyCombatPosition ── within inner range ──► EnemyCombatIdle
    │
    │      EnemyCombatIdle / Pursue ── in reach ──► EnemyWindup
    │                                                   │ windup_time
    │                                                   ▼
    └── recovery_time ─────────────────────────── EnemyRecovery
                                                        │ enter
                                                        └── strike once

Any state but Hurt and Death
    staggered ──────────────► EnemyHurt
                                  │ stun_time
                                  ▼
                              EnemyIdle

Any state
    died ───────────────────► EnemyDeath ──► killed + despawn
```

`EnemyIdle` is connected to damage too, but it transitions out as soon as it
lands. `EnemyDeath` is not connected to damage; the health check in
`EnemyHurt` is the death trigger.

The idle, combat, pursue, position, retreat and windup states go back to
`EnemyIdle` when the enemy leaves the floor; `EnemyIdle` falls first. Recovery,
hurt and death do not.

### Combat idle

`EnemyCombatIdle` is the enemy standing between moves. On enter it starts a
random timer between `min_wait_time` and `max_wait_time` (exports, 0.05–0.3 s).
Each physics frame it stops, looks for the player if it has none yet, and then:

- if it holds a combat token, goes to `EnemyCombat` and chases straight on;
- if `enemy.target_in_reach(player)`, goes to `EnemyWindup`;
- if `enemy.outside_outer_range(player)`, goes to `EnemyCombatPosition`;
- otherwise faces the player and counts the timer down;
- when the timer runs out, goes to `EnemyCombatPursue`.

`BaseRoom` hands out `combat_tokens` (2 by default) deferred, closest to the
player first, with at least one elite holding one if an elite is present. In a
boss room the Big Guy (`boss_enemy_scene`) always takes one first and keeps it
until it dies, so one token is left for the rest. A token
holder chases directly; the rest circle. When a holder dies its token goes to
another enemy.

### Combat pursue

`EnemyCombatPursue.enter()` sets the navigation target to one of:

- with chance `random_move_propability` (export, 0.3): `enemy.choose_random_point()`,
  anywhere on the navmesh, so enemies sometimes wander off instead of pressing in;
- otherwise `enemy.choose_point_in_range(player, enemy.get_attack_reach(), flank_angle)`
  (`flank_angle` export, 90°).

Each physics frame:

- with no player, goes back to `EnemyCombatIdle`;
- if it holds a combat token, goes to `EnemyCombat`;
- if the player is within reach, stops and goes to `EnemyWindup`;
- if `enemy.outside_outer_range(player)`, goes to `EnemyCombatPosition`;
- when `nav_agent.is_navigation_finished()`, goes back to `EnemyCombatIdle`;
- otherwise moves toward the next path point at `stats.total.move_speed`. The
  direction is **flat** (`y = 0`), so a path point a little above the enemy's
  origin never lifts it off the floor (that sent the walking gargoyle back to
  `EnemyIdle` every few frames);
- **stuck check:** it measures *progress*, the enemy's real movement
  (`get_real_velocity()`, flat) along the direction it wants to go. Below 20% of
  `move_speed` for `stuck_time_max` (0.2 s), it counts as stuck and goes back to
  `EnemyCombatIdle`; normal progress resets the timer. Progress, not speed, so an
  enemy sliding sideways along another or jittering in a crowd counts as stuck.

The navmesh does not know about other enemies, so a new path from a stuck enemy
can run through the same crowd again; in a tight clump some bats keep getting
stuck. The random-point pursues often free them.

The point is picked once, on enter. A player who walks away is caught up with by
the next idle → pursue round.

The agent's `target_desired_distance` must be small (0.5 m on every chaser).
"Finished" means within that distance of the point; at the old 3.0 m an enemy
could stop up to 3 m short of a point that is already near the edge of reach,
then loop between idle and pursue without ever attacking.

### Combat position

`EnemyCombatPosition` brings an enemy that has strayed too far back near the
player, so it never spends long off-screen. The ranges are exports on `Enemy`
(Positioning group), measured flat from the player:

| Export | Default | Meaning |
| --- | --- | --- |
| `position_outer_range` | 18 m | Beyond this, `EnemyCombatIdle` and `EnemyCombatPursue` switch to `EnemyCombatPosition` |
| `position_inner_range` | 12 m | `EnemyCombatPosition` walks back until the enemy is within this, then goes to `EnemyCombatIdle` |

The gap between the two keeps an enemy near the edge from flipping between states.
Windup, recovery and hurt never check the ranges, so a started attack is never
cancelled. Set them per enemy on the root node's Inspector, or change the
defaults in `enemy_base.gd`; the [debug rings](#debug-range-rings) show them.
Keep the inner range above the enemy's reach, since this state never attacks.

`EnemyCombatPosition.enter()` picks a point with
`enemy.choose_point_in_range(player, enemy.position_inner_range, flank_angle)`
(`flank_angle` export, 30°), on the enemy's own side of the player, and remembers
where the player stood. Each physics frame:

- with no player, goes back to `EnemyCombatIdle`;
- once `enemy.inside_inner_range(player)`, goes to `EnemyCombatIdle`;
- picks a new point when navigation is finished, when the player has moved more
  than half the inner range from where they stood at the last pick (so it
  follows a moving player instead of walking to where they were), or when stuck
  (same progress check as pursue). It does not give up to idle, which would send
  it straight back here;
- otherwise walks the flat direction to the next path point.

`EnemyAnimation` plays the move animation in it.

### Choosing a point

`Enemy.choose_point_in_range(target, reach, flank_angle)` returns a global
position on the navmesh from which an attack of `reach` can hit `target`:

1. Takes the enemy's current side of the target (the flat direction from the
   target to the enemy).
2. Up to `POINT_TRIES` (8) times, picks a random angle within ±`flank_angle`
   degrees of that side and a random distance between 0.2 and 0.6 of `reach` by
   default (`min_reach_fraction`/`max_reach_fraction`; the retreat passes 0.6–0.9).
   0 keeps the enemy on the straight line, 90 lets it go out to either side, 180
   anywhere round the target.
3. Snaps the point to the navmesh with `NavigationServer3D.map_get_closest_point`.
   It is kept if the snap moved it at most `MAX_SNAP_DISTANCE` (0.5 m, otherwise
   the point was off the ground) and it is still within `reach` of the target,
   both measured flat.
4. If no try is kept, returns the navmesh point closest to the target.

The top of the band leaves room for the agent stopping
`target_desired_distance` short of the point and keeps the enemy inside its
reach. The fallback when every try is off the ground is the navmesh point closest
to the target, not a straight-line point. Line of sight is not checked.

### Reach

`Weapon.get_reach()` (`weapon_component.gd`) is how far from the wielder an attack
can hit:

```text
attack_distance + attack_size.y × stats.attack_size × hitbox_scale / 2 + (attack_velocity + stats.attack_velocity) × attack_lifetime
```

where the hitbox spawns, plus the front half of its length (scaled to the drawn
frame by `AttackFrames.scale_of()`), plus how far it travels. The wielder's own
velocity is left out, enemies stand still when they strike. With the current
weapons: bat 1.5 + 0.94 + 1.25 = **3.69 m**, ghost 3 + 2.07 + 0.75 = **5.82 m**,
walking gargoyle 3 + 1.5 + 1.875 = **6.4 m**, wizard/lil guy 1.5 + 0.43 + 18 =
**19.93 m**. The hitbox's width is not counted, so a wide attack can still hit
slightly outside reach on the diagonal.

Attacks are checked before distance, so an enemy whose reach is longer than its
`position_outer_range` (18 m) attacks from beyond it and does not walk closer. The
wizard's reach is about 19.9 m (see
[NP-066](known-problems.md#np-066-the-wizard-attacks-from-beyond-its-outer-range)).

### Retreat

`EnemyCombatRetreat` backs away from a player who came too close: within
`Enemy.too_close_share` (0.5) of its reach, about 10 m for the wizard. `Enemy.bravery`
is how likely it is to stay: 1 never retreats (the default), 0 always does. The
wizard, lil guy, knight, rogue and wild card have 0.25, the walking gargoyle 0.6,
the bat 0.75 and the ghost 0.9.

- Decided in `Enemy.combat_state_name()`, which only `EnemyIdle` calls, so it is rolled
  once after each attack, stagger or landing, never every frame.
- Picks a point 60% to 90% of its reach from the player on its own side, so it can
  attack again on arrival. Does not attack on the way.
- Cornered (no such point): it stays and fights.
- Ends on arrival, when stuck or after `max_time` (2 s), in `EnemyCombatIdle`.
- The static gargoyle has its own idle state and never retreats.

### Token combat

`EnemyCombat` is the straight chase used by token holders. `EnemyCombat.enter()`
caches the body and looks up the first node in the `player` group.

Each physics frame:

- if the body is not on the floor, transitions to `EnemyIdle`;
- zeroes velocity;
- looks up the player again if it was null;
- without a token, returns to `EnemyCombatIdle`;
- if the player is within reach, goes to `EnemyWindup`;
- otherwise sets the navigation target to the player's position, takes the next
  path point, faces it with the guarded `face_point()`, and moves at
  `stats.total.move_speed` with a flat direction.

Unlike pursue, it does not pick a flanking or random point; it keeps walking at
the player until it can strike. It is also what used to be documented as the unused
`EnemyCombat`; the token system now turns it on for up to `combat_tokens` enemies
per room.

### Windup

`EnemyWindup`:

- returns to idle if it leaves the floor;
- stops horizontal movement;
- keeps turning toward the player for the whole windup;
- adds physics delta to a local timer;
- enters `EnemyRecovery` at `enemy.get_windup_time()` (the weapon's `windup_time`;
  the gargoyle overrides it with its stat).

It does not re-check range. A player who runs away during the windup is still
swung at.

### Recovery

`EnemyRecovery` is the **only** state that attacks:

- caches the body;
- zeroes velocity;
- resets its timer;
- computes a direction to the player, or zero if there is no player;
- calls `enemy.attack(direction)` immediately on entry;
- keeps the body still while the timer runs;
- returns to `EnemyIdle` at `enemy.get_recovery_time()`: the weapon's cooldown,
  `recovery_time` shortened by attack speed (the gargoyle reads its stat).

Because the strike happens on entry, an enemy staggered during windup never
attacks. The weapon's own cooldown can still suppress the strike if it has not
finished; no attack is queued. Since the recovery lasts the weapon's own cooldown,
this no longer happens in the normal windup, strike, recovery loop.

### Hurt

`EnemyHurt`:

- caches the body and zeroes velocity;
- sets `stun = stun_time`;
- counts the stun down and transitions to `EnemyIdle` when it ends.

Death comes from the machine on `died`, not from this state.

`EnemyIdle` falls to the floor and then resumes combat. There are no i-frames:
another hit can re-enter hurt immediately.

### Death

`EnemyDeath.enter()`:

1. Sets `collision_layer = 0` so the body cannot be hit or block movement.
2. Emits `killed`, which decrements the room's enemy count.
3. Plays the enemy's `death_sound` and calls `enemy.die()`, the death every
   character shares (`Character.die()`): it drops `cash_reward` coins (plus the
   Ring of Greed's `cash_gain`) and spawns the death effect round the body. See
   [Effects](effects.md).
4. Starts a despawn timer and frees the body when it expires.

The body is still visible while it despawns. There is no loot drop or score
counter. `GameManager.enemies_killed()` exists but is never called, so
kill statistics stay zero. See
[NP-030](known-problems.md#np-030-kill-and-run-statistics-never-update).

The despawn timer uses `SceneTree.create_timer()` defaults and therefore
continues while paused. See
[NP-020](known-problems.md#np-020-attack-and-despawn-timers-expire-while-paused).

---

## Gargoyle firing and projectile

`GargoyleEnemy` extends `Enemy`, keeps the required `NavigationAgent3D` child,
but does not use navigation, floor checks, or movement. Its exported
`firing_mode` has **Track Player** and **Static Direction** options:

- Tracking mode turns toward the player, waits for the attack interval, and
  checks the 75 m horizontal range and world-only line of sight before windup.
- Static mode captures the room instance's world-facing local `+Z` direction on
  ready. It repeats its attack cycle without requiring a player and does not
  turn, range-check, or target-check. Rotate the placed instance to aim it.

Both modes use the configured windup and recovery timing. `EnemyRecovery` calls
the overridden `GargoyleEnemy.attack()`, which creates a fireball at `Muzzle`.
`Fireball3D` travels at 10 m/s by default, uses a 9 s lifetime, collides with
World or Player, damages the player's `HealthComponent` with
`stats.total.attack × (1 + damage_percent / 100)`, and points its visible flame
along the shot direction. World geometry can stop either mode's shots.

Decorative gargoyles use `gargoyle_statue.tscn`, which has static collision but
no `Enemy` script and therefore never participates in room clear counting.

---

## Navigation

Every chasing enemy (bat, wizard, knight, rogue, lil guy, wild card, ghost and
walking gargoyle) uses `NavigationAgent3D` and a baked navigation mesh.
Gargoyles keep the agent node because `Enemy` expects it, but their custom states
never request a path. Room scenes with enemy spawn areas include navigation
regions for the dynamically spawned chasers.

Consequences:

- An enemy placed in a room without a navigation region will not find a path;
  `get_next_path_position()` returns the current position and the enemy stands
  still (or logs `look_at` errors).
- The agent must be able to reach the room's playable floor. Walls and props
  affect the bake.
- The agent target distance is 0.5 m on every chaser, so they walk onto the point
  `EnemyCombatPursue` or `EnemyCombatPosition` picked. Attacks start from
  `target_in_reach`, not from the agent; see [Combat pursue](#combat-pursue).
- The combat states turn with `Enemy.face_point`, which skips the turn when the
  point is where the enemy stands. `EnemyWindup` still calls `look_at` directly
  with the player's position. If that point has the same horizontal position as
  the enemy, Godot logs
  `ERROR: Node origin and target are in the same position, look_at() failed.`
  See
  [NP-024](known-problems.md#np-024-enemy-chase-can-spam-look-at-errors).

### Physical collision

Enemy bodies are layer 3 (value 4), mask World + Enemy (value 5). The player is
on layer 2 and its mask includes Enemy:

- the player can physically collide with enemy bodies;
- enemies collide with world geometry and one another, but their body mask does
  not include the Player layer;
- melee attacks use a separate area mask and can still hit enemies;
- fireballs use their World + Player mask and ignore Enemy.

---

## Animation

`EnemyAnimation` is a separate node on the bat, ghost, walking gargoyle and the
lil guy family (knight, rogue, wild card inherit it). On ready it searches the
enemy for an `AnimationTree`, activates it, and switches it to **manual**
processing. `_process` advances the tree by `delta * speed`, and the state
machine's `state_changed` signal picks the animation:

| State | Animation | Speed |
| --- | --- | --- |
| `EnemyWindup` | attack, cut to start | scaled so the strike frame lands at the end of windup |
| `EnemyRecovery` | attack, continuing | scaled so the last frame lands at the end of recovery |
| `EnemyCombat`, `EnemyCombatPursue`, `EnemyCombatPosition`, `EnemyCombatRetreat` | move | 1.0 |
| `EnemyCombatIdle` | idle (the default case) | 1.0 |
| `EnemyHurt` | hurt | 1.0 |
| `EnemyDeath` | death start, then optional death end | 1.0 |
| Everything else | idle | 1.0 |

`strike_frame` is an exported frame number. At 0, the animation is split
proportionally between windup and recovery. The bat uses frame 20, the ghost 34,
the walking gargoyle 65, the wizard 60 and the lil guy family 16. The exported
animation names must exist in the model's tree. The bat can also drop its lifted
model to the ground on death (`death_fall_time`, 0.77 s).

The player uses a separate `PlayerAnimation` controller with its own animation
tree.

The static gargoyle is a static mesh and has no `EnemyAnimation` node; its muzzle light
and fireball provide the attack telegraph and feedback.

The walking gargoyle's tree (`gargoyle_anim_tree.tres`) names its states `idle`,
`move`, `attack`, `hurt` and `die_start`, which match `EnemyAnimation`'s defaults;
`death_end_animation` is empty (one death animation) and `strike_frame` is 65.
Its transitions must be **Enabled**, not Auto, except Start → idle and
die_start → End: an Auto transition with no condition makes the tree leave the
state `EnemyAnimation` started on its own.

---

## Enemy catalogue

| Enemy | Health | Speed | Attack | Windup | Recovery | Stance | Cash | Placed? |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Bat | 5 | 7 | 1 | 0.35 s | 0.25 s | 1 | 1 | Dynamically spawned in rooms with enemy spawn areas |
| Wizard | 4 | 12 | 2 (weapon) | 0.8 s | 1.5 s | 1 | 1 | Dynamically spawned in rooms with enemy spawn areas |
| Knight | 4, 9 or 19 (helmet) | 12 | 4+ (Sword + item attack) | 0.6 s | 0.55 s (less with attack speed) | 1 | 1 | Dynamically spawned in rooms with enemy spawn areas |
| Rogue | 4 | 12 | 2 (Dagger + item attack) | 0.4 s | 0.2 s (less with attack speed) | 1 | 1 | Dynamically spawned in rooms with enemy spawn areas |
| Lil guy | 4 | 12 | 2 (weapon) | 0.65 s | 0.35 s | 1 | 1 | Template only; not spawned directly |
| Wild card | 4 base (big boss scaling on top) | 12 | Random weapon/gear | weapon's | weapon's | 1 | 1 | Boss room every 5th floor, as the big boss |
| Ghost | 15 | 6 | 5 | 0.6 s | 1.2 s | 5 | 2 | Additional dynamic spawn in elite rooms |
| Walking gargoyle | 20 | 7 | 5 (weapon) | 0.6 s | 1.2 s | 1 | 1 | Additional dynamic spawn in elite rooms |
| Static gargoyle | 10 | 0 | 1 | 0.8 s | 0.7 s | 4 | 1 | Authored in Combat 04, 07, 08, Elite 02, and Boss 01 |

The ghost's weapon supplies its 4 × 6 m attack, 3.0 m distance, 3.0 m/s travel
and red tint. Its scene overrides the death animation name (`death`), the despawn
time (2.0 s) and the model scale (1.3). It is otherwise the same chaser AI.
Gargoyle firing and room-clear settings can be changed per scene instance. The
knight's random helmet changes its health and sometimes strength, attack speed or
crit chance; the wild card's gear is random on every spawn.

---

## Adding or changing an enemy

1. Duplicate `bat_enemy.tscn`, `ghost_enemy.tscn`, `walking_gargoyle_enemy.tscn`
   or `lil_guy_enemy.tscn` in the FileSystem dock. Keep the model in its own
   scene under `Scenes/Characters/Enemies/Asset-Scenes/` that *instances* the
   `.glb` (as `bat.tscn` does). Making the imported model local copies the mesh,
   textures and animations into the scene as text (the old moving gargoyle was
   966 KiB).
2. Duplicate the matching `CharacterStats` resource if the numbers differ, and
   assign it to the `StatsComponent` node's `base`.
3. Assign the required components on the root. Chasers need a `Weapon`; every
   enemy needs `HealthComponent` and `NavigationAgent3D` because of the shared
   base script. The state machine expects all state nodes to remain children of
   `StateMachine`, and needs `hurt_state` and `death_state` set. A modular enemy
   also needs an `EnemyEquipment` node with a loadout.
4. Keep `initial_state` set; chasers start in `EnemyIdle`. A chaser needs
   `EnemyCombatIdle`, `EnemyCombatPursue`, `EnemyCombatPosition`,
   `EnemyCombatRetreat` and `EnemyCombat` nodes under `StateMachine` (with those
   names: `EnemyIdle` and `combat_state_name()` transition by name, and a missing
   name is silently ignored), and a small `target_desired_distance` on its agent.
5. Set `stance` in the enemy's stats `.tres`; set `cash_reward`, `bravery`, the
   hurt state's `stun_time` and any audio exports on the scene. Set
   `is_elite` for elite extras.
6. Place chasers under a room with a baked `NavigationRegion3D`. A stationary
   gargoyle does not need a path, but keep the agent node.
7. To spawn it as a regular enemy, add it to `BaseRoom.spawn_enemies`; as an
   elite extra, add it to `BaseRoom.elite_extra_enemies`.
8. Set room-clear participation on the instance if needed, then test in the full
   game, not only with **Play Scene**: room counting, loot,
   and doors depend on `BaseRoom` and `RunManager`. Add the scene to
   `Scripts/Effects/effect_catalog.gd` so the loading screen warms it.

Enemy scenes are found recursively as class `Enemy` by
`BaseRoom.find_children("*", "Enemy", true, false)`. A body without the
`Enemy` class is invisible to room clearing.

For the complete room workflow, see [Adding a room](guides/adding-rooms.md).

---

## Known enemy limitations

- There is still no dedicated boss character or terminal victory state. The only
  boss is the scaled wild-card placeholder every fifth floor, and it is easy to
  kite (see [NP-071](known-problems.md#np-071-the-big-boss-is-too-easy-to-kite)).
- The ghost and walking gargoyle are elite-room extras rather than default enemies.
- Enemies do not avoid each other; the navmesh ignores them, so crowds jam (see
  [Combat pursue](#combat-pursue)).
- `BaseRoom` discovers and counts enemies once during `_ready()`; enemies added
  later are not included automatically.
- `look_at` errors can still spam in `EnemyWindup` when the player's point
  coincides with the body.
- No ordinary enemy health bar (the big boss has debug-only text), aggro
  indicator, patrol, or group AI.
- Melee enemy attacks can damage other enemies; gargoyle fireballs ignore them.
- Debug `E` kills bypass cash, animation, and death state.

The complete register is in [Known problems](known-problems.md).

*China #1*
