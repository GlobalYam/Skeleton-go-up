# Combat

Combat has a working melee pipeline and one enemy projectile. Melee weapons
spawn a moving `Area3D` swing; gargoyles launch `Fireball3D` projectiles. Both
damage through `HealthComponent`, which sends characters to hurt or death
states. Each melee weapon's numbers (damage, size, reach, timing, look) come from
its `WeaponData` resource (chunk W1); items and rings add to damage, size and
attack speed, and attack strategies can change an attack when it spawns or hits.

This page describes the current source. For the intended weapon/effect model,
see [Stats roadmap](stats-plan.md). For the player states that call into this
pipeline, see [Player](player.md).

---

## Files and responsibilities

| File | Class | Responsibility |
| --- | --- | --- |
| `Scripts/Items/Weapons/weapon_data.gd` | `WeaponData` | Every number of one weapon's attack, its look and its own attack strategies |
| `Resources/Weapons/*.tres` | — | `player_unarmed` (player), `bat_unarmed`, `ghost_unarmed` |
| `Scripts/Components/weapon_component.gd` | `Weapon` | Reads a `WeaponData`; cooldown, aim fallback, spawns an `Attack` and runs `on_spawn` |
| `Scripts/Combat/attack.gd` | `Attack` | Moves the swing, tracks hits, runs `modify_hit_damage`, applies damage |
| `Scripts/Strategies/attack_strategy.gd` | `AttackStrategy` | Base for strategies that change an attack: `on_spawn`, `modify_hit_damage` |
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
    │  cooldown check, then the cooldown starts
    │  damage = data.damage + stats.get_bonus(attack)
    │  size = data.attack_size × stats.total.attack_size
    │  strategies = character's attack strategies, then the weapon's
    │  instantiate Attack.tscn into the current level
    │  position attack_distance forward and Attack.DEFAULT_HEIGHT (1 m) up, point along direction
    │  on_spawn(attack) for each strategy
    ▼
Attack (Area3D)
    │  moves every physics frame; expire("wall") if its centre would meet a wall,
    │  expire("time") when attack_lifetime is up
    │  body_entered → skip source, already-hit bodies, enemy-on-enemy
    ▼
Attack.on_hit(body)
    │  HealthComponent.find_on(body)   (direct child only)
    │  damage through each strategy's modify_hit_damage, in order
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

## Weapons

