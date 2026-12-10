# Characters, health and weapons: the plan

How the player, enemies and damageable props share their core parts: stats,
strategies, health, attacking, hit feedback and the state machine. It builds on
the [stats plan](stats-plan.md), which covers items, rings and strategies, and
changes where some of that plan's pieces live.

This started as a plan, not a description of working code. Most of it is now
implemented in the project: `CharacterStats`, `StatsComponent`, the shared
health/state machine/components, chunk W1 (weapons from `WeaponData` and attack
strategies) and W2 (the hub weapon rack) are built. Rings and the per-instance
item rolls from the stats plan are built too. This page still describes the
target design where it goes beyond the current code. For what the code does
today, read [Combat](combat.md), [Player](player.md),
[Enemies](enemies.md) and [Save and stats](save-and-stats.md).

---

## The idea

Behaviour lives in **components that work on any node**: a player, an enemy, a
crate or a turret. A thin `Character` base class only wires those components
together for things that move.

| Before this plan | Problem |
| --- | --- |
| `PlayerStats` and `EnemyStats` repeat the same ten stats | Adding a stat means editing both, and more |
| The player's stats resource is shared between player instances when there is no save (checked headless) | Bonuses and debug changes carry into the next run |
| Strategies live in a `StrategyComponent` on the player only | Enemies and props would each need it wired separately |
| Each state connects `damage_taken` by hand in the `.tscn` (11 connections); the hurt state polls health to find death | A new state without the connection ignores hits and cannot die |
| Health is a field on the stats, changed directly by `HealthComponent` | No healing, i-frames or health signal for enemy health bars |
| `HealthComponent`, `Weapon` and enemy states reach into `owner.stats` without checking | Anything without stats fails silently or crashes |
| The player and enemy state machines are near line-for-line copies | Fixes have to be made twice |

---

## Decisions

