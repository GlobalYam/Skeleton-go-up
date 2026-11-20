# Enemies

The project has three enemy types: **bat**, **ghost**, and **gargoyle**. Bats are
the default enemies spawned in rooms with an `EnemySpawnArea`; elite rooms can
also spawn ghosts. Gargoyles are authored into selected combat, elite, and boss
scenes. Bats and ghosts chase and use melee attacks. Gargoyles are stationary
ranged enemies with player-tracking and static-direction modes, and fire
`Fireball3D` projectiles.

Room-clear counts, collision layers, and the gargoyle room-clear options are
described below. The run has encounters across combat, elite, and boss rooms,
but there is no unique scripted boss character or final win state.

---

## Scenes and resources

| Asset | Path | Used by |
| --- | --- | --- |
| Bat body | `Scenes/Characters/Enemies/bat_enemy.tscn` | Spawned by `BaseRoom` in rooms with enemy spawn areas |
| Bat model | `Scenes/Characters/Enemies/bat.tscn` | `bat_enemy.tscn` |
| Bat stats | `Resources/Characters/Enemy/bat_stats.tres` | `bat_enemy.tscn` |
| Ghost body | `Scenes/Characters/Enemies/ghost_enemy.tscn` | Additional enemy in elite rooms at qualifying depths |
| Ghost model | `Scenes/Characters/Enemies/ghost.tscn` | `ghost_enemy.tscn` |
| Ghost stats | `Resources/Characters/Enemy/ghost_stats.tres` | `ghost_enemy.tscn` |
| Gargoyle enemy | `Scenes/Characters/Enemies/gargoyle_enemy.tscn` | Authored encounters in Combat 07, Elite 02, and Boss 01 |
| Gargoyle statue prop | `Scenes/Characters/Props/gargoyle_statue.tscn` | Decorative placements; not counted as an enemy |
| Gargoyle stats | `Resources/Characters/Enemy/gargoyle_enemy_stats.tres` | `gargoyle_enemy.tscn` |
| Fireball | `Scenes/Dynamics/fireball_3d.tscn`, `Scripts/Combat/fireball_3d.gd` | Gargoyle ranged attacks |
| Base script | `Scripts/Characters/Enemies/enemy_base.gd` | Bat, ghost, and gargoyle bodies |
| State machine | `Scripts/Utility/state_machine.gd` (shared with the player) | Enemy state machines |