Every `Weapon` component attacks with one `WeaponData`, read through `data`:
the held weapon (`equipped`) if there is one, otherwise the character's own
(`innate`, assigned in the character's scene).

Held weapons (2026-11-18): every `Weapon` keeps the character's own attack in
`innate` (`player_unarmed`, `bat_unarmed`, ...) and never forgets it. The **main
hand** (`EquipmentSlot.Type.HAND`) only accepts `WeaponItemData`, an `EquipmentData`
with a `weapon`: the Sword, Mace, Dagger, Halberd, Ghetto Bludgeon and Broken
Sword. While one is held it replaces the innate attack: `Player._on_inventory_changed()` calls `Weapon.set_weapon()` with its
weapon, or `null` for an empty hand. Held items that are not weapons (Bottle, Can)
are a separate kind of item for the **off-hand** (`OFF_HAND`) and never touch
attacks. Weapons are not found in runs: for now they are bought in the hub's wares
shop, a weapon shop comes later. Off-hand items are treasure.

| Weapon | Damage | Item's attack | Strength scaling | Size | Distance | Travel | Recovery | Own effect |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `player_unarmed` | 1 | - | 1 | 2 × 2 | 1.5 | 2.0 | 0.75 | |
| `dagger_weapon` | 1 | 1 | 0.25 | 2 × 2 | 2.0 | 3.0 | 0.2 | |
| `sword_weapon` | 2 | 2 | 0.75 | 3 × 3 | 1.5 | 2.0 | 0.55 | |
| `ghetto_bludgeon_weapon` | 2 | 3 | 1 | 3 × 3 | 1.5 | 2.0 | 0.8 | 25% to bleed, always crits bleeding enemies |
| `broken_sword_weapon` | 1 (fixed) | - | 0 | 3 × 3 | 1.5 | 1.0 | 0.4 | Always 1 damage, 2 on a crit; ignores `attack` and `strength` |
| `halberg_weapon` (Halberd) | 4 | 4 | 2 | 3 × 6 | 2.0 | 1.5 | 1.2 | |
| `mace_weapon` | 4 | 4 | 2.5 | 4.5 × 4.5 | 2.0 | 1.5 | 1.5 | Spikes on crit |

The sword's and dagger's items also give +10% attack speed, the mace's +10 crit chance.

The innate weapons of every character:

| `WeaponData` field | Meaning | Player | Bat | Ghost |
| --- | --- | --- | --- | --- |
| `damage` | Damage of one hit, before bonuses | 1 | 1 | 5 |
| `attack_size` | Width and length in metres the swing is drawn at; the hitbox is the ellipse that fits it | 3 × 3 | 3 × 3 | 3 × 3 |
| `attack_lifetime` | Seconds the attack stays | 0.25 | 0.25 | 0.25 |
| `attack_distance` | Metres in front of the wielder | 1.5 | 1.5 | 3.0 |
| `attack_velocity` | Travel speed in m/s, added to the wielder's velocity. Not attack speed | 2.0 | 2.0 | 1.5 |
| `expire_on_walls` | Expires when its centre point meets a wall | yes | yes | yes |
| `inherit_velocity` | The wielder's own movement is added to the attack's | yes | yes | yes |
| `windup_time` | Enemy windup before the strike | 0 | 0.35 | 0.6 |
| `recovery_time` | The cooldown; an enemy stands still this long after striking | 0.75 | 0.25 | 1.2 |
| `swing_frames`, `attack_tint` | Look; empty `swing_frames` keeps the scene's swing | white | red | red |
| `strategies` | The weapon's own attack strategies | none | none | none |

`Weapon.set_weapon(data)` swaps the weapon (for the hub, chunk W2).

`Weapon.get_reach()` is how far from the wielder the attack can hit: where it
spawns, plus the front half of its length, plus how far it travels in its
lifetime. Enemies use it to pick where to stand, see
[Enemies](enemies.md#reach).

### Cooldown

The component times its own cooldown in `_physics_process`, so it stops while the
game is paused. `get_cooldown()` is

```text
recovery_time / (1 + attack_speed / 100)    never below min_cooldown (0.1 s)
```

where `attack_speed` is the character's stat, a percent with 0 as normal speed
(the Ring of Dexterity raises it). Old saves still hold the former default 10,
which now means 10% faster. Enemies use the same number for their recovery
state, so the next windup starts once the weapon can attack again.

**Attack speed and attack velocity are separate.** `attack_speed` is how often
attacks come out (the cooldown above). `attack_velocity` is how fast an attack
travels: the weapon's `attack_velocity` plus the character's `attack_velocity`
stat, a flat number of m/s with 0 as the weapon's own speed.
The Ring of Dexterity raises only `attack_speed`.

### Damage, size and strategies

- **Damage** is `data.damage + stats.get_bonus(&"attack")`: the weapon's damage
  plus what items add to `attack`, plus `strength × data.strength_scaling`
  (`Weapon.get_damage()`, never below 1). `attack` is flat, so fast weapons gain the
  most from it; `strength` (the Ring of Strength, some items) is scaled per weapon:
  dagger 0.25, sword 0.75, unarmed and Ghetto Bludgeon 1, halberd 2, mace 2.5. Enemies
  grow by `attack` and have no strength. The base `attack` on the stat sheet
  is not used; old saves hold 1 there and the save is unchanged.
- **Size** is `data.attack_size × stats.total.attack_size` (the stat defaults to 1;
  no item raises it now).
- **Attack strategies**: the character's (from its `StatsComponent`, in source
  order) followed by the weapon's are copied onto the attack, then each one's
  `on_spawn(attack)` runs. On every hit, the damage goes through each strategy's
  `modify_hit_damage(attack, target, damage)` before `take_damage`. Before that, the
  crit is rolled with each strategy's `modify_crit_chance(attack, target, chance)`. Strategies
  keep no state; per-attack state belongs on the `Attack`. The first one in use is
  `AttackTrailStrategy` on the Can: it adds a particle scene
  (`crackle_trail.tscn`) as a child of each attack, which disappears with it. See the [adding items guide](guides/adding-items.md#attack-strategies-the-can-as-a-worked-example).
- **On-hit effects trigger on everything with health**: enemies, pots and the training
  dummy alike. A strategy does not check what kind of target it hit, unless that is its
  effect.
- **Fixed damage**: `FixedDamageStrategy` on the Broken Sword replaces the hit's
  damage after every other strategy has run: 1 normally, 2 on a critical hit. The
  `attack` stat, `strength` and its scaling, stat rolls and earlier damage
  strategies such as `SlowAttackDamageStrategy` are ignored. The weapon's
  `strength_scaling` is 0, so strength has no effect even before the strategy
  runs. Keep it last in a weapon's strategies, since a strategy after it can
  still add damage.

The player's swing is instant: the player does not use `windup_time`. Melee
enemies read windup and recovery through `Enemy.get_windup_time()` and
`get_recovery_time()`; the gargoyle, which has no `Weapon`, overrides them to read
its stat sheet.

### Idea, not built: a percent damage stat

There is no clean way to say "+20% damage" or "-20% damage" today:

- A multiplier on `attack` (`StatMultiplyStrategy`) misbehaves. `Weapon.get_damage()`
  uses total minus base attack, and the base is 1: x2 gives a bonus of +1 with no
  items, and +5 instead of +4 with a mace. The weapon's own damage is not multiplied.
- A multiplier on `strength` does nothing for a character that has none.
- Flat penalties (the Crown's -1, the blue Wizard hat's 0 to -5) hurt the dagger most
  up to the minimum of 1, and past that cost it nothing.

A `damage` stat on `CharacterStats`, in percent and 0 by default, would fix this:

```text
damage = max(1, (weapon damage + attack bonus + strength × strength_scaling) × (1 + damage / 100))
```

- Several sources add up before they multiply, so +20% and +30% are +50% and the
  equip order does not matter.
- Buffs and nerfs hit every weapon in the same proportion. The penalties above could
  become percentages.
- To build it: the stat, its name in `PERCENT_KEYS`, one line in `get_damage()` and a
  row in `PlayerStatsPanel`. `StatBonusStrategy`, rolls and tooltips pick it up by
  themselves. It is one more field in the save, so tell the save's owner.
- Decide first: what the total may not go below (-100% would leave only the minimum of
  1), and whether enemies' floor scaling should use it too.

Crits and hit strategies still come after it, as they do now.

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
| Root | `Area3D`, `collision_layer = 0`, `collision_mask = 6` (Player + Enemy) |
| Collision shape | The scene's `BoxShape3D` `(3, 1, 3)` only gives the size and height; each attack replaces it with an ellipse |
| Visual | `AnimatedSprite3D` playing `Resources/AttackSprites/attack_swing_frames.tres` (`attack_swing.png`, 18 frames) |
| Script defaults | `lifetime = 0.25`, `damage = 1.0` |

`Attack._ready()` connects `body_entered`, gives the attack a hitbox of
its own and sizes it and the swing from `size` (zero keeps the scene's 3 × 3). The
hitbox is a 16-sided ellipse that fits what is drawn: for frames with empty space
round the drawing, attach `AttackFrames` to the `SpriteFrames` and set
`hitbox_scale` (0.57 for the swirl). `size` and `lifetime` can still be changed after spawning, for example
by an attack strategy. `_physics_process()` moves the node by `velocity * delta`;
`_process()` frees the attack when its lifetime ends.

The swing is an `AnimatedSprite3D` that plays a `SpriteFrames` resource from
`Resources/AttackSprites/` (open one in the editor to preview it in the
SpriteFrames panel). Each resource is a sheet cut into frames with the panel's
"Add frames from sprite sheet" tool; empty cells are simply left out, as in
`sparkle_frames.tres` (10 of the 4 × 3 cells). The animation's **Loop** flag picks
how it plays:

- Not looping (`attack_swing_frames.tres`): sped up or slowed down to play once
  over the attack's lifetime.
- Looping (`swirl_attack_frames.tres`): plays at its own FPS when the attack
  travels at `loop_reference_speed` (8 m/s), and in proportion to its speed
  otherwise. The speed includes the wielder's movement.

The speed is reset every frame, so strategies can change the lifetime or
velocity after spawning. `set_swing_frames(frames, animation)` swaps the
animation; every frame is drawn as long as the 3 m hitbox, whatever its size in
pixels. `WeaponData.swing_frames` and `AttackSpriteStrategy` (the Wizard hat's
swirl) use it.

The bat and the ghost have their own (`bat_attack_frames.tres`, `ghost_attack_frames.tres`, from
sonneponne's `bat_attack.png` and `ghost_attack.png`: 8 frames of 32 × 32, the last empty, played
once). Their `hitbox_scale` is 0.94 and 0.69, the widest drawing in their frames. Each is set as
`swing_frames` on `bat_unarmed.tres` and `ghost_unarmed.tres`, and any weapon or
`AttackSpriteStrategy` can use them too.

To add an attack animation: right-click `Resources/AttackSprites/` → New Resource →
SpriteFrames, add the frames from the sheet, set FPS and Loop, then assign it to
a weapon's `swing_frames` or an `AttackSpriteStrategy`.

The attack's position is its centre: the weapon spawns it
`Attack.DEFAULT_HEIGHT` (1 m) above the wielder's feet, and the hitbox and
sprite sit on it. With `expire_on_walls` (on for every attack, `WeaponData` can
turn it off) each physics frame casts a ray along the step the centre is about
to move, against the World layer only. A hit expires the attack. Only the centre
is checked, so a large attack reaches past edges and corners but never travels
through a wall. The hitbox itself only watches Player and Enemy.

Everything that ends an attack calls `expire(type)`, which frees it. `type` says
why: `"time"`, `"wall"`, later `"pierce"`. It is the place for end effects such
as particles; nothing reads `type` yet.

Every attack is made with `Attack.create()` and put in the level with `launch()`.
`get_source()` is whoever made it, null if it is gone (`Character.if_valid()`).
`stance_multiplier` is how much its hits count towards a stagger. Only a weapon's
attacks have strategies and crits: pulses and spikes set off no on-hit effects.

A body is skipped when it is the attack's `source`, is already in `hit_bodies`,
when an enemy's attack touches another enemy, or when it is a prop and `hits_props`
is off. Each attack can hit several
different bodies, but each body at most once. It is not destroyed on a hit.

## Health and death

`HealthComponent` is a `Node` child of the character. It holds `current_health`
and reads max health and stance from the `StatsComponent` next to it.

| Member | What it does |
| --- | --- |
| `current_health` | Health left; starts at max, but overkill can make it negative |
| `fill()` | Sets health to full. `Player._ready()` and `Enemy._ready()` call it once max health is known |
| `take_damage(amount, stance_multiplier, attacker)` | See below. Ignored once dead |
| `heal(amount)` | Adds health, never above max. Ignored once dead. Nothing calls it yet |
| `is_dead()` | `current_health <= 0` |
| `health_changed(current, max_health)` | After every change to current or max health. The HUD listens |
| `hit(amount)` | Every hit that got through; connected damage-number components display it |
| `hurt(amount, attacker)` | The same, with who dealt it or null |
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

The player has the default `stance = 0.0`: every hit staggers, even one with a stance
multiplier of 0. Every enemy has at least 1, so a hit that should not stagger, such as
a bleed or the stink aura, does not. The bat, wizard and walking gargoyle have 1.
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
| Damage, size, reach, travel speed, timing, tint of a weapon | Its `WeaponData` in `Resources/Weapons/` (`player_unarmed`, `bat_unarmed`, `ghost_unarmed`) |
| Swing shape, lifetime, sprite frames | `Scenes/Dynamics/Attack.tscn` and `attack.gd` defaults |
| Player base damage / health / speed | `Resources/Characters/Player/average_skeleton.tres` |
| Bat, ghost, and gargoyle health and speed; gargoyle damage and timings | `Resources/Characters/Enemy/*.tres` |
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