| Decision | Choice | Instead of |
| --- | --- | --- |
| How characters share code | Components that work on any node, plus a thin `Character` base class | A thick base class with the logic in it, or components only |
| Stat data | `CharacterStats`, a resource that is never changed at runtime; `.tres` files stay shared templates | Duplicating the stats resource per character and remembering to do it |
| One stats class | `CharacterStats` for every character and prop; `EnemyStats` is removed; values that do not apply are 0 (the player's windup) | Separate player and enemy stats classes |
| `PlayerStats` | Stays, extends `CharacterStats`, and keeps the save fields (`cash`, item IDs/rolls, rings, weapon unlocks). Still the save record | Renaming it |
| Stats at runtime | `StatsComponent`, a node holding two `CharacterStats` sheets, `base` and `total`, and the strategy sources | The `StrategyComponent` node next to a separate stats resource |
| Stat layers | Two sheets of one class: `stats.base.max_health` and `stats.total.max_health`; the bonus is `total - base` when the UI needs it. A stat is one export on `CharacterStats`, nothing else (decided 2026-10-27 during C1) | `base_*`, `bonus_*` and `total_*` versions of every stat, each listed by hand |
| When stats are rebuilt | The code that changes the sources calls `rebuild()` once when it is done; there is no automatic rebuild per change | A `changed` signal per add or remove (that clamped health on in-between values) |
| Strategy groups | `enum Group { RUN, META }` | `&"run"` / `&"meta"` names, where a typo is silent |
| Damageable props | `Prop` extends `Character` and carries the same `StatsComponent`, `HealthComponent` and `StateMachine`, with its own states. A pot just sets its max health (changed 2026-11-01, see [section 7](#7-props)) | Health only, with its own max health number; props without a state machine |
| Current health | Owned by `HealthComponent`; max health comes from the stats | A field on the stats resource |
| Clamping health | `HealthComponent` clamps to max when the stats change. The only clamp; there is no floor, so overkill takes health below 0 (decided 2026-11-01) | Every caller clamping after a rebuild; flooring health at 0 |
| Hit feedback | `HealthComponent` owns i-frames and stagger, and emits `hit`; hit stop and knockback listen to it | The attack or each hurt state deciding |
| Hurt and death | One shared state machine listens to `staggered` and `died` and switches to the character's hurt and death states | Each state wiring `damage_taken`, the hurt state polling health |
| The state machine | One `StateMachine` and `State` for player, enemies and props; the states themselves stay different | Two copies of the machine |
| Weapons | A `WeaponComponent` per weapon, each with its own `WeaponData` and cooldown; the player has one weapon (an off-hand weapon is out of scope for now and may never be built) | One weapon per character with its numbers on the component |
| Attack numbers | Live on `WeaponData`, including windup and recovery. The character's `attack` and `attack_speed` stats stay, as modifiers on top of the weapon: extra damage, and a shorter recovery (changed 2026-11-16, see [Rings](rings.md#stat-hooks-chunk-r3)) | Attack timing as character stats; attack speed and size as the weapon's base numbers on the character |
| Save system | Not changed by this plan; only the two save functions on the player read through the new names. Save issues stay in [Known problems](known-problems.md) | Fixing the save flow here |
| Step 8 of the stats plan | Dropped: current health moves to `HealthComponent` in chunk C2 | A separate late step |

---

## 1. `CharacterStats`: the data

A resource holding the numbers a character or prop starts with. Nothing writes to
it during play, so one `.tres` can be shared by every bat.

```gdscript
class_name CharacterStats
extends Resource

## One export per stat, no prefix: every int or float export is a stat
@export var max_health: float = 6.0
@export var move_speed: float = 10.0
...
@export var windup_time: float = 0.0
@export var recovery_time: float = 0.0

## The stats, read from this script's exports in declaration order. The stat sheet,
## tooltips, StatBonusStrategy's fields and the save use it
static func stat_names() -> Array[StringName]
## Copies every stat from another sheet
func copy_from(other: CharacterStats) -> void
```

- A new stat is one export here. Nothing else lists the stats.
- `PlayerStats extends CharacterStats` and keeps the save-only fields: `cash`,
  `single_equipment_ids`, `item_rolls`, `ring_levels`, `equipped_rings` and
  `unlocked_weapon_ids`, plus legacy fields the migration still reads
  (`equipped_ids`, `storage_ids`, `hat_ids`, `ring_ids`, `recovery_pickup_ids`,
  `inventory`). It is still the save record (`SaveGame.player_stats`). `cash` is
  not a `CharacterStats` stat and must not appear in `stat_names()`; it is
  reached through `stats.base as PlayerStats` and only mutated through
  `Player.add_cash()` / `spend_cash()`. The save copies the stat fields with
  `copy_from` and the save-only fields explicitly; the save is version 8.
- `bat_stats.tres` and `ghost_stats.tres` switch their script to `CharacterStats`.
- `windup_time` and `recovery_time` moved to `CharacterStats` in C1 and on to
  `WeaponData` in W1, see [section 6](#6-weapons). The player does not use the
  stat versions; the gargoyle (an enemy without a `Weapon`) still does.
- W1 moved the base attack numbers to the weapon. The attack stats that remain
  (`attack`, `attack_speed`, `attack_velocity`, `attack_size`, `strength`,
  `damage_percent`) are modifiers on top of it; `attack` is added as a bonus
  (`get_bonus`, not the base value). The unused stats are removed later (see the
  stats plan's "Unused stats").

## 2. `StatsComponent`: the stats at runtime

A node on every character and damageable prop. Other components find it with
`StatsComponent.find_on(owner)`.

```gdscript
class_name StatsComponent
extends Node

signal changed

## How long a source lasts: RUN until the run ends, META across runs
enum Group { RUN, META }

## The starting sheet, shared and never written to
@export var base: CharacterStats
## base after every held stat strategy ran: what gameplay reads
var total: CharacterStats

## total minus base for one stat, for the stat sheet
func get_bonus(key: StringName) -> float

func add_source(source: Variant, strategies: Array[Strategy], group: Group) -> void
func remove_source(source: Variant) -> void
func clear_group(group: Group) -> void
func has_source(source: Variant) -> bool
func get_sources(group: Group) -> Array
func get_stat_strategies(except_source: Variant = null) -> Array[StatStrategy]
func get_attack_strategies() -> Array[AttackStrategy]

## Copies base into total, runs each stat strategy on total in order, then emits changed once
func rebuild() -> void
## The same on any sheet, for the equip preview
static func apply_strategies(sheet: CharacterStats, from: CharacterStats, strategies: Array[StatStrategy]) -> void
```

- The strategy API came from `StrategyComponent` and the node is deleted. The
  live component has since added `Group.CONDITION`, `get_strategies()`,
  `on_added`/`on_removed` strategy hooks and `stance_follows_max_health`.
- Gameplay reads `character.stats.total.move_speed`. `total` is rebuilt in place,
  so a reference to it stays valid.
- A stat strategy gets the `total` sheet and changes it directly, such as
  `sheet.max_health += 2`. Windup and recovery are on the sheet, so strategies can
  change them too.
- Adding and removing sources does not touch the stats. Whoever changes the
  sources calls `rebuild()` once at the end, so a swap never shows an in-between value.
- The equip preview runs the same strategies on a `CharacterStats` of its own with
  `apply_strategies` and compares it with `total`.

## 3. `HealthComponent`: everything about health

```gdscript
class_name HealthComponent
extends Node

## After every change to current or max health
signal health_changed(current: float, max_health: float)
## Every hit that got through, for hit feedback
signal hit(amount: float)
## Enough damage since the last stagger to interrupt the owner. Not sent for a killing hit
signal staggered
## Once, when health reaches 0
signal died

var current_health: float

func is_dead() -> bool
## Sets health to full, called by the owner once its max health is known
func fill() -> void
func take_damage(amount: float) -> void
func heal(amount: float) -> void
func kill() -> void              # takes all remaining health: the player's reset and the kill plane
```

Built in C2:

- Current health lives here. Max health is read from the `StatsComponent`.
- On `StatsComponent.changed`, health is clamped to the new max. Nothing else clamps.
- Stance is a stat, `CharacterStats.stance`, so strategies can change it like
  windup and recovery. It replaced `Enemy.stance` and the `parent.get("stance")`
  workaround. The ghost's 5 is in `ghost_stats.tres`.
- Damage and healing are ignored once dead, so `died` is sent once.
- Current health is not floored at 0: a killing hit leaves the overkill as negative
  health. A pot's death state uses it to scale how hard its pieces fly.
- Hit stop still runs inside `take_damage`, on staggering hits only, as before.
- The player HUD listens to `health_changed`. Enemy health bars and bosses with
  phases can listen to it too.
- I-frames stay as they are: every player state switches collision layer 2
  itself (dash, hurt and death turn it off, idle and move turn it back on). The
  `iframes` stat is not read.

Later:

- `take_damage` gets the `Attack` (W1), so `hit` can carry it for knockback.
- Hit stop and knockback move to listeners on `hit`.
- Life steal calls `heal()`.

## 4. The shared state machine

The player and enemy state machines become one `StateMachine` with one `State`
base. The states stay different: the player has idle, move and dash; enemies have
idle, combat, windup and recovery.

```gdscript
@export var hurt_state: State
@export var death_state: State
```

The machine connects to its owner's `HealthComponent`. `staggered` switches to
`hurt_state`, `died` switches to `death_state`. No state wires damage in the
`.tscn` any more, and the hurt state no longer checks health every frame.

Built in C3:

- `StateMachine` is `Scripts/Utility/state_machine.gd`; `State` reuses the unused
  `Scripts/Utility/state.gd`. `PlayerState`, `EnemyState` and the two old machines
  are gone. Node names did not change, so transition names stay the same.
- A stagger while already in the hurt state is ignored, as before.
- A killing hit sends only `died` (C2 also sent `staggered` so the hurt state
  could find the death), so it goes straight to death without a hurt frame.
- The machine exposes `character`; since C4 every state reads its body as
  `get_parent().character`.

Enemies share one set of states with small differences between kinds. Ranged
enemies use the same states; their attack is the difference (see W1).

## 5. `Character`: the thin base class

```gdscript
class_name Character
extends CharacterBody3D

@onready var stats: StatsComponent = StatsComponent.find_on(self)
@onready var health: HealthComponent = HealthComponent.find_on(self)
@onready var state_machine: StateMachine = StateMachine.find_on(self)
```

- `Player`, `Enemy` and `Prop` extend it. It holds typed references to the components
  and the hit flash, nothing else.

Built in C4 (`Scripts/Characters/character.gd`):

- `StateMachine.character` is typed `Character`, and `StateMachine.find_on()`
  matches the other components.
- Every state reaches its body as `get_parent().character`.
- `Weapon.source` and `Attack.source` are typed `Character`, so `source.stats` is
  checked by the editor.
- No shared movement helpers yet: the player and enemies share no movement code.
  They go here when they do.
- Weapons are referenced by the subclass: the player has one, an enemy usually
  one, a boss as many as it needs.

### Hit flash

`Character.flash(duration, color)` covers the character in a colour that fades out.

- **What flashes:** every `GeometryInstance3D` under the character, looked up on each
  call. There is no model reference: equipped items attached later flash with the
  model, and meshes added or freed since the last call (a pot's shards) are handled.
  Anything else 3D placed under a character, such as a prompt, would flash too.
- **How:** one unshaded, alpha-blended `StandardMaterial3D` per character, set as each
  mesh's `material_overlay`. The meshes' own materials, often shared between all bats,
  are never changed, and hitting one bat never flashes another.
- **Render priority:** the overlay uses `RENDER_PRIORITY_MAX`. The ghost's material uses
  alpha antialiasing, which sorts it as transparent; without the priority the ghost was
  drawn over its own flash and only its cut-out feather and tail tip showed it. The
  overlay ignores texture alpha, so cut-out parts flash as their full shape.
- **Fade:** a tween on the character fades the alpha to 0, then clears the overlays. A new
  flash restarts it. Tweens follow `Engine.time_scale`, so the model stays fully
  coloured through the 0.02 s hit stop and fades afterwards.

Who calls it, all in `HealthComponent.take_damage()` except the shards:

| Hit | Flash |
| --- | --- |
| Killing hit | Red, 0.5 s, before `died` is sent |
| Hit that staggers (stance reached) | Red, 0.25 s |
| Hit below the stance | White, 0.25 s |
| A prop breaking (`PropDeath`, after `explode()`) | White, 0.25 s on the shards, replacing the red |

Stance 0 means every hit staggers, so the player always
flashes red. Every enemy and the training dummy have at least 1 stance, so hits below it show white. The
colours and durations live in `HealthComponent`, so every character flashes the same;
they move to the character if one ever needs its own.

## 6. Weapons

### `WeaponData`

A resource describing one weapon. It stops extending `EquipmentData`: weapons are
not inventory items.

| Field | Meaning |
| --- | --- |
| `id`, `weapon_name`, `icon` | For the hub choice |
| `damage` | Damage of one hit, before strategies |
| `strength_scaling` | Damage added per point of the wielder's `strength` |
| `attack_size` | Width and length of the hitbox and swing |
| `attack_lifetime`, `attack_distance`, `attack_velocity` | How the attack moves |
| `windup_time` | Seconds of wind-up before the strike, 0 for an instant player swing. Moved from the stats |
| `recovery_time` | Seconds after an attack before the weapon can attack again: **the weapon's cooldown** (there is no separate `cooldown` field). Moved from the stats; replaces `Weapon.cooldown` |
| `inherit_velocity` | Whether the wielder's own movement is added to the attack's |
| `swing_frames`, `attack_tint` | Look |
| `expire_on_walls` | The attack expires when its centre point meets a wall; on by default |
| `strategies` | Attack strategies that belong to this weapon only |

### `WeaponComponent`

- Holds one `WeaponData` and its own cooldown, timed by the component itself
  rather than a scene tree timer. The cooldown is
  `recovery_time / (1 + attack_speed / 100)`, never below `min_cooldown`, where
  `attack_speed` is the character's stat (the Ring of Dexterity raises it). This
  is the live chunk R3/W1 formula.
- `attack(direction)` spawns the attack from the weapon's numbers, then copies the
  character's attack strategies (from the `StatsComponent`) followed by the
  weapon's own strategies onto it, and calls their `on_spawn`.
- `set_weapon(data)` swaps the weapon, for the hub.
- A character can have several, such as a boss. Each has its own cooldown, so two
  weapons never block each other.

### Player and bosses

- The player has one `WeaponComponent`, used by `attack` and chosen in the hub with
  `set_weapon`.
- **Off-hand weapons are out of scope** (decided 2026-11-18): a second
  `WeaponComponent` on the player with a `secondary_attack` input may never be
  built. Nothing in W1 depends on it; if it comes back, it is a second component
  as described above.
- The hub choice is saved: unlocked weapon IDs live in
  `PlayerStats.unlocked_weapon_ids`, and the held main-hand item is saved through
  `single_equipment_ids["HAND"]`. An older save with a weapon held counts it as
  unlocked on load.
- A boss has as many `WeaponComponent`s as it has attacks; its states pick one.
- `EnemyAnimation` reads windup and recovery from the weapon the enemy is using.

### Character attack stats

Changed 2026-11-16 with the rings. The weapon holds the base numbers (damage,
windup, recovery); two character stats stay as modifiers that apply to every weapon
the character uses:

- `attack` is added to the weapon's damage as a bonus (`stats.get_bonus`, so the
  base value on the sheet is not used); `strength` scales with the weapon's
  `strength_scaling` (the Ring of Strength raises it, since 2026-11-30);
- `damage_percent` multiplies the weapon's whole damage;
- `attack_speed` is a percent that shortens the weapon's recovery, see
  [`WeaponComponent`](#weaponcomponent) (the Ring of Dexterity raises it);
- `attack_velocity` is flat m/s added to the weapon's attack travel speed, and
  `attack_size` multiplies its hitbox.

Anything more specific (for example "+1 damage against ghosts") becomes an attack
strategy on items and rings.

The player does not use the `windup_time` and `recovery_time` stats: the weapon's
`WeaponData` supplies both. The stats remain for the gargoyle, which has no
`Weapon`, and because the save holds the player's whole base sheet.

### The Hand slot and the hand items

Decided 2026-11-18. Held weapons (2026-11-18): every `Weapon` keeps the character's own attack in
`innate` (`player_unarmed`, `bat_unarmed`, ...) and never forgets it. The **main
hand** (`EquipmentSlot.Type.HAND`) only accepts `WeaponItemData`, an `EquipmentData`
with a `weapon`: the Sword, Mace, Dagger, Halberd, Ghetto Bludgeon and Broken
Sword. While one is held it replaces the innate
attack: `Player._on_inventory_changed()` calls `Weapon.set_weapon()` with its
weapon, or `null` for an empty hand. Held items that are not weapons (Bottle, Can)
are a separate kind of item for the **off-hand** (`OFF_HAND`) and never touch
attacks. Weapons are not found in runs: they are unlocked and taken at the hub's
weapon rack, which saves the unlocked IDs. Off-hand items are treasure.
The old Sword and Axe items were removed; their bonuses became `sword_weapon` and
`mace_weapon`. Their old IDs 1 and 2 were later reused by Duck floatie and Cowboy
Belt, so a pre-expansion save may restore one of those instead.

## 7. Props

Changed 2026-11-01: props are characters that usually stand still, not bare
components on a static body. They need their own hurt and death behaviour, and some
will attack.

Implemented:

- `Prop` (`Scripts/Characters/Props/prop_base.gd`) extends `Character`.
- States are in `Scripts/Characters/Props/states/`: `PropIdle`, `PropHurt`, `PropDeath`.
- `Scenes/Characters/Props/prop_base.tscn` holds the `Prop` body, its components and
  its states. A prop scene inherits it and adds its stats sheet, collision box and
  model; `pot_01_prop.tscn` to `pot_04_prop.tscn` do this.
- Each pot asset (`Assets/3D/asset_scenes/pot_0X.tscn`) has the `BreakableAsset` script
  and links its own broken scene. `PropDeath` only calls `explode()` if the model has
  it, so the rest of the prop knows nothing about the broken scene.
- A broken scene's direct children must be the `RigidBody3D` pieces, each with its mesh
  first and its shape second. `explode()` gives each piece a convex shape, because the
  imported concave shapes fall through CSG floors. The shapes are made once per broken scene,
  when the first pot of that kind is ready (with the room), and shared by every pot of that kind:
  making them on every break took about 1.5 ms a pot.
- Pots break on any damage from any attack, including an enemy's. They have the default
  max health of 1 and sit on the Enemy layer, which attacks already hit.
- A broken pot always pays the player its `cash_reward`, whoever broke it, and triggers
  the usual hit stop and camera shake.
- `PropAnimation` (`Scripts/Characters/Props/prop_animation.gd`) plays a prop model's
  hurt animation, the same split as enemies: the states own the timing, this node owns
  the animation. It finds the model's `AnimationTree` and, on every entry to
  `PropHurt`, restarts the tree's `hurt_animation` state (default `"hurt"`) with
  `playback.start()`. The tree's own transitions take it back to idle. Props without a
  hurt animation leave the node out.
- Training dummy (`Scenes/Characters/Props/training_dummy_prop.tscn`), in the hub. It
  inherits `prop_base.tscn` and uses `Resources/Props/training_dummy_stats.tres`:
  1,000,000 max health and stance 1, so every hit of 1 or more staggers it, giving the hit stop and
  the jerk. Its `PropHurt` has `stun_time = 0.45`, below the player's 0.65 s attack
  cooldown: a hit during the stun is ignored, as for enemies. It has a `PropAnimation`
  node. `cash_reward = 0`. No special death: it
  uses `PropDeath` like the pots.
- The model (`Assets/3D/asset_scenes/target_dummy.tscn`) is scaled on the prop's `Model`
  node, not on the body. Its hurt-to-idle crossfade must stay shorter than the 0.47 s
  `hurt` clip, or the switch back starts at once and the jerk is lost.

Planned:

- Hazardous props: props that attack, using a `WeaponComponent` like an enemy.

---

## Order

One stable feature per chunk. Each is reviewed and committed before the next.

| # | Chunk | Fixes or enables |
| --- | --- | --- |
| C1 | `CharacterStats` as data, `StatsComponent` with the strategies; `StrategyComponent` and `EnemyStats` removed | Shared stats between players, the duplicated stat fields, strategies on any character |
| C2 | `HealthComponent` owns current health, healing and the signals; stance becomes a stat; HUD on `health_changed`. I-frames stay as the collision-layer switching | One clamp, healing, enemy health bars |
| C3 | Shared `StateMachine` and `State`; hurt and death driven by health signals | States wired by hand, death found by polling |
| C4 | Thin `Character` base; `Player` and `Enemy` extend it | One way to reach any character's parts |
| 3 | Run equipment rules (stats plan step 3) | Partially built: hats stack, pickup is interact-based and run gear clears on death; stacking still exists and a replaced item drops rather than being destroyed |
| 4 | Rings (stats plan step 4) | Built: meta progression, see [Rings](rings.md) |
| W1 | `WeaponData` drives `WeaponComponent`; windup and recovery move to it, recovery is the cooldown and `attack_speed` shortens it; `AttackStrategy` with `on_spawn` and `Attack.on_hit` (stats plan steps 5 and 7). **Built 2026-11-18**: damage is weapon damage plus the `attack` bonus and strength scaling, `attack_size` stays a stat multiplier, `expire_on_walls` included, the gargoyle keeps its stat timing | Weapons that differ, attack strategies, ranged attacks |
| 6 | The enemy spawner adds strategies to `enemy.stats` (stats plan step 6) | Partially built: floor scaling and big-boss buffs add per-enemy sources; the full run-flow spawner is still open |
| W2 | Choosing the weapon in the hub. **Built 2026-11-20**: the weapon rack unlocks with cash, takes/puts away weapons, and saves `unlocked_weapon_ids`. ~~A secondary `WeaponComponent` and the `secondary_attack` input~~: off-hand weapons are out of scope for now and may never be built | Weapon choice |

---

## Still open

- **Order of chunks 3 and 4 against W1.** Resolved in practice: W1, W2 and rings
  are built; chunk 3 remains partial.
- **I-frame time.** An export on `HealthComponent` or the `iframes` stat.
- ~~The Hand slot~~: decided 2026-11-18, see [The Hand slot](#the-hand-slot-and-the-hand-items).
- ~~The weapon shop~~: built as the hub weapon rack.
- ~~Saving the hub weapon choice~~: built with `unlocked_weapon_ids` and the
  saved main-hand item.
- **Knockback.** Who applies it (a listener on `hit`, or an attack strategy) and
  where resistance lives.
- **Life steal** needs the damage actually dealt, which `Attack.on_hit` returns.
