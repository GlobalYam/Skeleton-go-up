# Stats, items and weapons: the plan

Items change numbers only through strategies. A strategy is a small resource that
changes one thing, in the style of Bitlytic's
[Strategy-GDScript](https://github.com/Bitlytic/Strategy-GDScript). Every
character keeps the strategies that apply to it in a `StrategyHolder` component,
tagged with where each one came from, and its weapon reads them when it attacks.

This is a plan, not a description of working code. Agreed 2026-10-21 on branch
`StrategySystem`, replacing the two-hook `ItemEffect` plan of 2026-10-11. For what
the code does today, read [Save and stats](save-and-stats.md),
[Combat](combat.md) and [Inventory](inventory.md).

---

## Current state

| Piece | State | Consequence |
| --- | --- | --- |
| `EquipmentData.bonus_*` | Read by `PlayerStats.update_equipment_bonuses()` | The only working item path; three of the ten stats do anything |
| `ItemData.effects` / `ItemEffect` | Declared, never called, no resource sets them | Replaced by strategies in this plan |
| `WeaponData` | Declared, no `.tres` uses it, `Weapon` ignores it | Every weapon swings the same; only damage changes |
| `Weapon` component | Owns scene, distance, speed, cooldown and tint; damage from `source.stats.total_attack` | The place attack strategies are applied |
| `Attack._on_body_entered` | Calls `HealthComponent.take_damage(damage)` | The place hit strategies are applied |
| Stacking | `quantity`, `is_stackable` and the stack merging work | Blocks tagging strategies by item, so it goes first |
| Enemy stats | Duplicated per enemy in `Enemy._ready()` | Stat strategies on one bat do not leak to the others |

The live damage path today:

```text
PlayerStats.total_attack
    -> Weapon.attack() sets Attack.damage
    -> Attack hits a body
    -> HealthComponent.take_damage()
```

---

## 1. Strategy types

There are two kinds of strategy. Both extend a shared `Strategy` base so an item
can list them in one array.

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

One generic strategy covers every current item bonus, with the stat and the amount
set in the `.tres`:

```gdscript
class_name StatBonusStrategy
extends StatStrategy

@export var stat: StringName
@export var amount: float

func apply(stats: Resource) -> void:
	stats.set("bonus_" + stat, stats.get("bonus_" + stat) + amount)
```

Stats are rebuilt from base whenever the holder changes: every `bonus_*` is set
to zero, then every stat strategy runs in order. Removing an item is therefore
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
chain effect sets a counter at spawn and spends it on hits, and an element ring
tints the swing and burns on hit. Keeping them together keeps one idea in one
script and one `.tres`.

### Rules for every strategy

- **No state on the strategy.** One `.tres` is shared by every item and enemy that
  uses it. Anything that changes during an attack (pierce left, bodies chained to)
  lives on the `Attack`, as Bitlytic keeps `current_pierce_count` on the bullet.
- **An unusual item is one new script plus one `.tres`.** More hooks are added to
  `AttackStrategy` when the first item needs them.

---

## 2. The strategy holder

`StrategyHolder` is a component node on every character that has stats: the player
and every enemy. It is found the way `HealthComponent` is:
`StrategyHolder.find_on(character)`, which returns null when the character has none,
in which case nothing is applied.

```gdscript
class_name StrategyHolder
extends Node

signal changed

## Adds strategies from one source, after everything already held
func add_source(source: Object, strategies: Array[Strategy]) -> void
## Removes every strategy that came from this source
func remove_source(source: Object) -> void
func get_stat_strategies() -> Array[StatStrategy]
func get_attack_strategies() -> Array[AttackStrategy]
## Sets every bonus_* on stats to zero, then runs each stat strategy in order
func rebuild_stats(stats: Resource) -> void
```

### Sources

Every strategy is stored with the source it came from, so removing a source
removes exactly its strategies from every array.

- **The source of an item's strategies is the `InventoryItem`**, never the
  `ItemData` or the strategy. Two health rings share one `ItemData` and one
  strategy `.tres`; only the `InventoryItem` is different per ring.
- Any other system can be a source too: the enemy spawner, a challenge room's
  curse, a timed buff. Each adds and removes its own strategies without touching
  the inventory.

### Order

Strategies apply in the order their sources were added, which for items is the
order they were equipped. Unequipping and equipping again moves an item to the
end. Multipliers are allowed; an item that multiplies gives a different result
depending on when it was equipped.

### The player

1. `InventoryManager` signals which item was equipped or unequipped.
2. The player calls `add_source(item, item.data.strategies)` or `remove_source(item)`.
3. The holder emits `changed`, and the player calls `rebuild_stats(stats)`.

This replaces `PlayerStats.update_equipment_bonuses()` and the `stats_changed`
path. The tooltip's stat compare does the same rebuild on its scratch copy.

### Enemies

Each enemy scene gets a `StrategyHolder`. The enemy spawner gives each enemy its
strategies individually, as the source, when it spawns it, for example more
damage at higher depth or a buff in challenge rooms. An enemy rebuilds its own
duplicated stats the same way the player does.

### Later: a shared character base class

The end goal is a `Character` base class for `Player` and `Enemy`, holding
`stats`, `weapon` and a typed reference to the holder. That needs team input
first. The holder stays a component either way; only `find_on` changes, to
`return character.strategies`, so no caller has to change.

---

## 3. Attacks

### On spawn, in the `Weapon` component

The weapon pulls the strategies from its owner on every attack, as Bitlytic's
weapon reads `player.upgrades`:

1. Spawn the `Attack` and fill in the weapon's own values (damage, tint, velocity).
2. Copy the holder's attack strategies onto `attack.strategies`.
3. Call `on_spawn(attack)` on each one.

The attack keeps its copy, so an item unequipped mid-swing does not change an
attack already in the air. Enemy attacks go through the same component, so
enemies get the same behaviour for free.

### On hit, in the `Attack`

`Attack._on_body_entered`, where health is changed today, calls the attack's
`on_hit(target)`. It has two steps:

1. **`modify_hit_damage`:** the damage starts at `attack.damage` and goes through
   each strategy's `modify_hit_damage` in order.
2. **`take_damage`:** the result is passed to the target's `HealthComponent`.

---

## 4. Items

- `ItemData.strategies: Array[Strategy]` replaces `effects`. One list in the
  inspector; the holder sorts it into stat and attack strategies.
- Every `bonus_*` on `EquipmentData` becomes a `StatBonusStrategy` in that list,
  and the fields are deleted. `bonus_attack` becomes a stat strategy on `attack`
  for now and moves to an attack strategy once weapons own their damage (step 8).
- The tooltip reads the stat strategies (`stat` and `amount`) instead of
  `get_effective_stats()`.
- `ItemEffect` is deleted.
- Saving does not change: strategies come from items, and the save stores item ids.

### Every item exists on its own

There are no stacks. Two health rings are two `InventoryItem`s and two sources.
`InventoryItem.quantity`, `ItemData.is_stackable` / `max_stack_size`, the merging in
`InventoryManager` and the multiplying by stack size in `PlayerStats` go away.
This comes first, because a stack would be one source for several items.

---

## 5. Weapons are items

Unchanged from the earlier plan. A weapon sits in the hand slot like any other
item. `WeaponData` extends `EquipmentData` and adds the values that describe how
it attacks.

- The `Weapon` component keeps no numbers of its own. It holds one `WeaponData`
  and reads from it when it spawns an attack; attack strategies then change the
  result.
- The player's `WeaponData` is whatever is in the hand slot, with a bare-hands
  default when it is empty. An enemy's is set in its scene.
- There is one attack scene, sized from the weapon's `attack_size`. A new weapon
  is one `.tres` file.

---

## 6. Where each number lives

| Number | Home | Changed by |
| --- | --- | --- |
| Max health, move speed, other character stats | The stats resource: `base_*` in the `.tres`, `bonus_*` rebuilt | Stat strategies |
| Current health | The stats resource, later `HealthComponent` | Damage and healing |
| Damage, size, lifetime, forward speed, swing sprite, tint | The `Attack`, filled from the weapon when it spawns | Attack strategies, `on_spawn` |
| Damage one target takes | Worked out per hit | Attack strategies, `modify_hit_damage` |
| Cooldown, spawn distance | The weapon (`WeaponData` after step 8) | Nothing yet |
| Windup, recovery | `EnemyStats` | A different stats resource per enemy variant |
| Strike frame | `EnemyAnimation` on the enemy scene | Set by hand per enemy |

---

## 7. Decisions

| Decision | Choice | Instead of |
| --- | --- | --- |
| How items carry behaviour | A list of strategies on the item | One script per item, or fixed bonus fields |
| Kinds of strategy | Stat strategies and attack strategies (spawn and hit hooks) | One effect class with every hook, or a separate hit strategy class |
| Where a character keeps strategies | A `StrategyHolder` component, later reached through a `Character` base class | Arrays on the stats resource |
| How strategies are removed | Each is tagged with its source (the `InventoryItem` for items); removing the source removes them | Rebuilding everything from the inventory, which cannot hold non-item sources |
| How the weapon gets them | Pulls from the holder on every attack and copies them onto the attack | The owner pushing a list into the weapon |
| When hit strategies run | In `Attack.on_hit`: `modify_hit_damage`, then `take_damage` | Inside `HealthComponent` |
| Order | Equip order (source add order); multipliers allowed | A fixed order per kind of strategy |
| Enemy strategies | Set per enemy by the spawner | Set per enemy scene |
| Existing bonuses | Converted to `StatBonusStrategy` | Kept next to strategies |
| How several of one item work | Each item exists on its own and is its own source | Stacks with a quantity |

### Still open

- **After the hit.** Life steal needs the damage actually dealt, and knockback or
  burn want the target after the hit. `on_hit` has no step for that yet.
- **Order after loading.** The save restores items slot by slot, so a loaded game
  applies strategies in slot order, not the original equip order.
- **Which slots hold several items.** The earlier plan had the head slot hold an
  array; the other slots are undecided.
- **Unused stats.** Defence, crit, i-frames and life steal need a strategy or a
  combat step before they mean anything. Removing them is cleaner than showing them.
- **The `Character` base class.** Waiting on the team.

---

## Steps

Each step is small enough to review on its own and leaves the game playable.

| # | Step | State |
| --- | --- | --- |
| 1 | Enemy timing in `EnemyStats`, strike frame on `EnemyAnimation`, tint on the weapon | Done |
| 2 | Remove stacking: each item is its own `InventoryItem` | Not started |
| 3 | `Strategy`, `StatStrategy`, `StatBonusStrategy` and `StrategyHolder`. Holder on the player; inventory adds and removes sources; stats rebuilt through it | Not started |
| 4 | Convert every `bonus_*` to `StatBonusStrategy`, delete the fields and `ItemEffect`, tooltip reads strategies | Not started |
| 5 | `AttackStrategy.on_spawn`: weapon pulls from the holder and copies onto the attack | Not started |
| 6 | `Attack.on_hit` with `modify_hit_damage` then `take_damage` | Not started |
| 7 | Holder on enemy scenes; the spawner gives each enemy its strategies | Not started, needs the run flow spawner |
| 8 | Weapons as items: `Weapon` reads `WeaponData`, attack size from the weapon, equipping hands the data over, attack bonus moves to an attack strategy | Not started |
| 9 | Remove unused stats, move current health into `HealthComponent` | Not started |

### Working alongside this

- New items can keep using the `bonus_*` fields; step 4 converts them mechanically.
- Avoid building on stacks or `quantity`. Step 2 removes them.
- Do not assign `ItemData.effects`; it is deleted in step 4.
- Keep new per-weapon attack numbers out of the `Weapon` component; they belong in
  `WeaponData` once step 8 lands.
