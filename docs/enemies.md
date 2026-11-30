# Enemies

The project has four enemy types: **bat**, **ghost**, **walking gargoyle**, and
**static gargoyle**. Bats are the default enemies spawned in rooms with an
`EnemySpawnArea`; elite rooms can also spawn ghosts and walking gargoyles. Static
gargoyles are authored into selected combat, elite, and boss scenes. Bats, ghosts
and walking gargoyles chase and use melee attacks. Static gargoyles are
stationary ranged enemies with player-tracking and static-direction modes, and
fire `Fireball3D` projectiles.

Room-clear counts, collision layers, and the gargoyle room-clear options are
described below. The run has encounters across combat, elite, and boss rooms,
but there is no unique scripted boss character or final win state.

---

## Scenes and resources

| Asset | Path | Used by |
| --- | --- | --- |
| Bat body | `Scenes/Characters/Enemies/bat_enemy.tscn` | Spawned by `BaseRoom` in rooms with enemy spawn areas |
| Bat model | `Scenes/Characters/Enemies/Asset-Scenes/bat.tscn` | `bat_enemy.tscn` |
| Bat stats | `Resources/Characters/Enemy/bat_stats.tres` | `bat_enemy.tscn` |
| Wizard body | `Scenes/Characters/Enemies/wizard_enemy.tscn` (a copy of the bat with the lilGuy model) | Spawned by `BaseRoom`, picked at random with the bat from `spawn_enemies` |
| Wizard model | `Scenes/Characters/Enemies/lilGuy_enemy.tscn` (model only, despite the name) | `wizard_enemy.tscn` |
| Wizard stats and weapon | `Resources/Characters/Enemy/wizard_stats.tres` (4 health, speed 5), `Resources/Weapons/unarmed/wizard_unarmed.tres` (looping swirl, 18 m/s, lives 3 s, so it attacks from about 56 m; passes through walls) | `wizard_enemy.tscn` |
| Ghost body | `Scenes/Characters/Enemies/ghost_enemy.tscn` | Additional enemy in elite rooms at qualifying depths |
| Ghost model | `Scenes/Characters/Enemies/Asset-Scenes/ghost.tscn` | `ghost_enemy.tscn` |
| Ghost stats | `Resources/Characters/Enemy/ghost_stats.tres` | `ghost_enemy.tscn` |
| Walking gargoyle body | `Scenes/Characters/Enemies/walking_gargoyle_enemy.tscn` | Additional enemy in elite rooms at qualifying depths |
| Walking gargoyle model | `Scenes/Characters/Enemies/Asset-Scenes/walking_gargoyle.tscn` (instance of `gargoyle.glb` + `AnimationTree`) | `walking_gargoyle_enemy.tscn` |
| Walking gargoyle animation tree | `Assets/3D/import/Gargoyle/gargoyle_anim_tree.tres` | `walking_gargoyle.tscn` |
| Walking gargoyle stats and weapon | `Resources/Characters/Enemy/walking_gargoyle_stats.tres`, `Resources/Weapons/walking_gargoyle_unarmed.tres` | `walking_gargoyle_enemy.tscn` |
| Static gargoyle enemy | `Scenes/Characters/Enemies/static_gargoyle_enemy.tscn` | Authored encounters in Combat 07, Elite 02, and Boss 01 |
| Gargoyle statue prop | `Scenes/Characters/Props/gargoyle_statue.tscn` | Decorative placements; not counted as an enemy |
| Static gargoyle stats | `Resources/Characters/Enemy/gargoyle_enemy_stats.tres` | `static_gargoyle_enemy.tscn` |
| Fireball | `Scenes/Dynamics/fireball_3d.tscn`, `Scripts/Combat/fireball_3d.gd` | Gargoyle ranged attacks |
| Base script | `Scripts/Characters/Enemies/enemy_base.gd` | Every enemy body |
| State machine | `Scripts/Utility/state_machine.gd` (shared with the player) | Enemy state machines |

