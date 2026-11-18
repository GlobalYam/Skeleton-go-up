# Combat

Combat has a working melee pipeline and one enemy projectile. Melee weapons
spawn a moving `Area3D` swing; gargoyles launch `Fireball3D` projectiles. Both
damage through `HealthComponent`, which sends characters to hurt or death
states. Combat is **not** fully stat-driven: melee scene, reach, cooldown, and
swing are fixed, while equipment primarily changes the damage value.

This page describes the current source. For the intended weapon/effect model,
see [Stats roadmap](stats-plan.md). For the player states that call into this
pipeline, see [Player](player.md).

---

## Files and responsibilities

| File | Class | Responsibility |
| --- | --- | --- |
| `Scripts/Components/weapon_component.gd` | `Weapon` | Cooldown, aim fallback, spawns and positions an `Attack` |
| `Scripts/Combat/attack.gd` | `Attack` | Moves the swing, tracks hits, applies damage |
| `Scripts/Components/health_component.gd` | `HealthComponent` | Owns current health; damage, healing, stance, `staggered`/`died`, hit stop |
| `Scenes/Components/weapon_component.tscn` | — | Bare `Node` with the `Weapon` script |
| `Scenes/Dynamics/Attack.tscn` | — | `Area3D` swing: sprite, shape, defaults |
| `Scripts/Characters/Player/player_idle.gd` | `PlayerIdle` | Accepts attack input while standing |
| `Scripts/Characters/Player/player_move.gd` | `PlayerMove` | Accepts attack input while moving |
| `Scripts/Characters/Enemies/enemy_recovery.gd` | `EnemyRecovery` | Makes the enemy's one attack |
| `Scripts/Combat/fireball_3d.gd` | `Fireball3D` | Gargoyle projectile movement, collision, damage, and impact cleanup |
| `Scenes/Dynamics/fireball_3d.tscn` | — | Fireball mesh, particles, light, and hit area |