`Scenes/Characters/Enemies/Slime.tscn1858409884.tmp` is an editor temporary
file, not a usable scene. See
[NP-047](known-problems.md#np-047-a-committed-editor-temp-file-remains).

All three enemy bodies use `collision_layer = 4` (Enemy) and
`collision_mask = 5` (World + Enemy). `Fireball3D` uses layer `0`, mask `3`
(World + Player), so enemy bodies do not block their own projectiles.

---

## Stats

Enemies use the same `CharacterStats` resource as the player
(`bat_stats.tres`, `ghost_stats.tres`), assigned to the `base` of their
`StatsComponent` node. Only a few fields are read by the AI or damage code.
Since chunk W1 a melee enemy's damage, reach and timing come from the
`WeaponData` on its `Weapon` (`Resources/Weapons/bat_unarmed.tres`,
`ghost_unarmed.tres`; the ghost holds a spear, but it cannot be swapped, so it
counts as the ghost's unarmed attack for now), see [Combat](combat.md#weapons). The `attack`,
`windup_time` and `recovery_time` stats are then not read; strategies that add to
`attack` or `attack_speed` still apply on top of the weapon.

### Bat

| Field | Value | Read? |
| --- | --- | --- |
| `max_health` | 5 | Yes |
| `move_speed` | 7 | Yes, chase speed |
| `attack` | 1 (default) | Only its bonus; damage 1 is on `bat_unarmed.tres` |
| `windup_time` | 0.35 s | No; 0.35 s is on `bat_unarmed.tres` |
| `recovery_time` | 0.25 s | No; 0.25 s is on `bat_unarmed.tres` |
| `attack_speed` | 0 (default) | Yes, shortens the weapon cooldown |
| `attack_size` | 1 | No |
| `defence` | 1 | No |
| `crit_chance` | 10 | No |
| `crit_multi` | 1.5 | No |
| `iframes` | 10 | No |
| `life_steal` | 0 | No |
| `stance` | 0 (default) | Yes, every hit staggers |

### Ghost

| Field | Value | Read? |
| --- | --- | --- |
| `max_health` | 15 | Yes |
| `move_speed` | 6 | Yes |
| `attack` | 5 | Only its bonus; damage 5 is on `ghost_unarmed.tres` |
| `windup_time` | 0.6 | No; on `ghost_unarmed.tres` |
| `recovery_time` | 1.2 | No; on `ghost_unarmed.tres` |
| `stance` | 5.0 | Yes |
| `cash_reward` | 2 (scene override) | Yes |
| `despawn_time` | 2.0 (scene override) | Yes |
| weapon `attack_distance` | 3.0 (`ghost_unarmed.tres`) | Yes |
| weapon `attack_velocity` | 1.5 (`ghost_unarmed.tres`) | Yes |

The bat uses the defaults `stance = 0.0`, `cash_reward = 1`, and
`despawn_time = 1.5`. Its scene overrides the hurt state's `stun_time` to 0.15;
the ghost uses the default 1.0.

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
| `@export var cash_reward: int` | Cash added to the player on death |
| `@export var counts_toward_room_clear: bool` | Whether `BaseRoom` waits for this enemy's `killed` signal; defaults to `true` |
| `@export var despawn_when_room_cleared: bool` | If not counted, whether `BaseRoom` removes it on clear; defaults to `false` |
| `@onready var nav_agent` | `$NavigationAgent3D` |
| `_physics_process()` | `move_and_slide()`, the debug kill key and the debug path drawing |
| `attack(direction)` | Forwards to `weapon.attack(direction)` |
| `get_attack_reach()` | How far the attack reaches: `weapon.get_reach()`, the gargoyle returns its `attack_range` |
| `target_in_reach(target)` | Whether `target` is within `get_attack_reach()` (3D distance) |
| `choose_point_in_range(target, reach, flank_angle)` | A random point on the navmesh to attack `target` from, see [Choosing a point](#choosing-a-point) |
| `face_point(point)` | `look_at` at the enemy's own height, skipped when the point is where it stands |

The root is in the `enemy` group, but room clear detection uses the `Enemy`
**class**, not the group. `BaseRoom` counts only enemies whose
`counts_toward_room_clear` is enabled. A non-counted gargoyle can remain as an
active hazard after the room clears, or set `despawn_when_room_cleared` to have
it removed when the counted enemies die. Both options are per instance.

### Debug kill

When `DebugUI.visible` is true, pressing `interact` (`E`) inside
`Enemy._physics_process()` emits `killed` and calls `queue_free()` directly.
This does **not** go through the death state, award cash, or play an animation.
It exists so a developer can clear a room, and it ships in normal builds. See
[NP-023](known-problems.md#np-023-debug-console-cheats-ship-enabled).

### Debug path

While `DebugUI.visible` is true, `Enemy._physics_process()` sets
`nav_agent.debug_enabled`, so Godot draws each enemy's navigation path to its
target. In `EnemyCombatPursue` the path ends at the chosen point. Godot only draws
it in debug builds (run from the editor or a debug export).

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

Enemy scenes set `hurt_state = EnemyHurt` and `death_state = EnemyDeath`. Bat and
ghost start in `EnemyIdle` (fall, then fight); the stationary gargoyle starts in its custom
`EnemyIdle` state. Its custom idle/combat/windup states do not navigate or add
gravity, while recovery, hurt, and death use the shared enemy scripts.

### States

| State | Script | Behaviour |
| --- | --- | --- |
| `EnemyCombatIdle` | `enemy_combat_idle.gd` | Stand facing the player; attack if in reach, else pursue when a random timer runs out |
| `EnemyCombatPursue` | `enemy_combat_pursue.gd` | Pick a point in reach of the player and walk to it; attack if the player comes in reach |
| `EnemyCombat` | `enemy_combat.gd` | **Unused, kept for now.** The old chase straight at the player |
| `EnemyWindup` | `enemy_windup.gd` | Stop, face the player, wait `windup_time` |
| `EnemyRecovery` | `enemy_recovery.gd` | Strike once, stand still for `recovery_time`, then `EnemyIdle` |
| `EnemyHurt` | `enemy_hurt.gd` | Stop, wait `stun_time` |
| `EnemyDeath` | `enemy_death.gd` | Emit `killed`, award cash, remove collision, despawn |
| `EnemyIdle` | `enemy_idle.gd` | Fall to the floor, then enter `EnemyCombatIdle` |
| `EnemyIdle` (gargoyle) | `gargoyle_enemy_idle.gd` | Stay still briefly, then enter stationary ranged combat |
| `EnemyCombat` (gargoyle) | `gargoyle_enemy_combat.gd` | Track/check a player, or start static firing without a target |
| `EnemyWindup` (gargoyle) | `gargoyle_enemy_windup.gd` | Telegraph; tracking rechecks line of sight, static mode needs no player |

The bat and ghost loop (being tuned in playtesting, will change):

```text
EnemyIdle ── landed ──► EnemyCombatIdle ── timer ──► EnemyCombatPursue
    ▲                     │      ▲                     │        │
    │          in reach   │      └──── arrived ────────┘        │ in reach
    │                     ▼                                     │
    │                 EnemyWindup ◄─────────────────────────────┘
    │                     │ windup_time
    │                     ▼
    └── recovery_time ─ EnemyRecovery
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

Every state that is not on the floor goes back to `EnemyIdle`, which falls first.

### Combat idle

`EnemyCombatIdle` is the enemy standing between moves. On enter it starts a
random timer between `min_wait_time` and `max_wait_time` (exports, 0.5–1.5 s).
Each physics frame it stops, looks for the player if it has none yet, and then:

- if `enemy.target_in_reach(player)`, goes to `EnemyWindup`;
- otherwise faces the player and counts the timer down;
- when the timer runs out, goes to `EnemyCombatPursue`.

### Combat pursue

`EnemyCombatPursue.enter()` picks a point with
`enemy.choose_point_in_range(player, enemy.get_attack_reach(), flank_angle)`
(`flank_angle` export, 60°) and sets it as the navigation target. Each physics
frame:

- with no player, goes back to `EnemyCombatIdle`;
- if the player is within reach, stops and goes to `EnemyWindup`;
- if its real speed (`get_real_velocity()`) stays under 20% of `move_speed`
  for `stuck_time_max` (0.2 s), it counts as stuck and goes back to
  `EnemyCombatIdle`, which picks a new point; moving normally resets the timer;
- when `nav_agent.is_navigation_finished()`, goes back to `EnemyCombatIdle`;
- otherwise faces the next path point and moves toward it at
  `stats.total.move_speed`.

The point is picked once, on enter. A player who walks away is caught up with by
the next idle → pursue round.

The agent's `target_desired_distance` must be small (0.5 m on the bat and ghost).
"Finished" means within that distance of the point; at the old 3.0 m an enemy
could stop up to 3 m short of a point that is already near the edge of reach,
then loop between idle and pursue without ever attacking.

### Choosing a point

`Enemy.choose_point_in_range(target, reach, flank_angle)` returns a global
position on the navmesh from which an attack of `reach` can hit `target`:

1. Takes the enemy's current side of the target (the flat direction from the
   target to the enemy).
2. Up to `POINT_TRIES` (8) times, picks a random angle within ±`flank_angle`
   degrees of that side and a random distance between 0.5 and 0.9 of `reach`.
   0 keeps the enemy on the straight line, 90 lets it go out to either side, 180
   anywhere round the target.
3. Snaps the point to the navmesh with `NavigationServer3D.map_get_closest_point`.
   It is kept if the snap moved it at most `MAX_SNAP_DISTANCE` (0.5 m, otherwise
   the point was off the ground) and it is still within `reach` of the target,
   both measured flat.
4. If no try is kept, returns the navmesh point closest to the target.

The 0.9 top of the band leaves room for the agent stopping
`target_desired_distance` short of the point. Line of sight is not checked.

### Reach

`Weapon.get_reach()` (`weapon_component.gd`) is how far from the wielder an attack
can hit:

```text
attack_distance + attack_size.y × stats.attack_size / 2 + (attack_velocity + stats.attack_velocity) × attack_lifetime
```

where the hitbox spawns, plus the front half of its length, plus how far it
travels. The wielder's own velocity is left out, enemies stand still when they
strike. Bat 1.5 + 1.5 + 0.5 = **3.5 m**, ghost 3 + 1.5 + 0.375 = **4.9 m**. The
hitbox's width is not counted, so a wide attack can still hit slightly outside
reach on the diagonal.

### Old combat (unused)

`EnemyCombat` is kept but no scene enters it. `EnemyCombat.enter()` caches the body and looks up the first node in the
`player` group.

Each physics frame:

- If the body is not on the floor, transition to `EnemyIdle`.
- Otherwise zero velocity.
- Look up the player again if it was null (the player may enter after the
  enemy).
- With no player, stand still.
- Set the navigation target to the player's position.
- Get the next path position.
- `look_at` that point at the enemy's own height.
- Move toward it at `stats.total.move_speed`.

When the `NavigationAgent3D` emits `target_reached`, the scene connection sends
the enemy to `EnemyWindup`. It was built for a `target_desired_distance` of
3.0 m ("reached" meant within 3 m of the player); the scenes now use 0.5 m for
the pursue state, so re-enabling this state needs that changed back.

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
3. Finds the player and calls `player.add_cash(cash_reward)`.
4. Starts a despawn timer and frees the body when it expires.

The body is still visible while it despawns. There is no loot drop, death sound,
or score counter. `GameManager.enemies_killed()` exists but is never called, so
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
World or Player, damages the player's `HealthComponent`, and points its visible
flame along the shot direction. World geometry can stop either mode's shots.

Decorative gargoyles use `gargoyle_statue.tscn`, which has static collision but
no `Enemy` script and therefore never participates in room clear counting.

---

## Navigation

Bat and ghost chasing relies on `NavigationAgent3D` and a baked navigation mesh.
Gargoyles keep the agent node because `Enemy` expects it, but their custom states
never request a path. Room scenes with enemy spawn areas include navigation
regions for the dynamically spawned chasers.

Consequences:

- An enemy placed in a room without a navigation region will not find a path;
  `get_next_path_position()` returns the current position and the enemy stands
  still (or logs `look_at` errors).
- The agent must be able to reach the room's playable floor. Walls and props
  affect the bake.
- The agent target distance is 0.5 m on the bat and ghost, so they walk onto the
  point `EnemyCombatPursue` picked. Attacks start from `target_in_reach`, not
  from the agent; see [Combat pursue](#combat-pursue).
- The new combat states turn with `Enemy.face_point`, which skips the turn when
  the point is where the enemy stands. The old `EnemyCombat` and `EnemyWindup` call `look_at` with the next path point or the
  player's position. If either point has the same horizontal position as the
  enemy, Godot logs
  `ERROR: Node origin and target are in the same position, look_at() failed.`
  This is reproducible with the bat when the navigation target coincides with
  its own position. See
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

`EnemyAnimation` is a separate node on the bat and ghost scenes. On ready it
searches the enemy for an `AnimationTree`, activates it, and switches it to **manual**
processing. `_process` advances the tree by `delta * speed`, and the state
machine's `state_changed` signal picks the animation:

| State | Animation | Speed |
| --- | --- | --- |
| `EnemyWindup` | attack, cut to start | scaled so the strike frame lands at the end of windup |
| `EnemyRecovery` | attack, continuing | scaled so the last frame lands at the end of recovery |
| `EnemyCombat`, `EnemyCombatPursue` | move | 1.0 |
| `EnemyCombatIdle` | idle (the default case) | 1.0 |
| `EnemyHurt` | hurt | 1.0 |
| `EnemyDeath` | death start, then optional death end | 1.0 |
| Everything else | idle | 1.0 |

`strike_frame` is an exported frame number. At 0, the animation is split
proportionally between windup and recovery. The bat uses frame 20; the ghost
uses 34. The exported animation names must exist in the model's tree.

The player uses a separate `PlayerAnimation` controller with its own animation
tree.

The gargoyle is a static mesh and has no `EnemyAnimation` node; its muzzle light
and fireball provide the attack telegraph and feedback.

---

## Enemy catalogue

| Enemy | Health | Speed | Attack | Windup | Recovery | Stance | Cash | Placed? |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Bat | 5 | 7 | 1 | 0.35 s | 0.25 s | 0 | 1 | Dynamically spawned in rooms with enemy spawn areas |
| Ghost | 15 | 6 | 5 | 0.6 s | 1.2 s | 5 | 2 | Additional dynamic spawn in elite rooms at qualifying depths |
| Gargoyle | 10 | 0 | 1 | 0.8 s | 0.7 s | 4 | 1 | Authored in Combat 07, Elite 02, and Boss 01 |

The ghost's `attack_distance` (3.0), `attack_speed` (1.5), red tint, death
animation name, and 2.0 s despawn are scene overrides. It also has a larger
model scale. It is otherwise the same chaser AI. Gargoyle firing and room-clear
settings can be changed per scene instance.

---

## Adding or changing an enemy

1. Duplicate `bat_enemy.tscn` or `ghost_enemy.tscn` in the FileSystem dock.
2. Duplicate the matching `CharacterStats` resource if the numbers differ, and
   assign it to the `StatsComponent` node's `base`.
3. Assign the required components on the root. Chasers need a `Weapon`; every
   enemy needs `HealthComponent` and `NavigationAgent3D` because of the shared
   base script. The state machine expects all state nodes to remain children of
   `StateMachine`, and needs `hurt_state` and `death_state` set.
4. Keep `initial_state` set; the bat and ghost start in `EnemyIdle`. A chaser
   needs `EnemyCombatIdle` and `EnemyCombatPursue` nodes under `StateMachine`
   (with those names: `EnemyIdle` and the pursue/idle states transition by
   name, and a missing name is silently ignored), and a small
   `target_desired_distance` on its agent.
5. Set `stance` in the enemy's stats `.tres`; set `cash_reward` and the hurt
   state's `stun_time` on the scene.
6. Place chasers under a room with a baked `NavigationRegion3D`. A stationary
   gargoyle does not need a path, but keep the agent node.
7. Set room-clear participation on the instance if needed, then test in the full
   game, not only with **Play Scene**: room counting, loot,
   and doors depend on `BaseRoom` and `RunManager`.

Enemy scenes are found recursively as class `Enemy` by
`BaseRoom.find_children("*", "Enemy", true, false)`. A body without the
`Enemy` class is invisible to room clearing.

For the complete room workflow, see [Adding a room](guides/adding-rooms.md).

---

## Known enemy limitations

- No dedicated boss character or terminal victory state exists; the boss room
  uses gargoyles and normal spawned enemies.
- The ghost is an elite-room extra rather than the default enemy.
- `BaseRoom` discovers and counts enemies once during `_ready()`; enemies added
  later are not included automatically.
- `look_at` errors can spam when the navigation point coincides with the body.
- No enemy health bar, aggro indicator, patrol, or group AI.
- Melee enemy attacks can damage other enemies; gargoyle fireballs ignore them.
- Debug `E` kills bypass cash, animation, and death state.

The complete register is in [Known problems](known-problems.md).

*China #1*
