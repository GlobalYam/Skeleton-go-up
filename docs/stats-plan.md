# Stats, items and weapons: the plan

Items change numbers only through strategies. A strategy is a small resource that
changes one thing, in the style of Bitlytic's
[Strategy-GDScript](https://github.com/Bitlytic/Strategy-GDScript). Every
character keeps the strategies that apply to it in a `StrategyHolder` component,
tagged with where each one came from, and its weapon reads them when it attacks.

The things that carry strategies come in three kinds with different lifetimes:
rings that last between runs, run items that are lost on death, and weapons chosen
in the hub.

This is a plan, not a description of working code. Agreed 2026-10-21 on branch
`StrategySystem`. For what the code does today, read
[Save and stats](save-and-stats.md), [Combat](combat.md) and
[Inventory](inventory.md).

---

## Current state

| Piece | State | Consequence |
| --- | --- | --- |
| `EquipmentData.bonus_*` | Read by `PlayerStats.update_equipment_bonuses()` | The only working item path; three of the ten stats do anything |
| `ItemData.effects` / `ItemEffect` | Declared, never called, no resource sets them | Replaced by strategies in this plan |
| `WeaponData` | Declared, no `.tres` uses it, `Weapon` ignores it | Every weapon swings the same; only damage changes |
| `Weapon` component | Owns scene, distance, speed, cooldown and tint; damage from `source.stats.total_attack` | The place attack strategies are applied |
| `Attack._on_body_entered` | Calls `HealthComponent.take_damage(damage)` | The place hit strategies are applied |
| Stacking | Identical stackable items merge into one `InventoryItem` with a `quantity` | Against the design: identical items never merge. Removed |
| Rings | Ordinary `EquipmentData` in the two ring slots, stackable to 9999 | Become hub purchases with levels, outside the inventory |
| Pickups | Walking over an item takes it and equips it if the slot is free | Becomes interact to take, and equipping replaces |
| Enemy stats | Duplicated per enemy in `Enemy._ready()` | Stat strategies on one bat do not leak to the others |

The live damage path today:

```text
PlayerStats.total_attack
    -> Weapon.attack() sets Attack.damage
    -> Attack hits a body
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

Every item is always its own `InventoryItem`, in the bag, in a slot and in the hat
stack. Two identical hats are two entries. `InventoryItem.quantity`,
`ItemData.is_stackable` / `max_stack_size`, the merging in `InventoryManager` and
the multiplying by stack size in `PlayerStats` are removed.

The only count in the system is a ring's level, and a ring is not an inventory
item: the level is how many times the ring has been bought.

### Rings

- `RingCollection` holds the rings the player owns as ring id → level, and is
  saved together with cash. It lives outside `InventoryManager`.
- For now every owned ring is active. Whether the player picks some rings per run,
  limited by finger count, is decided after playtesting. Only identical rings
  stack on one finger, so a finger limit would limit the number of unique rings.
- Ring effects are stat strategies only.

### Run items

- The head slot holds a list of hats. A new hat goes on top; none is ever taken off
  during a run.
- Every other body slot holds one item. Equipping into a full slot destroys the
  old item. It does not go to the bag and cannot be equipped again.
- Items are only unequipped by being replaced.
- A pickup is taken by pressing interact, so an unwanted item can be left lying.
- When the run ends, by death or restart, every run item is removed.
- The bag and the inventory screen stay as they are for now and are repurposed
  for chests later. The player will need a way to look through the hats one by
  one; that is a UI change for later.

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
chain effect sets a counter at spawn and spends it on hits, and an element hat
tints the swing and burns on hit. Keeping them together keeps one idea in one
script and one `.tres`.

### Rules for every strategy

- **No state on the strategy.** One `.tres` is shared by every item, ring and enemy
  that uses it. Anything that changes during an attack (pierce left, bodies chained
  to) lives on the `Attack`, as Bitlytic keeps `current_pierce_count` on the bullet.
- **An unusual item is one new script plus one `.tres`.** More hooks are added to
  `AttackStrategy` when the first item needs them.

---

## 3. The strategy holder

`StrategyHolder` is a component node on every character that has stats: the player
and every enemy. It is found the way `HealthComponent` is:
`StrategyHolder.find_on(character)`, which returns null when the character has none,
in which case nothing is applied.

```gdscript
class_name StrategyHolder
extends Node

signal changed

## Adds strategies from one source, after everything already held
func add_source(source: Variant, strategies: Array[Strategy], group: StringName) -> void
## Removes every strategy that came from this source
func remove_source(source: Variant) -> void
## Removes every source in a group, such as every run item when a run ends
func clear_group(group: StringName) -> void
func get_stat_strategies() -> Array[StatStrategy]
func get_attack_strategies() -> Array[AttackStrategy]
## Sets every bonus_* on stats to zero, then runs each stat strategy in order
func rebuild_stats(stats: Resource) -> void
```

### Sources

Every strategy is stored with the source it came from, so removing a source
removes exactly its strategies from every array.

| Source | Key | Group | Strategies added |
| --- | --- | --- | --- |
| A ring | The ring's id | `meta` | The ring's strategies, once per level |
| A hat or body item | Its `InventoryItem` | `run` | The item's strategies, once |
| The weapon | Its `WeaponData` | `meta` | The weapon's strategies, if it has any |
| An enemy's buffs | The spawner | `run` | Whatever the spawner gives that enemy |

- A run item's key is the `InventoryItem`, never the `ItemData`: two identical hats
  share one `ItemData` but are two entries.
- A ring needs no instance: rings are unique, so the id is enough. Raising a ring's
  level removes its source and adds it again with one more copy.
- Any other system can be a source too, such as a challenge room's curse or a
  timed buff.

### Order

Strategies apply in the order their sources were added. Rings and the weapon are
added before a run starts, so they come first; run items follow in the order they
were picked up. Multipliers are allowed; an item that multiplies gives a different
result depending on when it was picked up. Ring strategies only add, so their
order does not matter.

### The player

1. `InventoryManager` signals which item was equipped and which was destroyed.
2. The player calls `add_source(item, item.data.strategies, &"run")` and
   `remove_source(old_item)`.
3. `RingCollection` does the same for rings, in the `meta` group.
4. When a run ends, `clear_group(&"run")`.
5. The holder emits `changed`, and the player calls `rebuild_stats(stats)`.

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

## 4. Attacks

### On spawn, in the `Weapon` component

The weapon pulls the strategies from its owner on every attack, as Bitlytic's
weapon reads `player.upgrades`:

1. Spawn the `Attack` and fill in the weapon's own values (damage, tint, velocity).
2. Copy the holder's attack strategies onto `attack.strategies`.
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

- `ItemData.strategies: Array[Strategy]` replaces `effects`. One list in the
  inspector; the holder sorts it into stat and attack strategies.
- Every `bonus_*` on `EquipmentData` becomes a `StatBonusStrategy` in that list,
  and the fields are deleted. `bonus_attack` becomes a stat strategy on `attack`
  for now and moves to an attack strategy once weapons own their damage.
- The tooltip reads the stat strategies (`stat` and `amount`) instead of
  `get_effective_stats()`.
- `ItemEffect` is deleted.
- Rings get their own resource, `RingData`, with an id, name, icon, price and
  strategies. They are not `EquipmentData`.

---

## 6. Weapons

A weapon is chosen in the hub. `WeaponData` holds the values that describe how it
attacks.

- The `Weapon` component keeps no numbers of its own. It holds one `WeaponData`
  and reads from it when it spawns an attack; attack strategies then change the
  result.
- The player's `WeaponData` is the one chosen in the hub, with a bare-hands default.
  An enemy's is set in its scene.
- There is one attack scene, sized from the weapon's `attack_size`. A new weapon
  is one `.tres` file.

---

## 7. Where each number lives

| Number | Home | Changed by |
| --- | --- | --- |
| Max health, move speed, other character stats | The stats resource: `base_*` in the `.tres`, `bonus_*` rebuilt | Stat strategies from rings and run items |
| Current health | The stats resource, later `HealthComponent` | Damage and healing |
| Ring levels | `RingCollection`, saved | Buying a ring in the hub |
| Cash | Saved with the rings | Kills during a run, spent in the hub |
| Damage, size, lifetime, forward speed, swing sprite, tint | The `Attack`, filled from the weapon when it spawns | Attack strategies, `on_spawn` |
| Damage one target takes | Worked out per hit | Attack strategies, `modify_hit_damage` |
| Cooldown, spawn distance | The weapon (`WeaponData` after the weapon step) | Nothing yet |
| Windup, recovery | `EnemyStats` | A different stats resource per enemy variant |
| Strike frame | `EnemyAnimation` on the enemy scene | Set by hand per enemy |

---

## 8. Decisions

| Decision | Choice | Instead of |
| --- | --- | --- |
| How items carry behaviour | A list of strategies on the item | One script per item, or fixed bonus fields |
| Kinds of strategy | Stat strategies and attack strategies (spawn and hit hooks) | One effect class with every hook, or a separate hit strategy class |
| Where a character keeps strategies | A `StrategyHolder` component, later reached through a `Character` base class | Arrays on the stats resource |
| How strategies are removed | Each is tagged with its source; removing the source removes them; a group clears a whole run | Rebuilding everything from the inventory |
| How the weapon gets them | Pulls from the holder on every attack and copies them onto the attack | The owner pushing a list into the weapon |
| When hit strategies run | In `Attack.on_hit`: `modify_hit_damage`, then `take_damage` | Inside `HealthComponent` |
| Order | Add order: rings and weapon, then run items by pickup; multipliers allowed | A fixed order per kind of strategy |
| Enemy strategies | Set per enemy by the spawner | Set per enemy scene |
| Existing bonuses | Converted to `StatBonusStrategy` | Kept next to strategies |
| Identical items | Always separate entries, never merged | Stacks with a quantity |
| Ring repeats | A level per ring id; each level adds the effect once more | One inventory entry per purchase |
| Hats | Any number stack in the head slot, as separate entries | One hat |
| Other body slots | One item; a new one destroys the old | Swapping back to the bag |
| Picking up | Press interact | Walking over it |
| Weapons | Chosen in the hub, `WeaponData` not an item | An item in the hand slot |

### Still open

- **The Hand slot** and the current Bottle, Can, Sword and Axe items. Decided in
  the weapon step.
- **Quitting mid-run.** Whether run items and depth are saved so the run resumes,
  or lost like a death.
- **All rings or a choice.** All owned rings are active for now; a per-run choice
  limited by finger count is decided after playtesting.
- **Hat browser.** The inventory screen needs a way to look through the hats one by
  one.
- **Chests.** The bag and inventory screen become the chest inventory later.
- **After the hit.** Life steal needs the damage actually dealt, and knockback or
  burn want the target after the hit. `on_hit` has no step for that yet.
- **Order after loading.** Only matters if run items are saved mid-run.
- **Unused stats.** Defence, crit, i-frames and life steal need a strategy or a
  combat step before they mean anything. Removing them is cleaner than showing them.
- **The `Character` base class.** Waiting on the team.

---

## Steps

Each step is small enough to review on its own and leaves the game playable.

| # | Step | State |
| --- | --- | --- |
| 1 | Enemy timing in `EnemyStats`, strike frame on `EnemyAnimation`, tint on the weapon | Done |
| 2 | `Strategy`, `StatStrategy`, `StatBonusStrategy` and `StrategyHolder` with sources and groups. Holder on the player; every `bonus_*` converted; equip and unequip add and remove sources; tooltip reads strategies; `ItemEffect` deleted | Not started |
| 3 | Run equipment rules: stacking and merging removed, hats stack in the head slot, equipping destroys the old item, pickup by interact, `clear_group(&"run")` when a run ends | Not started |
| 4 | Rings: `RingData`, `RingCollection` with levels, saved with cash; rings leave the inventory slots. The hub shop comes after | Not started |
| 5 | `AttackStrategy`: weapon pulls `on_spawn` from the holder; `Attack.on_hit` with `modify_hit_damage` then `take_damage` | Not started |
| 6 | Holder on enemy scenes; the spawner gives each enemy its strategies | Not started, needs the run flow spawner |
| 7 | Weapons chosen in the hub: `Weapon` reads `WeaponData`, attack size from the weapon, attack bonus moves to an attack strategy | Not started |
| 8 | Remove unused stats, move current health into `HealthComponent` | Not started |

### Working alongside this

- New items can keep using the `bonus_*` fields; step 2 converts them mechanically.
- Do not build on stacking, `quantity` or `is_stackable`. Step 3 removes them.
- Do not add rings as `EquipmentData`; step 4 gives them their own resource.
- Do not add Hand-slot content until the weapon step decides what the slot is.
- Do not assign `ItemData.effects`; it is deleted in step 2.
- Keep new per-weapon attack numbers out of the `Weapon` component; they belong in
  `WeaponData` once step 7 lands.
