# Enemies

Two enemy scenes exist: the **bat**, which is placed in combat rooms 04, 05,
and 06, and the **ghost**, which is fully defined but not placed in any room.
Both use the same `Enemy` body, state machine, navigation agent, `Weapon`, and
`HealthComponent`. The AI chases the player, winds up, strikes exactly once,
recovers, staggers when hit, and dies.

The enemy layer is wrong, the ghost has no home, and the current boss and elite
rooms contain no enemies at all. Those content gaps are covered in
[Known problems](known-problems.md#np-003-most-run-rooms-are-empty).

---

## Scenes and resources

| Asset | Path | Used by |
| --- | --- | --- |
| Bat body | `Scenes/Characters/Enemies/bat_enemy.tscn` | Combat rooms 04–06 |
| Bat model | `Scenes/Characters/Enemies/bat.tscn` | `bat_enemy.tscn` |
| Bat stats | `Resources/Characters/Enemy/bat_stats.tres` | `bat_enemy.tscn` |
| Ghost body | `Scenes/Characters/Enemies/ghost_enemy.tscn` | **Nothing** |
| Ghost model | `Scenes/Characters/Enemies/ghost.tscn` | `ghost_enemy.tscn` |
| Ghost stats | `Resources/Characters/Enemy/ghost_stats.tres` | `ghost_enemy.tscn` |
| Base script | `Scripts/Characters/Enemies/enemy_base.gd` | Both bodies |
| State machine | `Scripts/Utility/state_machine.gd` (shared with the player) | Both bodies |

`Scenes/Characters/Enemies/Slime.tscn1858409884.tmp` is an editor temporary
file, not a usable scene. See
[NP-047](known-problems.md#np-047-a-committed-editor-temp-file-remains).

Neither enemy scene overrides `collision_layer` or `collision_mask`. They
therefore sit on layer 1 (World) and mask only layer 1. See
[NP-010](known-problems.md#np-010-enemies-use-the-world-layer).

---

## Stats

Enemies use the same `CharacterStats` resource as the player
(`bat_stats.tres`, `ghost_stats.tres`), assigned to the `base` of their
`StatsComponent` node. Only a few fields are read by the AI or damage code.

### Bat

| Field | Value | Read? |
| --- | --- | --- |
| `max_health` | 5 | Yes |
| `move_speed` | 7 | Yes, chase speed |
| `attack` | 1 (default) | Yes, `total.attack` |
| `windup_time` | 0.35 s | Yes |
| `recovery_time` | 0.25 s | Yes |
| `attack_speed` | 10 | No |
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
| `attack` | 5 | Yes |
| `windup_time` | 0.6 | Yes |
| `recovery_time` | 1.2 | Yes |
| `stance` | 5.0 | Yes |
| `cash_reward` | 2 (scene override) | Yes |
| `despawn_time` | 2.0 (scene override) | Yes |
| weapon `attack_distance` | 3.0 (scene override) | Yes |
| weapon `attack_speed` | 1.5 (scene override) | Yes |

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
| `@onready var nav_agent` | `$NavigationAgent3D` |
| `_physics_process()` | `move_and_slide()` and the debug kill key |
| `attack(direction)` | Forwards to `weapon.attack(direction)` |

The root is in the `enemy` group in both scenes, but no gameplay code queries
that group. Room clearing uses the `Enemy` **class**, not the group.

### Debug kill

When `DebugUI.visible` is true, pressing `interact` (`E`) inside
`Enemy._physics_process()` emits `killed` and calls `queue_free()` directly.
This does **not** go through the death state, award cash, or play an animation.
It exists so a developer can clear a room, and it ships in normal builds. See
[NP-023](known-problems.md#np-023-debug-console-cheats-ship-enabled).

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

Both enemy scenes set `hurt_state = EnemyHurt` and `death_state = EnemyDeath`.

Both enemy scenes set `initial_state = EnemyCombat`, **not** `EnemyIdle`. Idle is
only used as a recovery state for airborne enemies and after a stagger.

### States

| State | Script | Behaviour |
| --- | --- | --- |
| `EnemyCombat` | `enemy_combat.gd` | Chase the player with `NavigationAgent3D` |
| `EnemyWindup` | `enemy_windup.gd` | Stop, face the player, wait `windup_time` |
| `EnemyRecovery` | `enemy_recovery.gd` | Strike once, stand still for `recovery_time` |
| `EnemyHurt` | `enemy_hurt.gd` | Stop, wait `stun_time` |
| `EnemyDeath` | `enemy_death.gd` | Emit `killed`, award cash, remove collision, despawn |
| `EnemyIdle` | `enemy_idle.gd` | Fall to the floor, then enter combat |

```text
            target_reached
EnemyCombat ───────────────► EnemyWindup
    ▲                            │ windup_time
    │                            ▼
    └──── recovery_time ─── EnemyRecovery
                                 │ enter
                                 └── strike once

Any state but Hurt and Death
    staggered ──────────────► EnemyHurt
                                  │ stun_time
                                  ▼
                              EnemyIdle
                                  │ landed
                                  ▼
                              EnemyCombat

Any state
    died ───────────────────► EnemyDeath ──► killed + despawn
```

`EnemyIdle` is connected to damage too, but it transitions out as soon as it
lands. `EnemyDeath` is not connected to damage; the health check in
`EnemyHurt` is the death trigger.

### Combat

`EnemyCombat.enter()` caches the body and looks up the first node in the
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
the enemy to `EnemyWindup`. The agent's `target_desired_distance` is 3.0 m, so
"reached" means within 3 m, not touching.

### Windup

`EnemyWindup`:

- returns to idle if it leaves the floor;
- stops horizontal movement;
- keeps turning toward the player for the whole windup;
- adds physics delta to a local timer;
- enters `EnemyRecovery` at `stats.windup_time`.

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
- returns to `EnemyCombat` at `stats.recovery_time`.

Because the strike happens on entry, an enemy staggered during windup never
attacks. The weapon's own cooldown can still suppress the strike if it has not
finished; no attack is queued.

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

## Navigation

Chasing relies on `NavigationAgent3D` and a baked navigation mesh. The three
combat rooms that currently contain a bat each have a `NavigationRegion3D` with
a baked mesh. Empty rooms do not.

Consequences:

- An enemy placed in a room without a navigation region will not find a path;
  `get_next_path_position()` returns the current position and the enemy stands
  still (or logs `look_at` errors).
- The agent must be able to reach the room's playable floor. Walls and props
  affect the bake.
- The agent target distance is 3.0 m. The attack reach is the weapon's
  `attack_distance` (1.5 m for the bat, 3.0 m for the ghost), so the current
  bats strike from the edge of their approach.
- `EnemyCombat` and `EnemyWindup` call `look_at` with the next path point or the
  player's position. If either point has the same horizontal position as the
  enemy, Godot logs
  `ERROR: Node origin and target are in the same position, look_at() failed.`
  This is reproducible with the bat when the navigation target coincides with
  its own position. See
  [NP-024](known-problems.md#np-024-enemy-chase-can-spam-look-at-errors).

### Physical collision

Because enemy bodies are layer 1 / mask 1 and the player is layer 2 / mask 125:

- the player's mask includes layer 1, so the player is physically blocked by
  the enemy;
- the enemy's mask does not include the player, so the enemy does not collide
  with the player;
- attacks still connect because both attacks use mask 31.

This is a layer bug, not a design choice. See
[NP-010](known-problems.md#np-010-enemies-use-the-world-layer).

---

## Animation

`EnemyAnimation` is a separate node on each enemy. On ready it searches the
enemy for an `AnimationTree`, activates it, and switches it to **manual**
processing. `_process` advances the tree by `delta * speed`, and the state
machine's `state_changed` signal picks the animation:

| State | Animation | Speed |
| --- | --- | --- |
| `EnemyWindup` | attack, cut to start | scaled so the strike frame lands at the end of windup |
| `EnemyRecovery` | attack, continuing | scaled so the last frame lands at the end of recovery |
| `EnemyCombat` | move | 1.0 |
| `EnemyHurt` | hurt | 1.0 |
| `EnemyDeath` | death start, then optional death end | 1.0 |
| Everything else | idle | 1.0 |

`strike_frame` is an exported frame number. At 0, the animation is split
proportionally between windup and recovery. The bat uses frame 20; the ghost
uses 34. The exported animation names must exist in the model's tree.

The player has no equivalent animation controller. See
[NP-013](known-problems.md#np-013-player-animation-playback-is-absent).

---

## Enemy catalogue

| Enemy | Health | Speed | Attack | Windup | Recovery | Stance | Cash | Placed? |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Bat | 5 | 7 | 1 | 0.35 s | 0.25 s | 0 | 1 | Combat 04, 05, 06 |
| Ghost | 15 | 6 | 5 | 0.6 s | 1.2 s | 5 | 2 | **No** |

The ghost's `attack_distance` (3.0), `attack_speed` (1.5), red tint, death
animation name, and 2.0 s despawn are scene overrides. It also has a larger
model scale. It is otherwise the same AI.

---

## Adding or changing an enemy

1. Duplicate `bat_enemy.tscn` or `ghost_enemy.tscn` in the FileSystem dock.
2. Duplicate the matching `CharacterStats` resource if the numbers differ, and
   assign it to the `StatsComponent` node's `base`.
3. Assign `weapon`, `HealthComponent`, and `NavigationAgent3D` on the
   root. The state machine expects all state nodes to remain children of
   `StateMachine`, and needs `hurt_state` and `death_state` set.
4. Keep `initial_state` set. Changing it to `EnemyIdle` makes the enemy fall
   first and then chase; the current scenes start in combat.
5. Set `stance` in the enemy's stats `.tres`; set `cash_reward` and the hurt
   state's `stun_time` on the scene.
6. Place the scene under a room that has a baked `NavigationRegion3D`.
7. Test in the full game, not only with **Play Scene**: room counting, loot,
   and doors depend on `BaseRoom` and `RunManager`.

Enemy scenes are found recursively as class `Enemy` by
`BaseRoom.find_children("*", "Enemy", true, false)`. A body without the
`Enemy` class is invisible to room clearing.

For the complete room workflow, see [Adding a room](guides/adding-rooms.md).

---

## Known enemy limitations

- Enemies use the World layer and collide one-sidedly with the player.
- Only three run rooms contain an enemy; elite and boss rooms are empty.
- The ghost is unused.
- Navigation is only baked in the bat rooms.
- `look_at` errors can spam when the navigation point coincides with the body.
- No enemy health bar, aggro indicator, patrol, ranged attack, or group AI.
- Enemy attack can damage other enemies.
- Debug `E` kills bypass cash, animation, and death state.
- Cash is awarded to the player, but the intended single storage is
  `PlayerStats.cash`; the current duplicate `Player.cash` and `stats.cash`
  accesses block player startup, and no shop spends cash yet.

The complete register is in [Known problems](known-problems.md).

*China #1*
