# Combat

Combat has a working melee pipeline and one enemy projectile. Melee weapons
spawn a moving `Area3D` swing; gargoyles launch `Fireball3D` projectiles. Both
damage through `HealthComponent`, which sends characters to hurt or death
states. Each melee weapon's numbers (damage, size, reach, timing, look) come from
its `WeaponData` resource (chunk W1); items and rings add damage, strength,
damage percent, size, crit chance, attack speed and attack velocity, and attack
strategies can change an attack when it spawns or hits.

This page describes the current source. For the intended weapon/effect model,
see [Stats roadmap](stats-plan.md). For the player states that call into this
pipeline, see [Player](player.md).

---

## Files and responsibilities

| File | Class | Responsibility |
| --- | --- | --- |
| `Scripts/Items/Weapons/weapon_data.gd` | `WeaponData` | Every number of one weapon's attack, its look and its own attack strategies |
| `Resources/Weapons/*.tres`, `Resources/Weapons/unarmed/*.tres` | — | Player and enemy weapons: `player_unarmed`, `bat_unarmed`, `ghost_unarmed`, `wizard_unarmed`, `lil_guy_unarmed`, `walking_gargoyle_unarmed`, plus the item weapons |
| `Scripts/Components/weapon_component.gd` | `Weapon` | Reads a `WeaponData`; cooldown, aim fallback, spawns an `Attack` and runs `on_spawn` |
| `Scripts/Combat/attack.gd` | `Attack` | Moves the swing, rolls crits, tracks hits, runs strategies, applies damage |
| `Scripts/Strategies/attack_strategy.gd` | `AttackStrategy` | Base for strategies that change an attack: `on_spawn`, `modify_crit_chance`, `modify_hit_damage` |
| `Scripts/Components/health_component.gd` | `HealthComponent` | Owns current health; damage, healing, stance, `staggered`/`died`, hit stop |
| `Scenes/Components/weapon_component.tscn` | — | Bare `Node` with the `Weapon` script |
| `Scenes/Dynamics/Attack.tscn` | — | `Area3D` swing: sprite, shape, defaults |
| `Scripts/Characters/Player/player_idle.gd` | `PlayerIdle` | Accepts attack input while standing |
| `Scripts/Characters/Player/player_move.gd` | `PlayerMove` | Accepts attack input while moving |
| `Scripts/Characters/Enemies/states/enemy_recovery.gd` | `EnemyRecovery` | Makes the enemy's one attack |
| `Scripts/Characters/Enemies/states/enemy_combat.gd` | `EnemyCombat` | Straight chase used by enemies that hold a combat token |
| `Scripts/Characters/Enemies/states/enemy_combat_retreat.gd` | `EnemyCombatRetreat` | Backs away when the player is too close |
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
    │  damage = data.damage + attack bonus + strength × data.strength_scaling,
    │           then × (1 + total.damage_percent / 100), rounded, min 1
    │  crit_chance = stats.total.crit_chance
    │  size = data.attack_size × stats.total.attack_size
    │  strategies = character's attack strategies, then the weapon's
    │  instantiate Attack.tscn into the current level
    │  position attack_distance forward and Weapon.attack_height (1 m) up, point along direction
    │  on_spawn(attack) for each strategy
    ▼
Attack (Area3D)
    │  moves every physics frame; expire("wall") if its centre would meet a wall,
    │  expire("time") when attack_lifetime is up
    │  body_entered → skip source, already-hit bodies, enemy-on-enemy
    ▼
Attack.on_hit(body)
    │  HealthComponent.find_on(body)   (direct child only)
    │  roll the crit with each strategy's modify_crit_chance; a crit doubles
    │  damage and counts ×5 towards stagger
    │  damage through each strategy's modify_hit_damage, in order
    ▼
HealthComponent.take_damage(amount, stance_multiplier, attacker)
    │  amount = round(amount); current_health -= amount (can go below 0 on overkill)
    │  health_changed, hit, hurt
    │  at 0: died signal → StateMachine → PlayerDeath / EnemyDeath
    │        HitStopManager.hit_stop(0.02)
    │  else stance check → staggered signal → StateMachine → PlayerHurt / EnemyHurt
    │                      HitStopManager.hit_stop(0.02)