The old `HitboxComponent`/`HurtboxComponent` scenes still exist under
`Scenes/Components/`, but current characters do not use them for damage. The
live path is `Attack` → `HealthComponent`. See
[NP-044](known-problems.md#np-044-legacy-hitboxhurtbox-damage-path-is-broken).

---

## The damage path

```text
PlayerIdle / PlayerMove
    LMB just pressed
        │
        ▼
Player.attack()
    │  get_aim_direction() from the mouse and the tilted camera
    ▼
Weapon.attack(direction)
    │  cooldown check
    │  instantiate Attack.tscn into the current level
    │  damage = source.stats.total.attack
    │  position 1.5 m forward, point along direction
    ▼
Attack (Area3D)
    │  moves every physics frame; lives 0.25 s
    │  body_entered → skip source and already-hit bodies
    ▼
HealthComponent.find_on(body)   (direct child only)
    │
    ▼
HealthComponent.take_damage(amount)
     │  current_health -= amount (can go below 0 on overkill)
    │  health_changed, hit
    │  at 0: died signal → StateMachine → PlayerDeath / EnemyDeath
    │        HitStopManager.hit_stop(0.02)
    │  else stance check → staggered signal → StateMachine → PlayerHurt / EnemyHurt
    │                      HitStopManager.hit_stop(0.02)
```

Melee damage is applied on overlap. Gargoyle fireballs travel to their first
World or Player collision and damage the player on impact. There is no player
projectile, block, dodge window, armour calculation, critical hit, or life steal.

---

## Gargoyle fireballs

`GargoyleEnemy.attack()` creates a `Fireball3D` at the mouth marker after the
enemy's windup. Tracking mode aims toward the player's chest; static-direction
mode uses the gargoyle instance's captured facing and does not require a target.
Both use the regular windup/recovery state flow.

| Setting | Current value / behavior |
| --- | --- |
| Scene and script | `Scenes/Dynamics/fireball_3d.tscn`, `Scripts/Combat/fireball_3d.gd` |
| Collision | Layer `0`, mask `3` (World + Player); ignores enemies |
| Speed and lifetime | 10 m/s and 9 s by default (about 90 m unobstructed) |
| Damage | Gargoyle's `stats.total.attack`, delivered through `HealthComponent` |
| Visual orientation | Flame points along its travel direction |
| Collision result | First world/player collision ends the projectile; player hits take damage |

The gargoyle's tracking range is 75 m. Static shots have no target-range or
target-line-of-sight check, but still stop on world collision and expire after
their lifetime. See [Enemies](enemies.md#gargoyle-firing-and-projectile) for
firing modes and room configuration.

---

## The player's weapon

The player's `WeaponComponent` is an instance of
`Scenes/Components/weapon_component.tscn` in `skellington.tscn`. The scene
overrides the script default cooldown:

| Setting | Script default | Player scene | Used? |
| --- | --- | --- | --- |
| Attack scene | `Scenes/Dynamics/Attack.tscn` | same | Yes |
| `attack_distance` | 1.5 m | 1.5 m | Yes |
| `attack_speed` | 1.0 m/s forward | **2.0 m/s** (set in `weapon_component.tscn`) | Yes |
| `cooldown` | 0.4 s | **0.65 s** | Yes |
| `attack_tint` | white | white | Yes |

`Weapon.attack()`:

1. Returns immediately if `can_attack` is false.
2. Starts a one-shot cooldown timer and sets `can_attack = false`.
3. Uses the horizontal part of the requested direction. If it is zero, it uses
   the wielder's forward (`-global_basis.z`).
4. Instantiates `Attack.tscn`, sets `source` to the wielder, sets
   `damage = source.stats.total.attack`, and adds it to
   `GameManager.spawn_parent()`: the current room or hub, not the wielder, so it
   is freed with the level on a room change.
5. Places it `attack_distance` metres forward and points it along the direction.
6. Tints the swing sprite.
7. Adds the wielder's horizontal velocity to the attack's forward speed.

The cooldown is per `Weapon` instance. The player's cooldown is **0.65 s** and
the enemy's default is **0.4 s**. The timer uses `SceneTree.create_timer()` with
its default pause behaviour, so it continues to run while the tree is paused.
See [NP-020](known-problems.md#np-020-attack-and-despawn-timers-expire-while-paused).

The weapon does **not** read the equipped item, `WeaponData`, `attack_speed`,
`attack_size`, or any model. A sword, axe, bottle, and bare hands all produce the
same swing. Only the damage number changes. See
[NP-014](known-problems.md#np-014-weapondata-is-unused).

### Aim direction

`Player.get_aim_direction()` converts the mouse position into a world-space
horizontal vector:

- It starts from the player's position at `aim_height = 1.0` above the origin.
- It measures the screen offset from that point to the cursor.
- It uses the camera's right axis and the horizontal part of its forward axis.
- It divides the vertical offset by `camera.global_basis.z.y` to correct for the
  camera's downward tilt.
- With a zero offset it returns the skeleton model's front (`+Z`).

This math assumes an **orthographic camera looking down at an angle**. The
current camera is exactly that (orthographic size 20, offset `(16, 28, 16)`).
A perspective or straight-down camera would make aiming drift from the cursor.
There is no aim arrow or reticle; an aim indicator is still a TODO in the
source.

---

## The attack node

`Scenes/Dynamics/Attack.tscn`:

| Property | Value |
| --- | --- |
| Root | `Area3D`, `collision_layer = 0`, `collision_mask = 31` |
| Collision shape | `BoxShape3D`, size `(3, 1, 3)`, centred 1 m above the attack origin |
| Visual | `Sprite3D` with `attack_swing.png`, 6 × 3 frames (18 total) |
| Script defaults | `lifetime = 0.25`, `damage = 1.0` |

`Attack._ready()` connects `body_entered` and starts a lifetime timer.
`_physics_process()` moves the node by `velocity * delta`. `_process()` advances
the sprite frame across the lifetime.

Collision mask 31 covers physics layers 1–5: World, Player, Enemy, NPC, and
Interactable. The attack can therefore overlap:

- the player (for enemy attacks),
- enemy bodies,
- the shopkeeper body (no `HealthComponent`, so no damage),
- and other bodies on those layers.

Only `body_entered` is handled; `Area3D` interactables do not produce a body
event. A body is skipped only when it is the attack's `source` or is already in
`hit_bodies`. An enemy's swing can damage a **different** enemy, and a player's
swing can damage any other character in front of it. This is recorded as
[NP-016](known-problems.md#np-016-attacks-can-damage-unintended-characters).

Each attack can hit several different bodies, but each body at most once. It is
not destroyed on hit; it remains for the rest of its lifetime.

### Damage value

`Weapon.attack()` overwrites the attack's `damage` with
`source.stats.total.attack`:

- Player: `attack + equipment bonus` (1 by default, 2 with the sword,
  3 with the axe).
- Bat: `attack` in `bat_stats.tres` (1 by default).
- Ghost: 5.

There is no attack stat on `WeaponData` in the live path. Enemy stats and player
stats use the same `Weapon` component.

---

## Health and death

`HealthComponent` is a `Node` child of the character. It holds `current_health`
and reads max health and stance from the `StatsComponent` next to it.

| Member | What it does |
| --- | --- |
| `current_health` | Health left; starts at max, but overkill can make it negative |
| `fill()` | Sets health to full. `Player._ready()` and `Enemy._ready()` call it once max health is known |
| `take_damage(amount)` | See below. Ignored once dead |
| `heal(amount)` | Adds health, never above max. Ignored once dead. Nothing calls it yet |
| `is_dead()` | `current_health <= 0` |
| `health_changed(current, max_health)` | After every change to current or max health. The HUD listens |
| `hit(amount)` | Every hit that got through; connected damage-number components display it |
| `staggered` | Enough damage to interrupt the owner, see [Stance](#stance). Not sent for a killing hit |
| `died` | Once, when health reaches 0. The `StateMachine` switches to its death state |

`take_damage(amount)`:

1. Subtracts `amount` from `current_health`; it does not clamp overkill to 0.
2. Logs the hit to `DebugUI`.
3. Plays the hit sound, flashes the character, and emits `health_changed` and `hit`.
4. At zero health emits `died`, calls `HitStopManager.hit_stop(0.02)` and stops.
   The character's `StateMachine` switches to its death state.
5. Otherwise applies the stance rule; on a stagger emits `staggered` and calls
   `HitStopManager.hit_stop(0.02)`. The `StateMachine` switches to its hurt state.

When the stats change (an item is equipped or removed), `HealthComponent` clamps
health to the new max and emits `health_changed`. This is the only clamp.
Gaining max health does not heal.

### Stance

The `stance` stat (`CharacterStats.stance`) lets a character absorb a number of
damage points before it staggers. It is a stat, so strategies can change it:

- `HealthComponent` adds up the damage since the last stagger.
- A hit below the threshold still reduces health but does **not** emit
  `staggered`, so the enemy stays in its current state and does not enter
  `EnemyHurt`.
- Once accumulated damage reaches the stance value, the signal fires and the
  accumulator resets.
- A killing hit sends `died` instead.

The player and the bat have the default `stance = 0.0` (every hit staggers).
`ghost_stats.tres` sets `stance = 5.0` (five damage before it staggers). A
stance-absorbed hit does **not** trigger hit stop.

### Player hurt and death

The player's `StateMachine` switches to `PlayerHurt` on `staggered` and to
`PlayerDeath` on `died`. `PlayerHurt` zeroes velocity and waits for its stun
timer.

`PlayerHurt.stun` is a typed float that is never assigned. The intended
`stun = 0.12` is commented out, so the state lasts one physics frame. The only
i-frames are collision layer 2: dash, hurt and death turn it off, idle and move
turn it back on, so the player cannot be hit while dashing or in those states.
The `iframes` stat is not read. See
[NP-011](known-problems.md#np-011-player-hurt-stun-is-zero-and-there-are-no-i-frames).

`PlayerDeath` falls over, waits 1.5 seconds, and calls `RunManager.end_run()`.
That reloads the game scene, so the run and any unsaved progress are lost. See
[NP-001](known-problems.md#np-001-no-run-save-or-resume).

### Enemy hurt and death

Enemy hurt and death are described in [Enemies](enemies.md). For combat
purposes:

- every hit that emits `staggered` sends the enemy to `EnemyHurt` (unless it is already hurt);
- the bat's hurt stun is 0.15 s, the gargoyle uses 0.3 s, and the ghost uses
  the 1.0 s default;
- reaching zero health sends the enemy to `EnemyDeath` from any state;
- `EnemyDeath` emits `killed`, removes collision, awards cash, and frees the
  body after a delay.

---

## Hit stop and camera shake

`HealthComponent` calls the `HitStopManager` autoload after a hit that emits
`staggered`:

```text
HitStopManager.hit_stop(0.02)
    Engine.time_scale = 0
    camera_3d.shake_on()          # noise amplitude 50
    await timer(0.02, ignore_time_scale)
    camera_3d.shake_off()         # amplitude 0
    Engine.time_scale = 1
```

This freezes **all** scaled gameplay, not just the attacker or victim. The
shake is positional noise on the Phantom Camera rig. Hits also play an audio
effect and flash the character; connected `DamageNumberComponent` nodes display
damage values. There is no knockback.

The hit-stop timer ignores time scale, so it ends in real time. Two overlapping
hit stops both run their own coroutines; the last one to finish sets
`Engine.time_scale` back to 1. Absorbed stance damage does not start hit stop.

---

## Pause behaviour

Pausing (`Esc` or the inventory) sets `SceneTree.paused = true`. The player,
enemies, attacks, and world stop processing. Several timers do not:

- the attack lifetime timer (`create_timer` default `process_always = true`);
- the weapon cooldown timer;
- enemy despawn timers;
- the dialogue timer is a `Timer` node under the always-processing UI, so it
  also continues.

An attack spawned just before pausing can therefore be freed while the game is
paused, and the cooldown can expire. This is the bug the original notes called
"Pause Destroyal". It is tracked as
[NP-020](known-problems.md#np-020-attack-and-despawn-timers-expire-while-paused).

Hit stop is separate from pause: hit stop changes `Engine.time_scale`, while
pause changes `SceneTree.paused`.

---

## What combat does and does not use

| Number | Where it lives | Read by damage code? |
| --- | --- | --- |
| Max health | `CharacterStats.max_health`, through `stats.total.max_health` | Yes, for initial health and HUD |
| Current health | `current_health` on the `HealthComponent` | Yes |
| Attack | `CharacterStats.attack` | Yes, as `total.attack` |
| Move speed | `CharacterStats.move_speed` | Movement and chase only |
| Stance | `CharacterStats.stance`, through `stats.total.stance` | Yes, stagger threshold |
| Windup / recovery | `CharacterStats` | Enemy AI only |
| Attack speed | Player and enemy stats | **No** |
| Attack size | Player and enemy stats | **No** |
| Defence | Player and enemy stats | **No** |
| Crit chance | Player and enemy stats | **No** |
| Crit multiplier | Player and enemy stats | **No** |
| I-frames | Player and enemy stats | **No** |
| Life steal | Player and enemy stats | **No** |
| Weapon reach/cooldown/swing | `Weapon` and `Attack.tscn` | Yes, but fixed |
| `WeaponData` fields | `Resources/Items/**` | **No** |

The player's `total.max_health`, `total.move_speed`, `total.attack`, and
`total.stance` are read by gameplay. Enemy AI also reads its own
`total.windup_time` and `total.recovery_time`. The equipment UI displays the
other bonuses, but combat ignores them. See
[NP-015](known-problems.md#np-015-only-four-player-stats-affect-gameplay).

---

## Editor-tunable values

No code changes are needed to tune the existing numbers:

| What | Where |
| --- | --- |
| Player swing cooldown | `WeaponComponent` in `Scenes/Characters/Player/skellington.tscn` (`0.65`) |
| Enemy swing cooldown | `WeaponComponent` in the enemy scene (`0.4` default) |
| Spawn distance / forward speed / tint | `WeaponComponent` on the character |
| Swing shape, lifetime, sprite frames | `Scenes/Dynamics/Attack.tscn` and `attack.gd` defaults |
| Player base damage / health / speed | `Resources/Characters/Player/average_skeleton.tres` |
| Bat, ghost, and gargoyle health, speed, damage, timings | `Resources/Characters/Enemy/*.tres` |
| Stagger threshold | `CharacterStats.stance`, in the character's `.tres` |
| Enemy cash reward | `cash_reward` on the enemy scene |
| Hit-stop duration | Hardcoded `0.02` in `HealthComponent.take_damage()` |
| Camera shake strength | `amplitude` on `Camera3D` (`50`) |

Because `WeaponData` is not read, changing attack values on an item resource
does nothing. Create or edit `WeaponData` only if you are implementing that
system.

---

## Verifying combat

1. Start the game and enter the hub door.
2. Enter any combat room with an `EnemySpawnArea`; bats spawn based on current
   floor and depth. Elite rooms may also spawn ghosts, and selected rooms include
   authored gargoyles.
3. Hit the bat three times with the sword (5 health, 2 damage per hit). Without
   equipment it takes five hits (1 damage).
4. Confirm the bat enters hurt, dies, awards cash, and the room opens doors.
5. Pause during a swing and wait: the swing is freed while paused even though
   the screen is frozen.
6. In a gargoyle room, test a player-tracking instance and a static-direction
   instance. Confirm a fireball damages the player, stops on world geometry, and
   visually points along its path. See [Enemies](enemies.md#gargoyle-firing-and-projectile)
   for mode settings and [UI](ui.md#debug-console) for the debug console.

The ghost scene uses the same melee pipeline and can be spawned as an elite-room
extra at qualifying depths. Its 5 stance means it does not stagger until it has
taken 5 damage, and its 15 health and 5 attack make it much tougher than the bat.

---

## Known combat limitations

- Equipped weapons do not change reach, cooldown, swing, or visuals.
- Attack speed, size, defence, crit, i-frames, and life steal are unused.
- No blocking, dodging, parrying, knockback, or damage types.
- No enemy health bars; damage numbers are shown by the connected
  `DamageNumberComponent`.
- Attacks can hit unintended characters on layers 1–5.
- Timers expire during pause.
- Player and melee enemy attacks use the same red/white swing sprite with only a
  tint difference. Gargoyles use a separate fireball visual and impact burst.
- Hits play a sound and flash the character; damage numbers and camera shake
  provide additional feedback.

The full register is in [Known problems](known-problems.md).

*China #1*
