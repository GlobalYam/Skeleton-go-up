# Stats, items and weapons: the plan

Items change numbers only through strategies. A strategy is a small resource that
changes one thing, in the style of Bitlytic's
[Strategy-GDScript](https://github.com/Bitlytic/Strategy-GDScript). Every
character keeps the strategies that apply to it in its `StatsComponent`,
tagged with where each one came from, and its weapon reads them when it attacks.

The things that carry strategies come in three kinds with different lifetimes:
rings that last between runs, run items that are lost on death, and weapons chosen
in the hub.

This began as a plan and much of it is now working code; the forward-looking
sections remain design. Agreed 2026-10-21 on branch `StrategySystem`. On
2026-10-23 the [character plan](character-plan.md) changed
where some pieces live: strategies moved from `StrategyComponent` into a
`StatsComponent` (done in chunk C1), current health moves into `HealthComponent`, and attack numbers into
`WeaponData`. Where the two plans differ, the character plan wins. For what the code does today, read
[Save and stats](save-and-stats.md), [Combat](combat.md) and
[Inventory](inventory.md).

> **Update — per-instance stat rolls, tag pools and hub weapons are implemented.**
> `StatRollRange` + `ItemData.stat_rolls` + `ItemFactory.create()` +
> `InventoryItem.rolled_stats` give chest and pickup items their own stat
> values. A roll replaces the authored amount for that stat; old saves keep the
> authored fallback. Equipped rolls save in `PlayerStats.item_rolls` (v8).
> 45 of the 55 item resources now author `stat_rolls`, the registry implements
> tag pools and weighted picks, and the treasure room uses them. The hub weapon
> rack unlocks and saves weapons. Still missing: the debug-only wares shop does
> not roll. The rest of this page is the forward-looking design.

---

## Current state

| Piece | State | Consequence |
| --- | --- | --- |
| Item stats | One or more `StatBonusStrategy` entries in `ItemData.strategies`, optionally overridden per instance by `stat_rolls` | Several stats affect gameplay; others are data-only |
| Random stat rolls | `StatRollRange` + `ItemFactory` + `InventoryItem.rolled_stats`; chest, room pickup and hand pickup | 45 of 55 items roll; the wares shop and the weapon rack deliberately hand out unrolled copies |
| `ItemEffect` | Deleted | Replaced by strategies |
| `WeaponData` | Used by `Weapon` since W1; `WeaponItemData` holds the main-hand item | Weapons have their own damage, size, timing, strength scaling and look |
| `Weapon` component | Reads `WeaponData`; damage from `data.damage + stats.get_bonus("attack") + strength × strength_scaling`, then `damage_percent`; timing from `WeaponData.recovery_time` shortened by `attack_speed` | The place attack strategies are applied |
| `Attack._on_body_entered` | Calls `Attack.on_hit()` with the attack's strategies | The place hit strategies are applied |
| Stacking | Identical stackable items merge into one `InventoryItem` with a `quantity` | Rolled items never merge; stacking remains a placeholder for unrolled items |
| Rings | `RingData` levels in `RingComponent`, five worn slots, saved on `PlayerStats` | Built; bought and upgraded at the hub ring shop, see [Rings](rings.md) |
| Pickups | Interact to take; acquisition equips or replaces | Already interact-based |
| Enemy stats | Each enemy has its own `StatsComponent`; its `.tres` base is shared, and `BaseRoom` adds per-enemy scaling | Enemy strategies are source-tagged, so one bat's scaling does not leak to another |

The live damage path today:

```text
WeaponData.damage + stats.get_bonus("attack") + strength x strength_scaling
    -> Weapon.get_damage() applies damage_percent
    -> Attack.on_hit() rolls crit and runs modify_hit_damage
    -> HealthComponent.take_damage()
```

---

## 1. Three kinds of thing

| | Rings | Run items | Weapons |
| --- | --- | --- | --- |
| What they are | About 10 unique rings, the progression between runs | Hats, chest, legs, shoes found during a run | The player's weapon |
| How they are got | Bought in the hub with cash from earlier runs | Picked up in a run by pressing interact | Chosen in the hub |
| Lifetime | Permanent, saved | Lost on death or when a run restarts | Permanent, saved |
| Several at once | Buying a ring again raises its level and adds its effect again | Head slot: any number of hats, all hats stack. Other slots: one item | One |
| Removing | Not for now | Only by being replaced; the old item is destroyed and never comes back | Swapped in the hub |
| Effects | Stats only, for now | Stat and attack strategies | Base attack values, possibly strategies |

### Identical items never merge

**Plan:** every item is always its own `InventoryItem`, in the bag, in a slot and
in the hat stack. Two identical hats are two entries. `InventoryItem.quantity`,
`ItemData.is_stackable` / `max_stack_size`, the merging in `InventoryManager` and
the multiplying by stack size in `PlayerStats` are removed.

**Current code:** stacking still exists for unrolled items, but per-instance
random rolls already make an item unique: `InventoryItem.can_stack_with()`
returns false when either item has `rolled_stats`, and
`InventoryManager._add_to_existing_stack()` refuses rolled items. The full
stacking removal remains step 3 below.

The only count in the system is a ring's level, and a ring is not an inventory
item: the level is how many times the ring has been bought.

### Rings

Designed in detail in [Rings](rings.md) (2026-11-16) and built in R2/R3, replacing
the `RingCollection` sketch that stood here. A ring is an id and an uncapped
level, kept in a `RingComponent` outside `InventoryManager` and saved on
`PlayerStats`; up to five are worn; effects are stat strategies only; rings are
bought, upgraded and equipped only in the hub's ring shop.

### Run items

- The head slot holds a list of hats. A new hat goes on top. Any hat can be
  dropped on its own (built 2026-12-02, `InventoryManager.hats`).
- Every other body slot holds one item. Equipping into a full slot destroys the
  old item. It does not go to the bag and cannot be equipped again.
- Items are only unequipped by being replaced.
- A pickup is taken by pressing interact, so an unwanted item can be left lying.
- When the run ends, by death or restart, every run item is removed.
- The bag and the inventory screen stay as they are for now and are repurposed
  for chests later. Looking through the hats one by one is already built: the
  head card has previous/next controls and shows the selected hat's position.

### Weapons

Chosen in the hub, not picked up. `WeaponData` stops extending `EquipmentData`
and becomes the hub loadout choice that the `Weapon` component reads. See
[section 6](#6-weapons).

---

## 2. Strategy types

There are two kinds of strategy. Both extend a shared `Strategy` base so an item
or ring can list them in one array.

```gdscript
class_name Strategy
extends Resource
```

### Stat strategies

Change the stats of whoever holds them: max health, move speed, attack and the rest.

```gdscript
class_name StatStrategy
extends Strategy

## Called every time the holder's stats are rebuilt. Only adds to the stats, never undoes
func apply(_stats: Resource) -> void:
	pass
```

One generic strategy covers every item and ring bonus. Since 2026-11-18 an item
uses `StatBonusStrategy` entries that each list every stat of
`CharacterStats.stat_names()` in the Inspector, 0 for the stats it leaves alone
(it used to be one entry per stat, each with a `stat` dropdown and an `amount`).
Most items need one; some use two or more:

```gdscript
@tool
class_name StatBonusStrategy
extends StatStrategy

var _amounts: Dictionary  # stat name to amount, stats at 0 left out

func apply(stats: CharacterStats) -> void:
	for key in _amounts:
		stats.set(key, stats.get(key) + _amounts[key])

# _get_property_list() / _get() / _set() show one float field per stat
```

Stats are rebuilt from base after the component changes: `base` is copied into
`total`, then every stat strategy runs on `total` in order. Removing an item is therefore
just a rebuild without it. After a rebuild, current health is clamped to the new
max health.

### Attack strategies

Change one attack, at two moments. This follows Bitlytic's `apply_upgrade(bullet)`,
with a second hook for hits.

```gdscript
class_name AttackStrategy
extends Strategy

## Called once when the attack spawns, after the weapon has filled in its own values.
## Change damage, size, speed or tint, or add nodes to the attack such as particles
func on_spawn(_attack: Attack) -> void:
	pass

## Called for each body the attack hits, before damage is dealt. Returns the damage
## this target takes. Crits, bonus damage against a kind of enemy, execute
func modify_hit_damage(_attack: Attack, _target: Node3D, damage: float) -> float:
	return damage
```

Spawn and hit hooks share one class because many effects need both: a pierce or
chain effect sets a counter at spawn and spends it on hits, and an element hat
tints the swing and burns on hit. Keeping them together keeps one idea in one
script and one `.tres`. The live `AttackStrategy` has since added
`modify_crit_chance(attack, target, chance)`, which runs before the crit roll.

### Rules for every strategy

- **No state on the strategy.** One `.tres` is shared by every item, ring and enemy
  that uses it. Anything that changes during an attack (pierce left, bodies chained
  to) lives on the `Attack`, as Bitlytic keeps `current_pierce_count` on the bullet.
- **An unusual item is one new script plus one `.tres`.** More hooks are added to
  `AttackStrategy` when the first item needs them.

---

## 3. The strategy component

> **Moved in C1.** This API was a separate `StrategyComponent`; chunk C1 of the
> [character plan](character-plan.md) moved it into `StatsComponent`, which also
> holds the bonuses and totals. The rules below still apply. The live component
> has since added `Group.CONDITION` for temporary conditions, `get_strategies()`,
> `strategy.on_added()` / `on_removed()` hooks, and `stance_follows_max_health`
> for enemies.

`StatsComponent` (`Scripts/Components/stats_component.gd`) is a component node
on every character that has stats: the player and every enemy. It is found the way
`HealthComponent` is: `StatsComponent.find_on(character)`, which returns null when the character has none.
`Player` and `Enemy` keep it as `stats`.

```gdscript
class_name StatsComponent
extends Node

## How long a source lasts: RUN until the run ends, META across runs
enum Group { RUN, META }

## Adds strategies from one source, after everything already held
func add_source(source: Variant, strategies: Array[Strategy], group: Group) -> void
## Removes every strategy that came from this source
func remove_source(source: Variant) -> void
## Removes every source in a group, such as every run item when a run ends
func clear_group(group: Group) -> void
func has_source(source: Variant) -> bool
func get_sources(group: Group) -> Array
## except_source leaves one source out, for the equip preview
func get_stat_strategies(except_source: Variant = null) -> Array[StatStrategy]
func get_attack_strategies() -> Array[AttackStrategy]      # step 5
## Copies base into total, runs each held stat strategy on it in order, emits changed once
func rebuild() -> void
## The same on any sheet, used by the equip preview
static func apply_strategies(sheet: CharacterStats, from: CharacterStats, strategies: Array[StatStrategy]) -> void
```

### Sources

Every strategy is stored with the source it came from, so removing a source
removes exactly its strategies from every array.

| Source | Key | Group | Strategies added |
| --- | --- | --- | --- |
| A ring | The ring's id | `META` | The ring's strategies, once per level |
| A hat or body item | Its `InventoryItem` | `RUN` | The item's strategies, once |
| The weapon | Its `WeaponData` | `META` | The weapon's strategies, if it has any |
| An enemy's buffs | The spawner | `RUN` | Whatever the spawner gives that enemy |

- A run item's key is the `InventoryItem`, never the `ItemData`: two identical hats
  share one `ItemData` but are two entries.
- A ring needs no instance: rings are unique, so the id is enough. Raising a ring's
  level removes its source and adds it again with one more copy.
- Any other system can be a source too, such as a challenge room's curse or a
  [condition](conditions.md).

### Order

Strategies apply in the order their sources were added. Rings and the weapon are
added before a run starts, so they come first; run items follow in the order they
were picked up. Multipliers are allowed; an item that multiplies gives a different
result depending on when it was picked up. Ring strategies only add, so their
order does not matter.

### The player

1. `InventoryManager` signals which item was equipped and which was destroyed.
   Until step 3, the player instead syncs on `stats_changed`: an item no longer
   worn is removed, a newly worn one added.
2. The player calls `stats.add_source(item, item.data.strategies, StatsComponent.Group.RUN)` and
   `remove_source(old_item)`.
3. `RingComponent` does the same for worn rings, in the `META` group.
4. When a run ends, `stats.clear_group(StatsComponent.Group.RUN)`.
5. Once every source is added and removed, the player calls
   `stats.rebuild()` and clamps current health to the new max. Adding and removing
   sources emits nothing: whoever changes them rebuilds once at the end, so a swap
   or a load never clamps health to an in-between max.

This replaced `PlayerStats.update_equipment_bonuses()`. The equip preview runs
`apply_strategies` on a `CharacterStats` of its own with the held strategies minus
the item that would come off, plus the candidate's, and compares it with `total`.

### Enemies

Each enemy scene has a `StatsComponent` (since C1). The enemy spawner gives each enemy its
strategies individually, as the source, when it spawns it, for example more
damage at higher depth or a buff in challenge rooms. An enemy rebuilds its own
`StatsComponent` the same way the player does.

### The shared character base class

Decided 2026-10-23: a thin `Character` base class that only holds typed references
to its components, with all behaviour in components that also work on props. See
the [character plan](character-plan.md).

---

## 4. Attacks

### On spawn, in the `Weapon` component

The weapon pulls the strategies from its owner's component on every attack, as Bitlytic's
weapon reads `player.upgrades`:

1. Spawn the `Attack` and fill in the weapon's own values (damage, tint, velocity).
2. Copy the character's attack strategies onto `attack.strategies`, followed by
   the weapon's own strategies (from its `WeaponData`).
3. Call `on_spawn(attack)` on each one.

The attack keeps its copy, so an item replaced mid-swing does not change an
attack already in the air. Enemy attacks go through the same component, so
enemies get the same behaviour for free.

### On hit, in the `Attack`

`Attack._on_body_entered`, where health is changed today, calls the attack's
`on_hit(target)`. It has two steps:

1. **`modify_hit_damage`:** the damage starts at `attack.damage` and goes through
   each strategy's `modify_hit_damage` in order.
2. **`take_damage`:** the result is passed to the target's `HealthComponent`.

---

## 5. Items

- `ItemData.strategies: Array[Strategy]` replaced the old effect objects. One
  list in the inspector; the component picks the stat and attack strategies out
  of it. Done. `ItemData.effects` is now only the written UI text, separate from
  `description`.
- Every `bonus_*` on `EquipmentData` became a `StatBonusStrategy` in that list,
  embedded in the item's `.tres`, and the fields are deleted. `bonus_attack` is a
  stat strategy on `attack` for now and moves to an attack strategy once weapons
  own their damage. Done.
- `EquipmentData.get_effective_stats()` adds up the item's `StatBonusStrategy`
  entries, so the tooltip and sheet did not change. Done.
- `ItemEffect` is deleted. Done.
- Rings get their own resource, `RingData`, with an id, name, icon, price and
  strategies. They are not `EquipmentData`.

---

## 6. Weapons

Weapons are designed in detail in the [character plan](character-plan.md#6-weapons);
the W1/W2 parts below are built. In short:

- `WeaponData` holds every attack number: damage, size, lifetime, distance,
  forward speed, cooldown, windup, recovery, look, and a flag for ranged attacks
  that break on walls. It also has its own attack strategies.
- Each `WeaponComponent` holds one `WeaponData` and its own cooldown. The player has
  one, chosen in the hub; a boss can have several. Off-hand weapons are out of scope for now and may never be built.
- Character stats no longer hold attack numbers. Item and ring bonuses to attack
  become attack strategies that apply to every weapon.
- There is one attack scene, sized from the weapon's `attack_size`. A new weapon
  is one `.tres` file.

---

## 7. Where each number lives

| Number | Home | Changed by |
| --- | --- | --- |
| Max health, move speed, other character stats | `stats.base` (the `.tres`), rebuilt into `stats.total` | Stat strategies from rings and run items |
| Current health | `HealthComponent` after chunk C2 | Damage and healing |
| Ring levels | `RingComponent`, saved on `PlayerStats` | Buying a ring in the hub |
| Cash | Saved with the rings | Kills during a run, spent in the hub |
| Damage, size, lifetime, forward speed, swing sprite, tint | The `Attack`, filled from the weapon when it spawns | Attack strategies, `on_spawn` |
| Damage one target takes | Worked out per hit | Attack strategies, `modify_hit_damage` |
| Cooldown, spawn distance | `WeaponData` from chunk W1, per weapon | Attack strategies |
| Windup, recovery | `CharacterStats` (since C1, was `EnemyStats`); `WeaponData` from W1 | A different weapon per enemy or attack |
| Strike frame | `EnemyAnimation` on the enemy scene | Set by hand per enemy |

---

## 8. Decisions

| Decision | Choice | Instead of |
| --- | --- | --- |
| How items carry behaviour | A list of strategies on the item | One script per item, or fixed bonus fields |
| Kinds of strategy | Stat strategies and attack strategies (spawn and hit hooks) | One effect class with every hook, or a separate hit strategy class |
| Where a character keeps strategies | A `StatsComponent` (from C1, replacing `StrategyComponent`), reached through the thin `Character` base class | Arrays on the stats resource |
| How strategies are removed | Each is tagged with its source; removing the source removes them; a group clears a whole run | Rebuilding everything from the inventory |
| How the weapon gets them | Pulls from the component on every attack and copies them onto the attack | The owner pushing a list into the weapon |
| When hit strategies run | In `Attack.on_hit`: `modify_hit_damage`, then `take_damage` | Inside `HealthComponent` |
| Order | Add order: rings and weapon, then run items by pickup; multipliers allowed | A fixed order per kind of strategy |
| Enemy strategies | Set per enemy by the spawner | Set per enemy scene |
| Existing bonuses | Converted to `StatBonusStrategy` | Kept next to strategies |
| Identical items | Always separate entries, never merged | Stacks with a quantity |
| Ring repeats | A level per ring id; each level adds the effect once more | One inventory entry per purchase |
| Hats | Any number stack in the head slot, as separate entries | One hat |
| Other body slots | One item; a new one destroys the old | Swapping back to the bag |
| Picking up | Press interact | Walking over it |
| Weapons | Chosen in the hub, `WeaponData` not an item; one `WeaponComponent` for the player (off-hand weapons out of scope for now and may never be built) | An item in the hand slot |

### Still open

- ~~The Hand slot~~: decided 2026-11-18 in the [character plan](character-plan.md#the-hand-slot-and-the-hand-items):
  a held weapon replaces the innate attack; weapons are sold in the hub, not found.
- **Quitting mid-run.** Whether run items and depth are saved so the run resumes,
  or lost like a death.
- **All rings or a choice.** Up to five rings are worn at once, one per slot; a
  per-run choice limited by finger count is decided after playtesting.
- ~~**Hat browser.**~~ Built: the head card steps through the worn hats.
- **Chests.** The bag and inventory screen become the chest inventory later.
- **After the hit.** Life steal needs the damage actually dealt, and knockback or
  burn want the target after the hit. `on_hit` has no step for that yet.
- **Order after loading.** Only matters if run items are saved mid-run.
- **Unused stats.** Defence, i-frames and life steal need a combat step before
  they mean anything; crit chance is used and crit multiplier only reaches the
  Broken Sword. Removing the unused ones is cleaner than showing them.

---

## Steps

Each step is small enough to review on its own and leaves the game playable.
Chunks C1 to C4 of the [character plan](character-plan.md#order) come before step
3; that page has the full order.

| # | Step | State |
| --- | --- | --- |
| 1 | Enemy timing in `EnemyStats`, strike frame on `EnemyAnimation`, tint on the weapon | Done |
| 2 | `Strategy`, `StatStrategy`, `StatBonusStrategy` and `StrategyComponent` with sources and groups. Component on the player; every `bonus_*` converted; equip and unequip add and remove sources; health clamped; `ItemEffect` deleted | Done |
| 3 | Run equipment rules: stacking and merging removed, hats stack in the head slot, equipping destroys the old item, pickup by interact, `clear_group(StatsComponent.Group.RUN)` when a run ends | Partially built: hats stack, pickups are interact-based and `clear_run_items()` drops run gear on death. Stacking still exists for unrolled items, and a replaced item currently drops as a pickup instead of being destroyed |
| 4 | Rings: designed in [Rings](rings.md), chunks R1–R3 | Built (R2/R3); all five rings work |
| 5 | `AttackStrategy`: weapon pulls `on_spawn` from the component; `Attack.on_hit` with `modify_hit_damage` then `take_damage` | Done in chunk W1. First real one: the Can's `AttackTrailStrategy` (crackle trail), 2026-11-18 |
| 6 | The spawner gives each enemy its strategies, through `enemy.stats` (no scene change after C1) | Partially built: `BaseRoom` adds floor scaling and big-boss strategies per enemy. Enemy loadouts exist; the full run-flow spawner is still open |
| 7 | Weapons chosen in the hub: `Weapon` reads `WeaponData`, attack size from the weapon, attack bonus moves to an attack strategy | Built: `Weapon` reads `WeaponData` (W1), and the hub weapon rack unlocks, takes and saves weapons (W2). The attack bonus and `attack_size` stay stats as modifiers. Off-hand weapons are out of scope for now and may never be built |
| 8 | ~~Remove unused stats, move current health into `HealthComponent`~~ | Dropped: current health moves in chunk C2; unused stats stay an open point |

### Working alongside this

- Give new items their bonuses with one or more `StatBonusStrategy` entries in
  `strategies`.
- Do not build on stacking, `quantity` or `is_stackable`. Step 3 removes them.
- Do not add rings as `EquipmentData`; they get their own `RingData`, see [Rings](rings.md).
- A new weapon is a `<name>_weapon` `WeaponData` plus a `<name>_item` `WeaponItemData` (main hand), sold in the hub.
- Held items that are not weapons are `EquipmentData` for the `OFF_HAND` slot, found as treasure.
- Keep new per-weapon attack numbers out of the `Weapon` component; they belong in
  `WeaponData` (W1 is built).
