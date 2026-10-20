# Stats, items, and weapons: design target

> **Status: planned, not implemented.** This page describes the intended model for
> stats, item effects, and weapons. On branch `RoomGeneration` at `09a7711` only
> the type declarations and part of the enemy timing exist. The two item-effect
> hooks are never called, and `WeaponData` is never read. Nothing on this page
> should be mistaken for current gameplay behaviour.
>
> For what the code does today, read [Save and stats](save-and-stats.md),
> [Combat](combat.md), and [Inventory](inventory.md). The open gaps are tracked as
> [NP-014](known-problems.md#np-014-weapondata-is-unused),
> [NP-015](known-problems.md#np-015-only-three-player-stats-affect-gameplay), and
> [NP-043](known-problems.md#np-043-item-effects-are-declared-but-never-executed).

The target is one rule: **every number has one home, and items change numbers only
through effect hooks.** Max health and move speed belong to the character. Damage,
reach, and swing shape belong to the weapon and the attack it creates. An item
does not store a total; it contributes a change while equipped.

---

## Current state on this branch

| Piece | State at `09a7711` | Consequence |
| --- | --- | --- |
| `PlayerStats` | Ten base stats and ten `bonus_*` fields exist | Only max health, move speed, and attack are read by gameplay |
| `EquipmentData.bonus_*` | Read by `PlayerStats.update_equipment_bonuses()` | The live item path; it handles the three working stats |
| `ItemData.effects` | Declared as `Array[ItemEffect]` | No resource assigns effects and no code reads the array |
| `ItemEffect.modify_stats()` | Declared with an empty body | Never called |
| `ItemEffect.modify_attack()` | Declared with an empty body | Never called |
| `WeaponData` | Extends `EquipmentData` and declares weapon values | No `.tres` uses it and `Weapon` ignores it |
| `Weapon` component | Owns fixed scene, distance, speed, cooldown, and tint | Every weapon swings identically; only damage changes via `stats.total_attack` |
| Enemy attack timing | `EnemyStats.windup_time` / `recovery_time` are read by states and `EnemyAnimation` | Working, including per-scene `strike_frame` and `attack_tint` |
| Stacking | `InventoryItem.quantity`, `is_stackable`, and merge logic work | Saved as one ID per slot, so quantity is lost on load |

The live damage path is:

```text
PlayerStats.total_attack
    -> Weapon.attack() sets Attack.damage
    -> Attack hits a body
    -> HealthComponent.take_damage()
```

There is no defence, crit, life-steal, i-frame, attack-speed, or attack-size step in
that path. A number being visible in a tooltip does not mean it is used.

---

## Where each number should live

| Number | Intended home | Intended change path |
| --- | --- | --- |
| Max health, move speed | Character stats (base) plus live bonuses | `ItemEffect.modify_stats()` |
| Current health | `HealthComponent` (eventually) | Damage and healing |
| Damage | The weapon, then the spawned attack | `ItemEffect.modify_attack()` |
| Attack size, lifetime, forward speed, swing texture, tint | `WeaponData`, copied to the attack | Item effects may modify the attack after creation |
| Cooldown, spawn distance | `WeaponData` | No item hook planned yet |
| Windup, recovery | `EnemyStats` | A different stats resource per enemy variant |
| Strike frame | `EnemyAnimation` on the enemy scene | Set by hand per enemy |
| Defence, crit chance, crit multiplier, i-frames, life steal | Character stats if they remain | Effects, once a combat step reads them |

The rule behind the table: a number lives on the thing it describes. A character
has health and speed. A weapon has reach and a cooldown. An attack has damage and a
size. Totals are rebuilt from the base value and the equipped items; there is no
separate "final" field to keep in sync.

This model would remove `attack`, `attack_speed`, `attack_size`, `crit_chance`,
`crit_multi`, and `life_steal` from `PlayerStats` over time. `attack` becomes a
weapon value. `defence` and `iframes` stay on the character if those mechanics are
kept, but neither is read today.

---

## How an item should change a number

An item lists its effects. An effect is a small resource with two hooks and
overrides only the hooks it needs. The declarations already exist in
`Scripts/Resources/item_effect.gd`:

```gdscript
class_name ItemEffect
extends Resource

func modify_stats(_stats: Resource) -> void:
	pass

func modify_attack(_attack: Attack) -> void:
	pass
```

| Hook | When it should run | Intended use |
| --- | --- | --- |
| `modify_stats` | Whenever stats are rebuilt, which is every inventory change | Max health, move speed, future character stats |
| `modify_attack` | On every new attack, after the weapon fills in its own values | Damage, size, tint, trails, on-hit setup |

Neither hook should have to undo anything. Stats are rebuilt from base each time,
and every attack is a fresh object. That keeps the order of equipping from
leaving stale bonuses behind.

Two generic effects would cover most items:

- a stat bonus effect with an exported stat key and amount;
- an attack-damage effect with an exported amount.

An unusual item would be one new effect script plus one `.tres`. More hooks, such
as a hook for when an attack lands, should be added only when the first item needs
them.

### Order and stacking

The intended model removes stacks. Two health rings are two items, and each runs
its own effects. The owner keeps an effect array per hook, rebuilt from the
equipped items in slot order; hooks run from first to last.

Today's stacking is explicitly a placeholder in the source comments:

- `InventoryItem.quantity`;
- `ItemData.is_stackable` / `max_stack_size`;
- merging in `InventoryManager._add_to_existing_stack()`;
- multiplying bonuses by `stack.quantity` in `PlayerStats.update_equipment_bonuses()`.

All of it should go away together. Until then, quantity works in memory but is
lost by the save format; see
[NP-017](known-problems.md#np-017-save-omits-volatile-state-and-stack-data).

---

## Weapons as items

The intended model makes a weapon an ordinary item with attack data:

- `WeaponData` extends `EquipmentData`, so it has a slot, icon, description, and
  effect list.
- The `Weapon` component holds one `WeaponData` and reads it when spawning an
  attack. It keeps no attack numbers of its own.
- The player's weapon is whatever occupies the hand slot, with a bare-hands
  default when the slot is empty.
- An enemy's weapon is set in its scene.
- One attack scene is sized by the weapon's `attack_size`; a spear is the same
  scene with a narrow, long shape rather than a separate scene.

A new weapon would then be one `.tres` file. On this branch it is not: equipping
the Sword or Axe only changes `total_attack`, while the fixed `Weapon` component
supplies the same scene, reach, cooldown, and swing for both. That is
[NP-014](known-problems.md#np-014-weapondata-is-unused).

---

## Migration outline

Each step should leave the game playable. The "state" column is relative to this
branch, not to another branch.

| # | Step | State |
| --- | --- | --- |
| 1 | Enemy timing in `EnemyStats`, strike frame in `EnemyAnimation`, attack tint on the enemy scene | **Done** |
| 2 | `Weapon` reads a `WeaponData`; player and bat each get one; damage comes from it | Not started |
| 3 | `Attack` takes size, lifetime, and swing sprite from the weapon | Not started |
| 4 | Call `modify_stats` while rebuilding stats; convert items to stat-bonus effects and remove `EquipmentData.bonus_*` | Not started |
| 5 | Call `modify_attack` on every new attack; convert attack rings to damage effects | Not started |
| 6 | Equipping a weapon hands its data to the `Weapon` component | Not started |
| 7 | Remove stacking; each item is its own entry; the head slot may hold several items | Not started |
| 8 | Remove unused stats, move current health into `HealthComponent`, and save item IDs instead of stat totals | Not started |

Steps 4–7 depend on the inventory changes already present on this branch. They are
not partially implemented just because the fields exist.

### Working alongside this plan

Until the steps above land:

- New items should use `bonus_max_health`, `bonus_move_speed`, and `bonus_attack`.
  Other `bonus_*` fields will display but do nothing.
- Do not build content that depends on `effects`; they are not executed.
- Do not create `WeaponData` resources expecting different reach or cooldowns.
- Avoid building on stack quantities for progression; saves drop them.
- Keep new attack numbers out of the `Weapon` component if they are meant to be
  per-weapon; they belong in `WeaponData` once step 2 lands.

---

## Open design questions

- **Add versus multiply:** effects apply in item order. An item that multiplies
  gives a different result depending on slot order. Add-only is the simplest
  first version.
- **Which slots hold arrays:** the head slot is the obvious candidate for several
  items. The other slots are undecided.
- **Whether enemies carry items:** the hooks would allow it, but no enemy needs it
  yet.
- **What happens to unused stats:** defence, crit, and life steal need combat
  steps before they can mean anything. Removing them is cleaner than displaying
  them.
- **Save shape:** once effects replace static bonuses, the save should store item
  IDs and let the registry rebuild the stats. That is the long-term fix for
  [NP-017](known-problems.md#np-017-save-omits-volatile-state-and-stack-data).

For the editor workflow that works today, see
[Adding an item](guides/adding-items.md). For the current stat and save layout,
see [Save and stats](save-and-stats.md).

*China #1*