```

Melee damage is applied on overlap. Gargoyle fireballs travel to their first
World or Player collision and damage the player on impact. There is no player
projectile, block, dodge window, armour calculation, or life steal; crits exist
on every normal weapon attack (see [Damage, size and strategies](#damage-size-and-strategies)).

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
| Damage | Gargoyle's `stats.total.attack × (1 + damage_percent / 100)`, delivered through `HealthComponent` |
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
with a `weapon`: the Sword, Mace, Dagger, Halberd, Ghetto Bludgeon, Spear, Staff, Broken
Sword and Training sword. While one is held it replaces the innate attack: `Player._on_inventory_changed()` calls `Weapon.set_weapon()` with its
weapon, or `null` for an empty hand. Held items that are not weapons (Bottle, Can)
are a separate kind of item for the **off-hand** (`OFF_HAND`) and never touch
attacks. Weapons are not found in runs: they are unlocked and taken from the hub's
weapon rack. Off-hand items are treasure.

| Weapon | Damage | Item's attack | Strength scaling | Size | Distance | Travel | Recovery | Own effect |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `player_unarmed` | 1 | - | 0.5 | 2 × 2 | 1.5 | 2.0 | 0.75 | |
| `dagger_weapon` | 1 | 1 | 0.25 | 2 × 2 | 2.0 | 3.0 | 0.2 | |
| `sword_weapon` | 1 | 2 | 0.75 | 3 × 3 | 1.5 | 2.0 | 0.55 | |
| `training_sword_weapon` | 2 | - | 0.625 | 3 × 3 | 1.5 | 2.0 | 0.625 | Halfway between unarmed and the Sword (with its item): 2 damage, 0.625 s; rack only, 5 cash |
| `ghetto_bludgeon_weapon` | 2 | 3 | 1 | 3 × 3 | 1.5 | 2.0 | 0.8 | 25% to bleed, always crits bleeding enemies |
| `broken_sword_weapon` | 1 (fixed) | - | 0 | 3 × 3 | 1.5 | 1.0 | 0.4 | Always 1 damage, 2 on a crit; ignores `attack` and `strength` |
| `halberg_weapon` (Halberd) | 4 | 4 | 2 | 3 × 6 | 2.0 | 1.5 | 1.2 | |
| `mace_weapon` | 4 | 4 | 2.5 | 4.5 × 4.5 | 2.0 | 1.5 | 1.5 | Spikes on crit |
| `spear_weapon` | 3 | 2 | 1 | 1.5 × 3 | 4.0 | 2.0 | 0.6 | Ghost thrust sprite; +10 stance damage. Spawns so far out (near edge 2.5 m away) that it misses enemies right next to you |
| `staff_weapon` | 2 | 1 | 0.25 | 1.5 × 1.5 | 1.5 | 25.0 | 0.55 | Wizard swirl, 1 s lifetime, `WIZARD_SPELL` sound. Item: on hit, extend the target's conditions by 0.5 s; 5% Curse for 10 s |

The sword's, dagger's and staff's items also give +10% attack speed, the mace's +10 crit chance
and the spear's +15 crit chance.

Enemy weapon attacks are always red (`Weapon.ENEMY_ATTACK_TINT`), whatever weapon they hold and
whatever tint an item's strategy sets; the player's use the weapon's `attack_tint`. The swing
sprites are drawn for a left-handed swing: `Weapon.mirror_swing` (on for the player only, set on
the WeaponComponent in `skellington.tscn`) flips them (`flip_v`) to match the player's right-handed
animation. Lil guys swing left-handed and leave it off.

The innate weapons of every character:

| `WeaponData` field | Meaning | Player | Bat | Ghost |
| --- | --- | --- | --- | --- |
| `damage` | Damage of one hit, before bonuses | 1 | 1 | 5 |
| `attack_size` | Width and length in metres the swing is drawn at; the hitbox is the ellipse that fits it | 2 × 2 | 2 × 2 | 4 × 6 |
| `attack_lifetime` | Seconds the attack stays | 0.25 | 0.25 | 0.25 |
| `attack_distance` | Metres in front of the wielder | 1.5 | 1.5 | 3.0 |
| `attack_velocity` | Travel speed in m/s, added to the wielder's velocity. Not attack speed | 2.0 | 5.0 | 3.0 |
| `expire_on_walls` | Expires when its centre point meets a wall | yes | yes | yes |
| `inherit_velocity` | The wielder's own movement is added to the attack's | yes | yes | yes |
| `windup_time` | Enemy windup before the strike | 0 | 0.35 | 0.6 |
| `recovery_time` | The cooldown; an enemy stands still this long after striking | 0.75 | 0.25 | 1.2 |
| `swing_frames`, `attack_tint` | Look; empty `swing_frames` keeps the scene's swing | white | red | red |
| `attack_sound` | `SoundEffect` played where the attack comes out (`Player.attack()`); only the player plays it, enemies use their own `weapon_sound` | `WEAPON_SLASH` | none | none |
| `attack_sound_volume_db` | Added to `attack_sound`'s volume for this weapon only (dB, negative is quieter). The Staff uses -18 | `0.0` | none | none |
| `strategies` | The weapon's own attack strategies | none | none | none |

The wizard and the modular lil guy (and the knight, rogue and wild card built on
it) use `wizard_unarmed.tres`/`lil_guy_unarmed.tres`: 2 damage, 1.5 × 1.5 m,
1.0 s lifetime, 18 m/s, windup 0.8 s (wizard) or 0.65 s (lil guy), recovery 1.5 s
or 0.35 s. The walking gargoyle uses `walking_gargoyle_unarmed.tres`: 5 damage,
3 m distance, 7.5 m/s, 0.6 s windup, 1.2 s recovery. A held weapon from a
loadout replaces the modular enemy's innate attack, just as the player's main hand
does.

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

- **Damage** is `data.damage + stats.get_bonus(&"attack")` plus
  `strength × data.strength_scaling`, then multiplied by
  `1 + stats.total.damage_percent / 100` (`Weapon.get_damage()`, rounded and never
  below 1). `attack` is flat, so fast weapons gain the most from it; `strength`
  (the Ring of Strength, some items) is scaled per weapon: dagger 0.25, sword
  0.75, unarmed and Ghetto Bludgeon 1, halberd 2, mace 2.5. Enemies grow mostly by
  `damage_percent` from floor scaling or items, and the ones wearing gear can have
  strength too. The base `attack` on the stat sheet is not used; old saves hold 1
  there and the save is unchanged.
- **Size** is `data.attack_size × stats.total.attack_size` (the stat defaults to 1;
  the Farmer's hat adds 0.5, and the big boss doubles it).
- **Crits**: the attack's `crit_chance` is copied from `stats.total.crit_chance`.
  Each strategy's `modify_crit_chance()` can change it; a hit crits when
  `randf() * 100` is below it. A crit doubles damage, counts ×5 towards stagger,
  and spawns the yellow crackle. The player starts at 10% crit. `crit_multiplier`
  is not used by this roll; only the Broken Sword's `FixedDamageStrategy` reads it.
- **Attack strategies**: the character's (from its `StatsComponent`, in source
  order) followed by the weapon's are copied onto the attack, then each one's
  `on_spawn(attack)` runs. On every hit, the damage goes through each strategy's
  `modify_hit_damage(attack, target, damage)` before `take_damage`. Before that, the
  crit is rolled with each strategy's `modify_crit_chance(attack, target, chance)`. Strategies
  keep no state; per-attack state belongs on the `Attack`. The first one in use is
  `AttackTrailStrategy` on the Can: it adds a particle scene
  (`crackle_trail.tscn`) as a child of each attack, which disappears with it. See the [adding items guide](guides/adding-items.md#attack-and-condition-strategies).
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

### Percent damage

`CharacterStats.damage_percent` is a percent multiplier on the whole hit, 0 by
default:

```text
damage = max(1, (weapon damage + attack bonus + strength × strength_scaling) × (1 + damage_percent / 100))
```

- Several sources add up before they multiply, so +20% and +30% are +50% and the
  equip order does not matter.
- It hits every weapon in the same proportion, unlike a flat `attack` bonus.
- `EnemyScalingStrategy` raises it every floor after the first (+20% per floor,
  compounding, by default; the boss's own scaling +25%), and the big boss adds more.
- It is in `PERCENT_KEYS`, so tooltips format it as a percentage; the live stat
  sheet still omits it (see
  [NP-034](known-problems.md#np-034-some-stats-are-missing-or-misformatted-in-the-ui)).
- It is saved as part of the stat sheet, so old saves load with 0.
- The result is rounded to a whole number and never below 1, so a large negative
  bonus still leaves 1 damage.

Crits and hit strategies still come after it.

### Aim direction

`Player.get_aim_direction()` converts the mouse position into a world-space
horizontal vector:

- It starts from the player's position at `aim_height = 1.0` above the origin.
- It measures the screen offset from that point to the cursor.
- It uses the camera's right axis and the horizontal part of its forward axis.
- It divides the vertical offset by `camera.global_basis.z.y` to correct for the
  camera's downward tilt.
- With a zero offset it returns the skeleton model's front (`+Z`).

With a controller, `Player` reads `aim_left/right/up/down` from the right stick
and runs it through the same fixed isometric axes as movement. Inside
`aim_stick_deadzone` the stick is ignored and the player faces its movement, or
keeps its last facing when standing still. The dash also stores its direction as
the last controller aim.

This math assumes an **orthographic camera looking down at an angle**. The
current camera is exactly that (orthographic size 20, offset `(16, 28, 16)`,
`v_offset` 0.5). A perspective or straight-down camera would make aiming drift
from the cursor. There is no mouse aim arrow; the controller's crosshair is drawn
by the HUD at `HUD.controller_crosshair_distance`, and the mouse cursor is the
only mouse indicator.

---

## The attack node

`Scenes/Dynamics/Attack.tscn`:

| Property | Value |
| --- | --- |
| Root | `Area3D`, `collision_layer = 0`, `collision_mask = 6` (Player + Enemy) |
| Collision shape | The scene's `BoxShape3D` `(3, 1, 3)` only gives the size and height; each attack replaces it with an ellipse |
| Visual | `AnimatedSprite3D` playing `Resources/AttackSprites/attack_swing_frames.tres` (`attack_swing.png`, 18 frames) |
| Script defaults | `lifetime = 0.25`, `damage = 1.0`, `crit_chance = 0` |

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
| `fill()` | Sets health to full. The player, enemies and props call it once max health is known |
| `take_damage(amount, stance_multiplier, attacker)` | Rounds the amount, then see below. Ignored once dead |
| `heal(amount)` | Adds rounded health, never above max. Ignored once dead. The loot chest's full-heal reward calls it |
| `is_dead()` | `current_health <= 0` |
| `health_changed(current, max_health)` | After every change to current or max health. The HUD listens |
| `hit(amount)` | Every hit that got through; connected damage-number components display it |
| `hurt(amount, attacker)` | The same, with who dealt it or null |
| `staggered` | Enough damage to interrupt the owner, see [Stance](#stance). Not sent for a killing hit |
| `died` | Once, when health reaches 0. The `StateMachine` switches to its death state |

`take_damage(amount)`:

1. Rounds `amount` to the nearest whole number and subtracts it from
   `current_health`; it does not clamp overkill to 0.
2. Logs the hit to `DebugUI`.
3. Plays the impact sound and emits `health_changed`, `hit` and `hurt`.
4. At zero health flashes the character red, emits `died`, calls
   `HitStopManager.hit_stop(0.02)` and stops. The character's `StateMachine`
   switches to its death state.
5. Otherwise applies the stance rule; on a stagger flashes red, emits `staggered`
   and calls `HitStopManager.hit_stop(0.02)`. A non-staggering hit flashes white.
   The `StateMachine` switches to its hurt state on a stagger.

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
a bleed or the stink aura, does not. The bat, wizard, lil guy and walking gargoyle
have 1; the static gargoyle has 4; `ghost_stats.tres` sets `stance = 5.0`. Every
enemy also turns on `StatsComponent.stance_follows_max_health`, so floor scaling or
items that raise its max health raise its stagger threshold in the same proportion.
A stance-absorbed hit does **not** trigger hit stop.

### Player hurt and death

The player's `StateMachine` switches to `PlayerHurt` on `staggered` and to
`PlayerDeath` on `died`. `PlayerHurt` zeroes velocity and waits for its stun
timer. `StateMachine.change_to()` sets the new state before calling its `enter()`, and stops if
`enter()` caused another change: dying there (the Grunge pants' On-dash self-damage) wins over
the state being entered.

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
- the bat and walking gargoyle use 0.15 s, the wizard, lil guy, knight, rogue,
  wild card and static gargoyle use 0.3 s, and the ghost uses the 1.0 s default;
- reaching zero health sends the enemy to `EnemyDeath` from any state;
- `EnemyDeath` emits `killed`, removes collision, awards cash, and frees the
  body after a delay.

---

## Hit stop and camera shake

`HealthComponent` calls the `HitStopManager` autoload after a killing hit and
after a hit that emits `staggered`:

```text
HitStopManager.hit_stop(0.02)
    Engine.time_scale = 0
    camera_3d.shake_on()          # noise amplitude 10 by default
    await timer(0.02, ignore_time_scale)
    camera_3d.shake_off()         # amplitude 0
    Engine.time_scale = 1
