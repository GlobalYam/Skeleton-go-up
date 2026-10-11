# Stats, items and weapons: the plan

Every number gets one home, and items change numbers only through effect hooks.
This is a plan, not a description of working code: on the `post-demo` branch
only the first row of [the steps](#steps) is done. Written 2026-10-11.

Two things up front:

1. **Attack damage leaves the character's stats.** Damage belongs to the weapon
   and is changed by item effects on each attack. A ring that adds damage never
   touches `PlayerStats`.
2. **Max health and move speed stay on the character.** They are not about
   attacks, so an effect changes them through a second hook. Both hooks live on
   the same effect class, so there is still one item system.

---

## 1. Where each number lives

| Number | Home | Changed by |
| --- | --- | --- |
| Max health, move speed | The character's stats resource holds the base value; the character holds the live value | Item effects, through `modify_stats` |
| Current health | `HealthComponent` | Damage and healing |
| Damage, attack size, lifetime, forward speed, swing sprite, tint | The `Attack` itself, filled in from the weapon's `WeaponData` when it spawns | Item effects, through `modify_attack` |
| Cooldown, spawn distance | `WeaponData` | Nothing yet |
| Windup time, recovery time | `EnemyStats` | A different stats resource per enemy variant |
| Strike frame of the attack animation | The `EnemyAnimation` node in the enemy's scene | Set by hand per enemy |

The rule behind the table: **a number lives on the thing it describes.** A
character has health and speed. A weapon has reach and a cooldown. An attack has
damage and a size. Nothing stores a total; totals are rebuilt from the base
value and the equipped items.

What this removes from `PlayerStats`: `attack`, `attack_speed`, `attack_size`,
`crit_chance`, `crit_multi` and `life_steal`. Today those are declared, shown
and saved, and only `attack` is read, by the `Weapon` component. Each one comes back as a weapon value or an
effect when it is implemented. `defence` and `iframes` are character numbers and
stay, but are also unread today.

---

## 2. How an item changes a number

An item lists its effects. An effect is a small resource with hooks, and it
overrides only the hooks it needs. This is the strategy pattern from Bitlytic's
[Strategy-GDScript](https://github.com/Bitlytic/Strategy-GDScript), with two
hooks instead of one.

```gdscript
class_name ItemEffect
extends Resource

func modify_stats(_stats: Resource) -> void:
	pass

func modify_attack(_attack: Attack) -> void:
	pass
```

| Hook | Called | Use it for |
| --- | --- | --- |
| `modify_stats` | Whenever the character's stats are rebuilt, which is every inventory change | Max health, move speed |
| `modify_attack` | On every attack, right after the weapon fills in its values | Damage, size, tint, adding a particle trail |

Neither hook ever has to undo anything. Stats are rebuilt from base each time,
and each attack is a fresh object.

Two generic effects cover almost every item, with the numbers set in the
item's `.tres`:

```gdscript
class_name StatBonusEffect
extends ItemEffect

@export var stat: StringName
@export var amount: float

func modify_stats(stats: Resource) -> void:
	stats.set(stat, stats.get(stat) + amount)
```

```gdscript
class_name AttackDamageEffect
extends ItemEffect

@export var amount: float

func modify_attack(attack: Attack) -> void:
	attack.damage += amount
```

An unusual item is one new script plus one `.tres`, and everything it does is
readable in that script. More hooks, such as one for when an attack lands, are
added to `ItemEffect` when the first item needs them.

### Every item exists on its own

There are no stacks. Two health rings are two items, and each one is its own
entry in the arrays of effects its owner runs. An effect therefore never needs
to know how many of its item there are: the hook is simply called once per item.

The owner keeps one array of effects per hook. The arrays are rebuilt whenever
the inventory changes, by walking the equipped items in order and appending
each item's effects. The hooks then run through their array from first to last,
so the order of the items is the order their effects apply in.

The head slot will hold an array of items instead of a single one. Each item in
it adds its effects to the arrays in the order the items sit in the slot.

Stacking in today's code is a placeholder for this. `InventoryItem.quantity`,
`ItemData.is_stackable`, the merging in `InventoryManager`, and the multiplying
by stack size in `PlayerStats` all go away, and are marked as placeholders in
their comments.

---

## 3. Weapons are items

A weapon sits in the inventory like any other item. `WeaponData` extends
`EquipmentData`, so it has a slot, an icon and an effect list, and adds the
values that describe how it attacks.

- The `Weapon` component keeps no numbers of its own. It holds one `WeaponData`
  and reads from it when it spawns an attack.
- The player's `WeaponData` is whatever is in the weapon slot, with a bare-hands
  default when the slot is empty.
- An enemy's `WeaponData` is set in its scene.
- There is one attack scene. It sizes its hitbox and swing from the weapon's
  `attack_size`, so a spear is the same scene with a narrow, long size.

A new weapon is one `.tres` file.

---

## 4. Decisions

| Decision | Choice | Instead of |
| --- | --- | --- |
| Where damage comes from | The weapon, then item effects | A character attack stat |
| How items carry behaviour | A list of effects on the item | One script per item |
| How attacks differ in shape | One attack scene sized by data | One attack scene per weapon |
| Where enemy attack timing lives | `EnemyStats` | The state nodes |
| How several of one item work | Each item exists on its own and runs its own effects | Stacks with a quantity |
| What order effects apply in | The order of the items, slot by slot and within a slot | A fixed order per kind of effect |

Still open:

- **Adding and multiplying.** Effects apply in item order, so an item that
  multiplies gives a different result depending on where it sits. Simplest is
  add-only until an item needs a multiplier.
- **Which other slots hold arrays.** The head slot will. Whether the rest do the
  same is not decided.
- **Whether enemies carry items.** The hooks allow it; nothing needs it yet.

---

## Steps

Each step is small enough to review on its own and leaves the game playable.

| # | Step | State |
| --- | --- | --- |
| 1 | Enemy timing in `EnemyStats`, strike frame on `EnemyAnimation`, tint on the weapon | Done on `post-demo` |
| 2 | `Weapon` component reads a `WeaponData`. Player and bat each get one. Damage comes from it | Not started |
| 3 | `Attack` takes its size, lifetime and swing sprite from the weapon | Not started |
| 4 | `modify_stats`: stats are rebuilt by calling the hook on equipped items. Existing items are converted to `StatBonusEffect`, and the `bonus_*` fields on `EquipmentData` are deleted | Not started |
| 5 | `modify_attack`: the weapon calls the hook on every new attack. Attack rings become `AttackDamageEffect` | Not started |
| 6 | Equipping a weapon hands its data to the `Weapon` component | Not started |
| 7 | Stacking is removed. Each item is its own entry, and the head slot holds an array of items | Not started |
| 8 | Unused stats are removed, current health moves into `HealthComponent`, and the save file stores item ids instead of stats | Not started |

Steps 4 to 7 build on the inventory changes from `demo1`, which are on the branch.

### Starting point in code

Three pieces of step 2 and step 4 exist as declarations only. Nothing reads them yet:

| File | What is there |
| --- | --- |
| `Scripts/Resources/item_effect.gd` | `ItemEffect` with the two hooks |
| `Scripts/Resources/item_data.gd` | `effects: Array[ItemEffect]` on every item |
| `Scripts/Items/Weapons/weapon_data.gd` | The attack values a weapon defines |

### Working alongside this

- New items can keep using the `bonus_max_health` and `bonus_move_speed` fields.
  Step 4 converts them mechanically.
- Avoid building on stacks or `quantity`. Step 7 removes them.
- Avoid new code that reads `total_attack`, `total_attack_speed`,
  `total_attack_size`, `total_crit_chance`, `total_crit_multi` or
  `total_life_steal`. Those are the numbers that move.
- Avoid adding numbers to the `Weapon` component. Add them to `WeaponData`.
