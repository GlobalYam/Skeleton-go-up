# Combat

Combat is a small, working melee pipeline: a weapon spawns a moving `Area3D`
swing, the swing damages any body it overlaps, and a `HealthComponent` turns
that damage into a hurt or death state. It is **not** a stat-driven combat
system yet. The weapon always uses the same scene, reach, cooldown, and swing;
equipment only changes the damage number.

This page describes the current source. For the intended weapon/effect model,
see [Stats roadmap](stats-planDS.md). For the player states that call into this
pipeline, see [Player](player.md).

---

## Files and responsibilities

| File | Class | Responsibility |
| --- | --- | --- |
| `Scripts/Components/weapon_component.gd` | `Weapon` | Cooldown, aim fallback, spawns and positions an `Attack` |
| `Scripts/Combat/attack.gd` | `Attack` | Moves the swing, tracks hits, applies damage |
| `Scripts/Components/health_component.gd` | `HealthComponent` | Subtracts health, emits `damage_taken`, triggers hit stop |
| `Scenes/Components/weapon_component.tscn` | — | Bare `Node` with the `Weapon` script |
| `Scenes/Dynamics/Attack.tscn` | — | `Area3D` swing: sprite, shape, defaults |
| `Scripts/Characters/Player/player_idle.gd` | `PlayerIdle` | Accepts attack input while standing |
| `Scripts/Characters/Player/player_move.gd` | `PlayerMove` | Accepts attack input while moving |
| `Scripts/Characters/Enemies/enemy_recovery.gd` | `EnemyRecovery` | Makes the enemy's one attack |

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
    │  instantiate Attack.tscn into the current scene
    │  damage = source.stats.total_attack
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
    │  current_health -= amount
    │  stance check
    │  damage_taken signal → PlayerHurt / EnemyHurt
    │  HitStopManager.hit_stop(0.08)
    ▼
Hurt state checks current_health <= 0 → Death
```

Damage is instantaneous on overlap. There is no hit scan, projectile, attack
wind-up for the player, block, dodge window, armour calculation, critical hit,
or life steal.

---

## The player's weapon

The player's `WeaponComponent` is an instance of
`Scenes/Components/weapon_component.tscn` in `skellington.tscn`. The scene
overrides the script default cooldown:

| Setting | Script default | Player scene | Used? |
| --- | --- | --- | --- |
| Attack scene | `Scenes/Dynamics/Attack.tscn` | same | Yes |
| `attack_distance` | 1.5 m | 1.5 m | Yes |
| `attack_speed` | 1.0 m/s forward | 1.0 m/s | Yes |
| `cooldown` | 0.4 s | **0.65 s** | Yes |
| `attack_tint` | white | white | Yes |

`Weapon.attack()`:

1. Returns immediately if `can_attack` is false.
2. Starts a one-shot cooldown timer and sets `can_attack = false`.
3. Uses the horizontal part of the requested direction. If it is zero, it uses
   the wielder's forward (`-global_basis.z`).
4. Instantiates `Attack.tscn`, sets `source` to the wielder, sets
   `damage = source.stats.total_attack`, and adds it to
   `get_tree().current_scene` (not to the wielder).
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
`source.stats.total_attack`:

- Player: `base_attack + equipment bonus` (1 by default, 2 with the sword,
  3 with the axe).
- Bat: `EnemyStats.base_attack` (1 by default).
- Ghost: 5.

There is no attack stat on `WeaponData` in the live path. Enemy stats and player
stats use the same `Weapon` component.

---

## Health and death

`HealthComponent` is a `Node` child of the character. It expects its parent to
have a `stats` object with `current_health`. `take_damage(amount)`:

1. Subtracts `amount` from `parent.stats.current_health`.
2. Logs the hit to `DebugUI`.
3. Applies the optional stance rule (see below).
4. Emits `damage_taken`.
5. Calls `HitStopManager.hit_stop(0.08)`.
6. Does nothing special at zero health; the character's hurt state notices and
   transitions to death.

There is no clamp at zero. Health can go negative if a large hit lands.

### Stance

`Enemy.stance` lets an enemy absorb a number of damage points before it
staggers:

- `HealthComponent` accumulates `stance_damage`.
- A hit below the threshold still reduces health but does **not** emit
  `damage_taken`, so the enemy stays in its current state and does not enter
  `EnemyHurt`.
- Once accumulated damage reaches the stance value, the signal fires and the
  accumulator resets.
- A hit that brings health to zero or below always fires the signal.

The bat has `stance = 0.0` (every hit staggers). The ghost has `stance = 5.0`
(five damage before it staggers). Because a stance-absorbed hit does not emit
`damage_taken`, it also does **not** trigger hit stop.

### Player hurt and death

The player's idle, move, and dash states connect `HealthComponent.damage_taken`
to their hurt transition. `PlayerHurt` then:

- zeroes velocity;
- checks health;
- if health is above zero, waits for its stun timer;
- if health is zero or below, transitions to `PlayerDeath`.

`PlayerHurt.stun` is a typed float that is never assigned. The intended
`stun = 0.12` is commented out, so the state lasts one physics frame. There are
no i-frames. See
[NP-011](known-problems.md#np-011-player-hurt-stun-is-zero-and-there-are-no-i-frames).

`PlayerDeath` falls over, waits 1.5 seconds, and calls `RunManager.end_run()`.
That reloads the game scene, so the run and any unsaved progress are lost. See
[NP-001](known-problems.md#np-001-no-run-save-or-resume).

### Enemy hurt and death

Enemy hurt and death are described in [Enemies](enemies.md). For combat
purposes:

- every hit that emits `damage_taken` sends the enemy to `EnemyHurt`;
- the bat's hurt stun is 0.15 s; the ghost uses the 1.0 s default;
- reaching zero health in `EnemyHurt` transitions to `EnemyDeath`;
- `EnemyDeath` emits `killed`, removes collision, awards cash, and frees the
  body after a delay.

---

## Hit stop and camera shake

`HealthComponent` calls the `HitStopManager` autoload after a hit that emits
`damage_taken`:

```text
HitStopManager.hit_stop(0.08)
    Engine.time_scale = 0
    camera_3d.shake_on()          # noise amplitude 50
    await timer(0.08, ignore_time_scale)
    camera_3d.shake_off()         # amplitude 0
    Engine.time_scale = 1