`Scenes/Characters/Enemies/Slime.tscn1858409884.tmp` is an editor temporary
file, not a usable scene. See
[NP-047](known-problems.md#np-047-a-committed-editor-temp-file-remains).

Every enemy body uses `collision_layer = 4` (Enemy) and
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
| `cash_reward` | 2 (scene override) | Yes |
| `despawn_time` | 2.0 (scene override) | Yes |
| weapon `attack_distance` | 3.0 (`ghost_unarmed.tres`) | Yes |
| weapon `attack_velocity` | 1.5 (`ghost_unarmed.tres`) | Yes |

The bat uses `stance = 1.0`, the default `cash_reward = 1`, and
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
| `cash_reward`, `death_effect`, `area_radius` (from `Character`, Death group) | Cash paid on death, the death particles (empty: the shared burst), and the radius they emit from. See [Effects](effects.md) |
| `@export var counts_toward_room_clear: bool` | Whether `BaseRoom` waits for this enemy's `killed` signal; defaults to `true` |
| `@export var despawn_when_room_cleared: bool` | If not counted, whether `BaseRoom` removes it on clear; defaults to `false` |
| `@onready var nav_agent` | `$NavigationAgent3D` |
| `_physics_process()` | `move_and_slide()`, the debug kill key and the debug path drawing |
| `attack(direction)` | Forwards to `weapon.attack(direction)` |
| `get_attack_reach()` | How far the attack reaches: `weapon.get_reach()`, the gargoyle returns its `attack_range` |
| `target_in_reach(target)` | Whether `target` is within `get_attack_reach()` (3D distance) |
| `choose_point_in_range(target, reach, flank_angle)` | A random point on the navmesh to attack `target` from, see [Choosing a point](#choosing-a-point) |
| `face_point(point)` | `look_at` at the enemy's own height, skipped when the point is where it stands |
| `choose_random_point()` | A random point anywhere on the enemy's navmesh, spread evenly over its area |
| `@export position_outer_range`, `position_inner_range` | Positioning group, 20 m and 12 m by default; see [Combat position](#combat-position) |
| `outside_outer_range(target)`, `inside_inner_range(target)` | Flat-distance checks against those two ranges |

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

### Debug range rings

While the debug menu is open, `Enemy._update_range_rings()` draws two rings on the
ground around the player for every enemy: **green** for `position_inner_range`,
**red** for `position_outer_range`. They draw through walls, and are rebuilt every
frame, so changing the ranges in the editor's Remote inspector shows at once.
Enemies with the same ranges draw on top of each other. The ring mesh is only
made the first time the menu opens.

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

Enemy scenes set `hurt_state = EnemyHurt` and `death_state = EnemyDeath`. Bat,
ghost and walking gargoyle start in `EnemyIdle` (fall, then fight); the static gargoyle starts in its custom
`EnemyIdle` state. Its custom idle/combat/windup states do not navigate or add
gravity, while recovery, hurt, and death use the shared enemy scripts.

### States

| State | Script | Behaviour |
| --- | --- | --- |
| `EnemyCombatIdle` | `enemy_combat_idle.gd` | Stand facing the player; attack if in reach, walk back if beyond the outer range, else pursue when a random timer runs out |
| `EnemyCombatPursue` | `enemy_combat_pursue.gd` | Pick a point in reach of the player (or, sometimes, anywhere) and walk to it; attack if the player comes in reach, walk back if beyond the outer range |
| `EnemyCombatPosition` | `enemy_combat_position.gd` | Walk back toward the player until within the inner range, so the enemy is rarely off-screen; never attacks |
| `EnemyCombat` | `enemy_combat.gd` | **Unused, kept for now.** The old chase straight at the player |
| `EnemyWindup` | `enemy_windup.gd` | Stop, face the player, wait `windup_time` |
| `EnemyRecovery` | `enemy_recovery.gd` | Strike once, stand still for `recovery_time`, then `EnemyIdle` |
| `EnemyHurt` | `enemy_hurt.gd` | Stop, wait `stun_time` |
| `EnemyDeath` | `enemy_death.gd` | Emit `killed`, award cash, remove collision, despawn |
| `EnemyIdle` | `enemy_idle.gd` | Fall to the floor, then enter `EnemyCombatIdle` |
| `EnemyIdle` (static gargoyle) | `gargoyle_enemy_idle.gd` | Stay still briefly, then enter stationary ranged combat |
| `EnemyCombat` (static gargoyle) | `gargoyle_enemy_combat.gd` | Track/check a player, or start static firing without a target |
| `EnemyWindup` (static gargoyle) | `gargoyle_enemy_windup.gd` | Telegraph; tracking rechecks line of sight, static mode needs no player |

The chaser loop for bat, ghost and walking gargoyle (being tuned in playtesting,
will change):

```text
                     beyond outer range (from idle or pursue)
                 ┌──────────────────────────────► EnemyCombatPosition
                 │      ◄──── within inner range ────┘
EnemyIdle ── landed ──► EnemyCombatIdle ── timer ──► EnemyCombatPursue
    ▲                     │      ▲                     │        │
    │          in reach   │      └─ arrived / stuck ───┘        │ in reach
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
random timer between `min_wait_time` and `max_wait_time` (exports, 0.05–0.3 s).
Each physics frame it stops, looks for the player if it has none yet, and then:

- if `enemy.target_in_reach(player)`, goes to `EnemyWindup`;
- if `enemy.outside_outer_range(player)`, goes to `EnemyCombatPosition`;
- otherwise faces the player and counts the timer down;
- when the timer runs out, goes to `EnemyCombatPursue`.

### Combat pursue

`EnemyCombatPursue.enter()` sets the navigation target to one of:

- with chance `random_move_propability` (export, 0.3): `enemy.choose_random_point()`,
  anywhere on the navmesh, so enemies sometimes wander off instead of pressing in;
- otherwise `enemy.choose_point_in_range(player, enemy.get_attack_reach(), flank_angle)`
  (`flank_angle` export, 90°).

Each physics frame:

- with no player, goes back to `EnemyCombatIdle`;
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

The agent's `target_desired_distance` must be small (0.5 m on the bat and ghost).
"Finished" means within that distance of the point; at the old 3.0 m an enemy
could stop up to 3 m short of a point that is already near the edge of reach,
then loop between idle and pursue without ever attacking.

### Combat position

`EnemyCombatPosition` brings an enemy that has strayed too far back near the
player, so it never spends long off-screen. The ranges are exports on `Enemy`
(Positioning group), measured flat from the player:

| Export | Default | Meaning |
| --- | --- | --- |
| `position_outer_range` | 20 m | Beyond this, `EnemyCombatIdle` and `EnemyCombatPursue` switch to `EnemyCombatPosition` |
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
strike. With the current weapons: bat 1.5 + 1 + 0.625 = **3.1 m**, ghost
3 + 1.5 + 0.375 = **4.9 m**, walking gargoyle 3 + 1.5 + 1.875 = **6.4 m**. The
hitbox's width is not counted, so a wide attack can still hit slightly outside
reach on the diagonal.

Attacks are checked before distance, so an enemy whose reach is longer than its
`position_outer_range` (18 m) attacks from beyond it and does not walk closer. The
wizard's reach is 28.9 m.

### Retreat

`EnemyCombatRetreat` backs away from a player who came too close: within
`Enemy.too_close_share` (0.5) of its reach, 14.5 m for the wizard. `Enemy.bravery` is
how likely it is to stay: 1 never retreats (the default), 0 always does. The wizard
has 0.25, the walking gargoyle 0.6, the bat 0.75 and the ghost 0.9.

- Decided in `Enemy.combat_state_name()`, which only `EnemyIdle` calls, so it is rolled
  once after each attack, stagger or landing, never every frame.
- Picks a point 60% to 90% of its reach from the player on its own side, so it can
  attack again on arrival. Does not attack on the way.
- Cornered (no such point): it stays and fights.
- Ends on arrival, when stuck or after `max_time` (2 s), in `EnemyCombatIdle`.
- The static gargoyle has its own idle state and never retreats.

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
3. Calls `enemy.die()`, the death every character shares (`Character.die()`): it
   pays the player `cash_reward` through `earn_cash` (so the Ring of Greed adds to
   it) with the coin sound, and spawns the death effect round the body. See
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
| `EnemyCombat`, `EnemyCombatPursue`, `EnemyCombatPosition` | move | 1.0 |
| `EnemyCombatIdle` | idle (the default case) | 1.0 |
| `EnemyHurt` | hurt | 1.0 |
| `EnemyDeath` | death start, then optional death end | 1.0 |
| Everything else | idle | 1.0 |

`strike_frame` is an exported frame number. At 0, the animation is split
proportionally between windup and recovery. The bat uses frame 20; the ghost
uses 34. The exported animation names must exist in the model's tree.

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
| Bat | 5 | 7 | 1 | 0.35 s | 0.25 s | 0 | 1 | Dynamically spawned in rooms with enemy spawn areas |
| Ghost | 15 | 6 | 5 | 0.6 s | 1.2 s | 5 | 2 | Additional dynamic spawn in elite rooms at qualifying depths |
| Walking gargoyle | 20 | 7 | 5 (weapon) | 0.6 s | 1.2 s | 0 | 1 | Additional dynamic spawn in elite rooms at qualifying depths |
| Static gargoyle | 10 | 0 | 1 | 0.8 s | 0.7 s | 4 | 1 | Authored in Combat 07, Elite 02, and Boss 01 |

The ghost's `attack_distance` (3.0), `attack_speed` (1.5), red tint, death
animation name, and 2.0 s despawn are scene overrides. It also has a larger
model scale. It is otherwise the same chaser AI. Gargoyle firing and room-clear
settings can be changed per scene instance.

---

## Adding or changing an enemy

1. Duplicate `bat_enemy.tscn`, `ghost_enemy.tscn` or `walking_gargoyle_enemy.tscn`
   in the FileSystem dock. Keep the model in its own scene under
   `Scenes/Characters/Enemies/Asset-Scenes/` that *instances* the `.glb` (as
   `bat.tscn` does). Making the imported model local copies the mesh, textures
   and animations into the scene as text (the old moving gargoyle was 966 KiB).
2. Duplicate the matching `CharacterStats` resource if the numbers differ, and
   assign it to the `StatsComponent` node's `base`.
3. Assign the required components on the root. Chasers need a `Weapon`; every
   enemy needs `HealthComponent` and `NavigationAgent3D` because of the shared
   base script. The state machine expects all state nodes to remain children of
   `StateMachine`, and needs `hurt_state` and `death_state` set.
4. Keep `initial_state` set; the bat and ghost start in `EnemyIdle`. A chaser
   needs `EnemyCombatIdle`, `EnemyCombatPursue` and `EnemyCombatPosition` nodes under `StateMachine`
   (with those names: `EnemyIdle` and the pursue/idle states transition by
   name, and a missing name is silently ignored), and a small
   `target_desired_distance` on its agent.
5. Set `stance` in the enemy's stats `.tres`; set `cash_reward` and the hurt
   state's `stun_time` on the scene.
6. Place chasers under a room with a baked `NavigationRegion3D`. A stationary
   gargoyle does not need a path, but keep the agent node.
7. To spawn it as an elite extra, add it to `BaseRoom.elite_extra_enemies`.
8. Set room-clear participation on the instance if needed, then test in the full
   game, not only with **Play Scene**: room counting, loot,
   and doors depend on `BaseRoom` and `RunManager`.

Enemy scenes are found recursively as class `Enemy` by
`BaseRoom.find_children("*", "Enemy", true, false)`. A body without the
`Enemy` class is invisible to room clearing.

For the complete room workflow, see [Adding a room](guides/adding-rooms.md).

---

## Known enemy limitations

- No dedicated boss character or terminal victory state exists; the boss room
  uses authored gargoyles, half the usual bats and many elites (see
  [Run generation](run-generation.md#encounters-and-room-clear)).
- The ghost and walking gargoyle are elite-room extras rather than default enemies.
- Enemies do not avoid each other; the navmesh ignores them, so crowds jam (see
  [Combat pursue](#combat-pursue)).
- `BaseRoom` discovers and counts enemies once during `_ready()`; enemies added
  later are not included automatically.
- `look_at` errors can spam when the navigation point coincides with the body.
- No enemy health bar, aggro indicator, patrol, or group AI.
- Melee enemy attacks can damage other enemies; gargoyle fireballs ignore them.
- Debug `E` kills bypass cash, animation, and death state.

The complete register is in [Known problems](known-problems.md).

*China #1*