```

This freezes **all** scaled gameplay, not just the attacker or victim. The
shake is positional noise on the Phantom Camera rig. Without a live player camera
the manager returns without changing the time scale. Hits also play an audio
effect and flash the character; a `DamageNumberComponent` on the character shows each hit as
floating text (bigger and orange for a crit, red on the player), see
[effects](effects.md#healing-and-floating-text). There is no knockback.

The hit-stop timer ignores time scale, so it ends in real time. Two overlapping
hit stops both run their own coroutines; the last one to finish sets
`Engine.time_scale` back to 1. Absorbed stance damage does not start hit stop.

---

## Pause behaviour

Pausing (`Esc` or the inventory) sets `SceneTree.paused = true`. The player,
enemies, attacks, and world stop processing. Attack lifetime (`_process`) and the
weapon cooldown (`_physics_process`) now stop too, so a swing no longer expires
and a cooldown no longer finishes behind the pause menu.

Several cleanup timers still use `SceneTree.create_timer()` with its default
`process_always = true` and do continue:

- enemy and prop despawn timers;
- fireball impact cleanup;
- attack-trail and particle-emitter cleanup;
- the dialogue timer, a `Timer` under the always-processing UI.

The attack half of the old "Pause Destroyal" bug is fixed; dead bodies and
effects can still disappear while frozen. See
[NP-020](known-problems.md#np-020-attack-and-despawn-timers-expire-while-paused).

Hit stop is separate from pause: hit stop changes `Engine.time_scale`, while
pause changes `SceneTree.paused`.

---

## What combat does and does not use

| Number | Where it lives | Read by combat? |
| --- | --- | --- |
| Max health | `CharacterStats.max_health`, through `stats.total.max_health` | Yes, for initial health and HUD |
| Current health | `current_health` on the `HealthComponent` | Yes |
| Attack | `CharacterStats.attack` | Only the item bonus; the weapon owns the base damage |
| Strength | `CharacterStats.strength` | Yes, scaled by the weapon's `strength_scaling` |
| Damage percent | `CharacterStats.damage_percent` | Yes, multiplies the whole hit |
| Move speed | `CharacterStats.move_speed` | Movement and chase only |
| Attack speed | `CharacterStats.attack_speed` | Yes, shortens the weapon cooldown |
| Attack velocity | `CharacterStats.attack_velocity` | Yes, adds to attack travel speed |
| Attack size | `CharacterStats.attack_size` | Yes, multiplies the weapon's hitbox |
| Stance | `CharacterStats.stance`, through `stats.total.stance` | Yes, stagger threshold |
| Windup / recovery | `CharacterStats` | Enemies without a `Weapon` (the gargoyle); melee enemies read their `WeaponData` |
| Crit chance | `CharacterStats.crit_chance` | Yes, every normal attack |
| Crit multiplier | `CharacterStats.crit_multi` | Only `FixedDamageStrategy` on the Broken Sword; normal crits are ×2 |
| Defence | Player and enemy stats | **No** |
| I-frames | Player and enemy stats | **No** |
| Life steal | Player and enemy stats | **No** |
| Cash gain | `CharacterStats.cash_gain` | Kill rewards only; the Crown's on-hit coins are a flat strategy amount, not damage |
| Body size | `CharacterStats.body_size` | Enemy model/collision scale; no damage effect |
| Weapon reach/cooldown/swing | `WeaponData` through `Weapon` and `Attack` | Yes |
| `WeaponData` fields | `Resources/Weapons/**` | Yes |

The player's `total.max_health`, `total.move_speed`, `total.attack` (bonus),
`total.strength`, `total.damage_percent`, `total.attack_speed`,
`total.attack_velocity`, `total.attack_size`, `total.crit_chance` and
`total.stance` are read by gameplay. Enemy AI also reads its own
`total.windup_time` and `total.recovery_time` when it has no `Weapon`. The
equipment UI displays the other bonuses, but combat ignores them. See
[NP-015](known-problems.md#np-015-defense-i-frames-and-life-steal-are-still-unused).

---

## Editor-tunable values

No code changes are needed to tune the existing numbers:

| What | Where |
| --- | --- |
| Damage, size, reach, travel speed, timing, tint of a weapon | Its `WeaponData` in `Resources/Weapons/` or `Resources/Weapons/unarmed/` |
| Swing shape, lifetime, sprite frames | `Scenes/Dynamics/Attack.tscn` and `attack.gd` defaults |
| Player base health / speed / timing | `Resources/Characters/Player/average_skeleton.tres` |
| Enemy health, speed, stance, gargoyle damage and timings | `Resources/Characters/Enemy/*.tres` |
| Per-floor enemy scaling | `Resources/Run/enemy_scaling.tres` |
| Big boss scaling and size | `big_boss_*` exports in `BaseRoom`'s Boss room group |
| Stagger threshold | `CharacterStats.stance`, in the character's `.tres` |
| Enemy cash reward | `cash_reward` on the enemy scene |
| Hit-stop duration | Hardcoded `0.02` in `HealthComponent.take_damage()` |
| Camera shake strength | `amplitude` on the player's `Camera3D` (`10` by default) |

`WeaponData` is read, so changing a weapon resource changes that weapon's damage,
size, reach, travel, timing and look. Item `attack`, `strength`, `damage_percent`
and other bonuses live on the item's stat strategies and are added on top.

---

## Verifying combat

1. Start the game and enter the hub door.
2. Enter any combat room with an `EnemySpawnArea`; bats, wizards, knights and
   rogues spawn based on current floor and depth. Elite rooms also spawn ghosts or
   walking gargoyles, and selected rooms include authored gargoyles.
3. On floor 1, hit the bat twice with the Sword (5 health; the sword's 2 weapon
   damage plus the item's +2 attack is 4 per hit). Without a weapon it takes five
   hits (1 damage).
4. Confirm the bat enters hurt, dies, awards cash, and the room opens doors.
5. Pause during a swing: the swing and the cooldown now freeze with the game. Kill
   an enemy and pause before it despawns; the despawn timer still runs.
6. In a gargoyle room, test a tracking instance and a static-direction instance.
   Confirm a fireball damages the player, stops on world geometry, and visually
   points along its path. See [Enemies](enemies.md#gargoyle-firing-and-projectile)
   for mode settings and [UI](ui.md#debug-console) for the debug console.
7. Open the debug menu and use its room picker to load a later floor or the boss
   room. Enemies should have more health, damage, attack speed and speed from
   `enemy_scaling`. The boss room has one Big Guy (the fifth-floor big boss is turned off).

The ghost scene uses the same melee pipeline and can be spawned as an elite-room
extra at qualifying depths. Its 5 stance means it does not stagger until it has
taken 5 damage, and its 15 health and 5 weapon damage make it much tougher than
the bat. The training dummy in the debug room has 1,000,000 health and the
`aura_target` group, so it shows every hit and aura without dying.

---

## Known combat limitations

- Defence, i-frames and life steal are unused. `crit_multi` only affects the
  Broken Sword's fixed-damage crit; normal crits are always ×2.
- No blocking, dodging, parrying, knockback, or damage types.
- No ordinary enemy health bar; damage numbers are shown by the connected
  `DamageNumberComponent`, and only the big boss shows health text (in debug mode).
- Attacks watch the Player and Enemy layers (props share the Enemy layer), so a
  wide swing can hit unintended bodies that are not skipped by `hits_props`.
- Some cleanup timers still expire while paused (enemy/prop despawn, fireball and
  particle cleanup).
- Player, bat and ghost attacks use separate swing sprite sheets and tints;
  gargoyles use a separate fireball visual and impact burst.
- Hits play a sound and flash the character; damage numbers and camera shake
  provide additional feedback.

The full register is in [Known problems](known-problems.md).

*China #1*