```

This freezes **all** scaled gameplay, not just the attacker or victim. The
shake is positional noise on the Phantom Camera rig. There is no hit flash,
knockback, damage number, or hit sound.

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
| Max health | `PlayerStats.base_max_health` / `EnemyStats.base_max_health` | Yes, for initial health and HUD |
| Current health | `stats.current_health` | Yes |
| Attack | `PlayerStats.base_attack` / `EnemyStats.base_attack` | Yes, as `total_attack` |
| Move speed | `PlayerStats` / `EnemyStats` | Movement and chase only |
| Attack speed | Player and enemy stats | **No** |
| Attack size | Player and enemy stats | **No** |
| Defence | Player and enemy stats | **No** |
| Crit chance | Player and enemy stats | **No** |
| Crit multiplier | Player and enemy stats | **No** |
| I-frames | Player and enemy stats | **No** |
| Life steal | Player and enemy stats | **No** |
| Weapon reach/cooldown/swing | `Weapon` and `Attack.tscn` | Yes, but fixed |
| `WeaponData` fields | `Resources/Items/**` | **No** |

Only the player's `total_max_health`, `total_move_speed`, and `total_attack` are
read by gameplay. The equipment UI displays the other bonuses, but combat
ignores them. See
[NP-015](known-problems.md#np-015-only-three-player-stats-affect-gameplay).

---

## Editor-tunable values

No code changes are needed to tune the existing numbers:

| What | Where |
| --- | --- |
| Player swing cooldown | `WeaponComponent` in `Scenes/Characters/Player/skellington.tscn` (`0.65`) |
| Enemy swing cooldown | `WeaponComponent` in the enemy scene (`0.4` default) |
| Spawn distance / forward speed / tint | `WeaponComponent` on the character |
| Swing shape, lifetime, sprite frames | `Scenes/Dynamics/Attack.tscn` and `attack.gd` defaults |
| Player base damage / health / speed | Inline `PlayerStats` in `skellington.tscn` |
| Bat and ghost health, speed, damage, timings | `Resources/Characters/Enemy/*.tres` |
| Enemy stagger threshold | `stance` on the enemy scene |
| Enemy cash reward | `cash_reward` on the enemy scene |
| Hit-stop duration | Hardcoded `0.08` in `HealthComponent.take_damage()` |
| Camera shake strength | `amplitude` on `Camera3D` (`50`) |

Because `WeaponData` is not read, changing attack values on an item resource
does nothing. Create or edit `WeaponData` only if you are implementing that
system.

---

## Verifying combat

1. Start the game and pick up the sword in the hub (auto-equips if the hand slot
   is empty).
2. Enter the hub door and follow doors until a combat room with a bat appears
   (combat rooms 04–06).
3. Hit the bat three times with the sword (5 health, 2 damage per hit). Without
   equipment it takes five hits (1 damage).
4. Confirm the bat enters hurt, dies, awards cash, and the room opens doors.
5. Pause during a swing and wait: the swing is freed while paused even though
   the screen is frozen.
6. Open the debug console to see `Attack Confirm`, `Hit for`, and hit-stop
   camera messages. See [UI](ui.md#debug-console).

The ghost scene uses the same pipeline but is not placed in any current room.
Its 5 stance means it does not stagger until it has taken 5 damage, and its
15 health and 5 attack make it much tougher than the bat.

---

## Known combat limitations

- Equipped weapons do not change reach, cooldown, swing, or visuals.
- Attack speed, size, defence, crit, i-frames, and life steal are unused.
- No blocking, dodging, parrying, knockback, or damage types.
- No enemy health bar or damage numbers.
- Attacks can hit unintended characters on layers 1–5.
- Timers expire during pause.
- Player and enemy attacks use the same red/white swing sprite with only a tint
  difference.
- No sound or hit VFX beyond the sprite and camera shake.

The full register is in [Known problems](known-problems.md).

*China #1*
