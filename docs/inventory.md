# Inventory and items

The inventory is an implemented equipment-and-bag system with per-instance
random stat rolls on new chest and pickup items. It supports six equipment
slots, a 16-slot bag, stat strategies, tooltips, left-click equip/unequip,
right-click dropping from the bag, and save restoration by item ID plus rolled
values.

This page covers the current item model, per-instance rolls, the manager,
pickups, obtainability, the registry, and the item catalogue. The screen layout
and input details are in [UI](ui.md). The longer-term design is in the
[stats plan](stats-plan.md).

> **Current state of random stats**
>
> - `StatRollRange`, `InventoryItem.rolled_stats`, `ItemFactory`, and save
>   version 8 are implemented.
> - Treasure chests, room pickups and hand-placed pickups roll when they are
>   created. The hub's reward chest uses the treasure room's tag pool.
> - The hub wares shop **does not roll yet**; it still creates plain
>   `InventoryItem.new()` offers, including for the weapons it lists.
> - 44 of the 55 item resources declare `stat_rolls`. The Chestplate (15–25) and
>   Leather Armor (1–5) are live examples.
> - Loot tags and weighted pools are implemented: `ItemRegistery.get_pool()`
>   builds tag lists and `pick_weighted()` chooses from them. The treasure room
>   uses `loot_tags = [&"treasure"]`, so explicit `loot_table` lists are no
>   longer required.

---

## Item resource types

### `ItemData`

`Scripts/Resources/item_data.gd`, extends `Resource`.

| Field | Type | Purpose |
| --- | --- | --- |
| `id` | `String` | Unique, permanent save key |
| `item_name` | `String` | Display name |
| `description` | `String` (multiline) | Vanity/flavor text; BBCode where the UI enables it |
| `effects` | `String` (multiline) | What the item does, shown separately from the vanity text |
| `model` | `PackedScene` | 3D model used by `ItemPickup` |
| `icon` | `Texture2D` | Inventory and tooltip icon |
| `is_stackable` | `bool` | Allows merging identical items. Do not use on rolled items |
| `max_stack_size` | `int` | Maximum quantity per stack |
| `strategies` | `Array[Strategy]` | What the item does while worn |
| `loot_tags` | `Array[StringName]` | Automatic-pool tags (`treasure`, `armor`, `head`, ...) |
| `loot_weight` | `float` | Relative chance in a weighted pool; `0` removes it |
| `enemy_allowed` | `bool` | Whether a wild-card enemy may wear or hold it (off for the Spear, Staff and Halberd: too long for a lil guy) |
| `stat_rolls` | `Array[StatRollRange]` | Per-instance stat ranges |
| `quality_names` | `Array[String]` | Optional quality labels, worst to best |

`get_loot_warnings()` returns authoring problems: empty ID, negative weight,
null/duplicate/unknown stat ranges, and non-positive steps. `ItemRegistery`
calls it for every item it loads and prints the warnings at startup.

### `EquipmentData`

`Scripts/Resources/equipment_data.gd`, extends `ItemData`.

| Field | Type | Purpose |
| --- | --- | --- |
| `equipment_slot_type` | `EquipmentSlot.Type` | Hand, Head, Chest, Legs, Shoes, Off-hand, Ring 1, Ring 2, or NONE |
| `visual_profile` | `EquipmentVisualProfile` | Optional held-item placement and visual scene override |

Item bonuses are one or more `StatBonusStrategy` entries in `strategies`,
embedded in the item's `.tres`. Each lists every stat, 0 for the ones it leaves
alone; some items use two strategies for separate bonuses.

`EquipmentData.get_effective_stats()` sums the authored stat strategies, but the
live UI does not call it. **Tooltips, reward cards and the equipment panel use
`InventoryItem.get_effective_stats()`**, which includes the per-instance rolls.

### `WeaponData` and `WeaponItemData`

`WeaponData` (`Scripts/Items/Weapons/weapon_data.gd`) is the attack definition
read by the `Weapon` component. It is not an inventory item.

Main-hand items are `WeaponItemData` (`Scripts/Resources/weapon_item_data.gd`),
which extends `EquipmentData` and adds `weapon: WeaponData`. The Sword, Mace,
Dagger, Halberd, Ghetto Bludgeon, Spear, Staff and Broken Sword use it. Other held items, such
as the Bottle and Can, are plain `EquipmentData` in `OFF_HAND`.

The Broken Sword is the fixed-damage exception: its `strength_scaling` is 0 and
its `FixedDamageStrategy` replaces every hit with 1 damage, multiplied by the
wielder's `crit_multi` on a crit (1.5 by default), so neither `attack` nor
`strength` changes it.

### Weapon rack (hub)

Weapons are got at the hub's **weapon rack**, behind the training dummy next to
the weapons on the wall (`Scenes/Characters/NPC/weapon_rack.tscn`,
`WeaponRack`, an invisible interact area; the wall weapons are its look).
Interacting opens `WeaponRackPanel` (`Scenes/UI/weapon_rack_panel.tscn`, the chest's
card layout with its own script) through `GameUI.show_weapon_rack()`. The panel
shows three `RewardCard`s per page, like a chest, with `<`/`>` buttons (and the
inventory's shoulder/bracket actions) paging through the rack. Each card shows the
weapon and an action line: **EQUIPPED**, **EQUIP**, or **UNLOCK: N CASH**. The
rack's cards use a dark card style with light text, unlike the light chest cards, and
light up when hovered or focused like the chest's. Condition names in a card's effects
("Bleed", "Curse") show their definitions on hover. The panel's frame, header and the
status line under it ("Not enough cash.", "Took the Sword.") match the wares and ring
shops. A **Put away** button below the cards empties the main hand.

- The weapons and their unlock prices are a `ShopStock`,
  `Resources/Shop/hub_weapon_rack.tres`: Sword, Mace, Dagger, Halberd, Ghetto
  Bludgeon, Spear and Staff (25 cash each), plus the Broken Sword (10 cash) and the Training sword
  (5 cash). These are base prices: each weapon unlocked doubles the next price
  (`WeaponRack.price_growth`, see dialogue.md). The Training sword's entry has `fixed_price` on: it
  always costs 5 and unlocking it doesn't raise the others. Stock counts are not
  used. A new weapon is one more entry.
- A locked weapon shows **UNLOCK: N CASH** (red when the player can't afford it).
  Pressing it spends the cash, unlocks it for good and holds it. An unlocked weapon
  shows **EQUIP** (free) or **EQUIPPED** (green).
- **Put away** empties the main hand, back to the bare-handed attack.
- Taking a weapon holds a fresh copy **with no stat roll**
  (`Player.take_weapon()`). The weapon held before is not moved to the backpack:
  unlocked weapons stay on the rack.
- Unlocks are saved in `PlayerStats.unlocked_weapon_ids` (item ids), like ring
  levels. Older saves load with none; a weapon already held then counts as
  unlocked. Player functions: `is_weapon_unlocked`, `unlock_weapon`,
  `get_held_weapon_id`, `take_weapon`, `put_away_weapon`.
- The debug-only wares shop lists every registered item, including the weapons
  and the Broken Sword. It still sells unrolled copies (see [Hub shop](#hub-shop)).
  Buying a weapon there does not unlock it on the rack straight away, but a bought
  weapon still held at the next load counts as unlocked.

### `StatRollRange`

`Scripts/Resources/stat_roll_range.gd`, extends `Resource`.

| Field | Purpose |
| --- | --- |
| `stat` | Stat name from `CharacterStats.stat_names()` |
| `min_value`, `max_value` | Inclusive range; order is normalized |
| `step` | `1` for whole numbers, `0.5` for half steps; clamped above 0 |
| `distribution` | Optional `Curve` sampled 0–1 to bias the roll; null is uniform |

`roll(rng)` returns a stepped value in the range. `describe()` returns text such
as `Max Health 1..10` for the tooltip.

### Slot rules

An item's `equipment_slot_type` decides its slot. `_is_valid_slot_for_item()`
allows only that slot (either ring slot for rings), and the main hand only for a
`WeaponItemData`. Equipping and loading a save use it; a save that puts an item
in the wrong slot loads without it and logs a warning. Pickup resolves the item's
own slot (or a preferred one) and then equips it, so the current catalogue has no
non-weapon `HAND` item that could bypass the weapon check there.

Ring items are obsolete; rings are `RingData` bought in the hub and kept in
`RingComponent`. The `RING_1`/`RING_2` enum entries still exist, but
`InventoryManager.equipment` has no ring keys and `acquire_item()` rejects ring
items with "Rings are handled by the ring shop."

### Strategies

`Scripts/Strategies/`. `Strategy` is the shared base, with `on_added` and
`on_removed` hooks. `StatStrategy` adds `apply(sheet)`, called on the holder's
total sheet every time it is rebuilt. `StatBonusStrategy` is the generic stat
strategy. `AttackStrategy` and `AttackTrailStrategy` change attacks; the current
`AttackStrategy` has `on_spawn`, `modify_crit_chance` and `modify_hit_damage`.
See [Stats roadmap](stats-plan.md).

---

## Per-instance random stats

### Model

- `ItemData.stat_rolls` declares **ranges** shared by every instance.
- `ItemFactory.create(data, rng)` creates one `InventoryItem` and rolls its
  `rolled_stats` and `roll_seed`.
- `InventoryItem.get_strategies()` duplicates the item's authored strategies and
  **replaces** the amount for each rolled stat. Stats without a range keep their
  authored amount.
- The shared `StatBonusStrategy` inside the `.tres` is never mutated.
- `InventoryItem.get_effective_stats()` reads the instance strategies, so the
  tooltip, comparison card, and equipment panel agree.
- Rolled items never stack: `can_stack_with()` returns false when either item
  has rolls.
- The roll happens once. Equipping, showing a tooltip, and loading a save do not
  reroll.

### Why the authored value stays

The Chestplate has `max_health = 15` in its base strategy, and its roll
range is 15–25. The authored value is the fallback for saves written before v8,
for shop copies and for any instance created without a roll. A rolled value
**replaces** it for that instance; it does not add to 15.

### Where rolls happen

| Source | Rolls? | Notes |
| --- | --- | --- |
| Treasure chest offer | Yes | `LootChest.setup()` calls `ItemFactory.create()` per offer |
| Pickup-mode room item | Yes | `BaseRoom` creates the instance before `ItemPickup._ready()` |
| Hand-placed pickup | Yes | `ItemPickup._ready()` calls `ItemFactory.create()` |
| Dropped and re-picked item | Preserved | `setup_from_inventory_item()` keeps the same instance |
| Hub shop preview/purchase | **No** | `ShopPanel` still uses `InventoryItem.new()` |
| Weapon rack take | **No** | `Player.take_weapon()` uses `InventoryItem.new(data)` |
| Save restore | Preserved, not rerolled | `InventoryManager._item_from_id()` applies `item_rolls` |

### Tooltip

`ItemTooltip._build_stats()` shows the rolled value through
`item.get_effective_stats()` as an ordinary stat line, such as `Max Health : +7`.
The `_build_roll_line()` helper still exists and can produce a
`Rolled: Max Health 7 (Max Health 1..10)` line, but its call is commented out,
so the tooltip does not show the range today. Reward cards and the weapon rack
show the item's written `effects` and `description`; their labels enable BBCode.

### Saving rolls

`PlayerStats.item_rolls` stores, per equipped slot:

```text
"CHEST": { "stats": { "max_health": 7.0 }, "seed": 123456789 }
```

`Player.populate_save_data()` writes `inventory_manager.export_equipped_rolls()`;
`Player.load_from_save_data()` restores through
`InventoryManager.restore_from_save()`. The bag is not saved, so a rolled item
in the bag loses its roll on reload.

See [Save and stats](save-and-stats.md#item-ids-and-rolls) for the save details.

---

## `InventoryItem`

`Scripts/Items/inventory_item.gd`, a runtime `RefCounted` wrapper.

| Field | Purpose |
| --- | --- |
| `data` | The `ItemData` resource |
| `quantity` | Stack size; rolled items are forced to 1 |
| `rolled_stats` | Per-instance stat values, `StringName` → `float` |
| `roll_seed` | Seed used for the roll, for debugging |
| `bonus_stats` | Legacy affix bonuses; still tooltip-only |
| `affixes` | Affix labels; block stacking when non-empty |
| `cooldown_until_ms` | Runtime cooldown timestamp |
| `_instance_strategies` | Cache of duplicated strategies with rolls applied |

| Method | Behaviour |
| --- | --- |
| `get_strategies()` | Shared `data.strategies` when there are no rolls; otherwise cached per-instance copies |
| `get_effective_stats()` | Sums the instance `StatBonusStrategy` amounts plus legacy `bonus_stats` |
| `can_stack_with(other)` | Same `data`, empty affixes, and **both items unrolled** |
| `get_roll_data()` | Save dictionary (`stats`, `seed`) or `{}` |
| `apply_roll_data(saved)` | Restores rolled values and clears the strategy cache |
| `clear_roll_cache()` | Rebuilds the instance strategies after a reroll |

`InventoryItem.get_slot_type()` returns `NONE` for non-equipment data.
`is_equippable()` is true when the slot is not `NONE`.

---

## `ItemFactory`

`Scripts/Items/item_factory.gd`, a static helper.

| Function | Purpose |
| --- | --- |
| `create(data, rng = null)` | Creates one `InventoryItem`; rolls stats if `data.stat_rolls` is non-empty; forces quantity 1 for rolled items |
| `roll_stats(ranges, rng)` | Rolls a dictionary of stat values |
| `make_rng(seed = -1)` | Creates a `RandomNumberGenerator`; `-1` randomizes |
| `reroll(item, seed = -1)` | Debug/reroll support; replaces the roll and clears the instance strategy cache. A worn item needs a stats rebuild to show it |
| `get_ranges_for(data)` | Returns `data.stat_rolls` (no per-slot profile fallback yet) |
| `pick_room_items(room, count, rng = null)` | Resolves a room's explicit table or tag pool before rolling |

`pick_room_items()` is wired into `BaseRoom`. Both branches work: an explicit
`loot_table` is de-duplicated and shuffled, and a tag room asks
`ItemRegistery.get_pool()` for its pool and `pick_weighted()` for distinct
weighted picks. `loot_exclude_ids` is applied to both branches.

`create()` uses a per-item seed derived from the supplied RNG, so the same seed
reproduces the same values and different items from one RNG still differ.

For a tag pool, items for the player's empty slots are offered first. When no
item in the pool fits an empty slot (weapons left out, as there), one offer is
always a hat when the pool has one, since hats stack:
`_offer_a_hat_if_slots_full()` swaps the last offer for a weighted hat when none
was picked. Explicit `loot_table` rooms do not use this rule.

---

## Item catalogue

There are **80** item resources under `Resources/Items/`. All are
`EquipmentData` or `WeaponItemData`; rings are `RingData`. Every item is tagged
`treasure`; weapons also carry `weapon`, and armour carries `armor` plus its slot
tag. Forty-six declare `stat_rolls`; the other thirty-four use fixed authored values (the 21 added on
2026-12-10 from the item page all do).

| Slot | Items |
| --- | --- |
| Main hand | `430589` Broken Sword (fixed), `18` Dagger, `ghetto_bludgeon` Ghetto Bludgeon, `17` Halberd, `16` Mace, `spear` Spear, `staff` Staff, `15` Sword |
| Head | `29` Beige Bicycle helmet, `45` Blue Wizard hat, `25` Childhood Joy, `19` Crown (fixed), `36` Farmers hat (fixed), `20` Fedora (fixed), `3` Fez, `23` Fire Beanie, `37` Hard hat, `hard_hat_blue` Hard hat but blue, `28` Ladybug Bicycle helmet, `38` Newsboy hat, `39` Pirate hat, `knight_hat_purple` Purple Knight Helmet (fixed), `26` Red Bicycle helmet, `knight_hat_red` Red Knight Helmet (fixed), `40` Sailor hat, `41` Scythian hat, `21` Straw hat (fixed), `knight_hat_teal` Teal Knight Helmet (fixed), `24` Tophat, `345` Trapper hat, `22` Wizard hat, `27` Yellow Bicycle helmet, `knight_hat_yellow` Yellow Knight Helmet (fixed) |
| Chest | `32` Chainmail, `8` Chestplate, `34` Fancy Shirt, `31` Leather Armor, `33` Plain Shirt, `30` Stinky Shirt; added 2026-12-10, all fixed: `backpack_brown`, `backpack_blue`, `backpack_green`, `backpack_4` Backpacks (brown, blue, green, red), `jacket_brown`, `jacket_camo`, `sleeveless_brown`, `sleeveless_camo`, `bikini_top`, `high_vis_vest`, `impaling_blades`; added 2026-12-10, rolled stats plus one effect each (see the effects table): `hoodie_red`, `hoodie_brown`, `hoodie_gray_chest` Hoodies (red: max health 5–10, brown: attack speed 5–10 %, gray: crit chance 5–10 %), `sweatshirt` Sweatshirt (max health 3–6, move speed 0.5–1.5), `greater_camo_jacket` Greater camo jacket (crit chance 5–15 %, move speed 0.5–1.5; on hurt: "Invulnerable" for 1 s): a joke item, its model scene holds only sparkles on purpose, so it is invisible when worn (sparkles show on the ground and in chests) and its picture is blank |
| Legs | `9` Belt, `2` Cowboy Belt, `1` Duck floatie, `66` Hoodie, `35` Shorts, `10` Skirt, `grunge_pants` Grunge pants, `grunge_pants_blue` Grunge pants (blue), `utility_belt` Utility belt (fixed); added 2026-12-10, rolled stats plus one effect each (see the effects table): `tied_hoodie_red` (damage 5–10 %), `tied_hoodie_olive` (move speed 0.5–2), `tied_hoodie_brown` (max health 5–10), `tied_hoodie_tan` (attack speed 5–10 %) Tied hoodies |
| Shoes | `12` Boots (fixed), `123` Jester shoes, `555` Jordans, `212` Legwarmers, `2122` Legwarmers 2, `322` Pirate shoes, `3223` Sandals, `11` Shoes, `424` Slippers |
| Off-hand | `blade_dark_rites` Blade of Dark-Rites (fixed), `reverberation_blade` Reverberation-blade (fixed), `13` Bottle, `14` Can, `scarlet_tome` Small Scarlet Tome, `enchanted_tome` Enchanted Tome, `screwdriver` Screwdriver, `spiky_shield` Spiky shield, `dark_tome` Dark Tome, `luminous_tome` Luminous Tome, `wrench` Wrench, `love_potion` Love-potion (fixed). New off-hand items use the Bottle's hand placement until tuned |

Items with written `effects` (these are gameplay strategies, not just vanity
text). The condition definitions shown under them in game come from
[Conditions](conditions.md#in-use):

| Item | Effect |
| --- | --- |
| Chainmail | On-hurt: Gain "Rush" for 5 seconds. |
| Chestplate | On-hurt: Extend all your conditions by 0.5 seconds. |
| Fancy Shirt | On-hurt: Gain "Vulnerable" for 5 seconds.<br>On-hit: Count down all your conditions by 0.5 seconds. |
| Leather Armor | On-crit: Heal 1 health. |
| Plain Shirt | On-hurt: Count down all your conditions by 1 second. |
| Stinky Shirt | When-worn: Gain "Stinky" for as long as you wear it. |
| Farmers hat | On-hit: Gain "Crit-cultivation" for 3 seconds. |
| Crown | On-hit: Everything you hit drops 1 coin. |
| Fedora | Too good to be true? Crit +100% |
| Fez | On-hit: Deal +5 stance-damage, so enemies stagger sooner. |
| Fire Beanie | On-dash: Deal damage equal to 10% of your move-speed to everything within 2 m. |
| Hard hat | On-hurt: 10% chance to heal 5 health. |
| Hard hat but blue | On-hurt: 5% chance to heal 10 health. |
| Purple Knight Helmet | On-attack: Your attacks last 1 second longer. |
| Newsboy hat | On-dash: Count down all your conditions by 0.5 seconds. |
| Pirate hat | On-gold-gained: 20% chance to slash in a random direction, dealing 5 damage. |
| Childhood Joy | On-dash: Gain "Whimsy" for 5 seconds.<br>When-worn: Your dash spins you like a propeller. Your dash cooldown is 25% shorter. |
| Sailor hat | On-dash: Gain "Rush" for 1 second. |
| Straw hat | On-attack: Your attacks last 0.5 seconds longer. |
| Trapper hat | On-hit: Target gains "Frost" for 2 seconds. |
| Wizard hat | On-attack: Your attacks become small bolts that last 5 times longer.<br>On-hit: The bolt flies off in a random direction. |
| Blue Wizard hat | On-attack: Your attacks become giant bolts that last 3 times longer. |
| Belt | On-hit: Your attack grows 5% bigger and lasts 0.1 seconds longer for every enemy it hits. |
| Cowboy Belt | On-hit: Target gains "Vulnerable" for 5 seconds.<br>On-attack: Gain "Sluggish" for 2 seconds. |
| Duck floatie | When-worn: Your attacks last 2.5 seconds longer. |
| Hoodie | On-hurt: Gain "Heat" for 2 seconds. |
| Shorts | On-hit: Gain "Speedy" for 5 seconds.<br>On-dash: Count down every "Speedy" by 5 seconds. |
| Skirt | On-hit: Gain "Rapid" for 5 seconds. |
| Boots | On-hit: Target gains "Soaked" for 5 seconds. |
| Jester shoes | On-dash: Deal 50% of your weapon damage to every enemy you dash through. |
| Jordans | When-worn: Your dash goes 1.5 times as far. |
| Legwarmers | On-dash: Gain "Heat" for 2 seconds. |
| Legwarmers 2 | On-dash: Gain "Heat" for 5 seconds. |
| Pirate shoes | On-dash: Deal 1 damage to everything within 3 m. Everything hit drops 1 coin.<br>When-worn: Your dash cooldown is 1.5 seconds longer. |
| Shoes | On-hit: Deal +1 damage for every 10 m/s the attack travels. |
| Blade of Dark-Rites | On-hit: If you have "Bleed", target gains "Bleed" for 5 seconds. Otherwise gain "Bleed" for 5 seconds. Count down every "Curse" on the target by 1 second.<br>On-kill: If the target had "Bleed", heal 1 health. |
| Bottle | On-hit: Deal +1 damage for every 12 m/s the attack travels. |
| Broken Sword | When-worn: Your hits deal exactly 1 damage. |
| Ghetto Bludgeon | On-hit: 25% chance: target gains "Bleed" for 5 seconds.<br>When-worn: Your hits on bleeding enemies are always critical. |
| Mace | On-crit: Fire 3 spikes out of the enemy hit, each dealing 2 damage. |
| Backpacks (brown, blue, green, 4th) | When-worn: +1 attack-size / +10% crit-chance / +5 max-health / +5 strength for every item you wear, this one included (`PerItemWornStrategy`). Stats -3 attack-size / -50% crit-chance / -10 max-health / -20 strength. |
| Jacket (brown) | On-hurt: A wave gives everything within 3 m "Frost" for 3 seconds.<br>On-hit: If the target has "Frost", gain "Heat" for 5 seconds. |
| Jacket (camo) | On-hit: Take 1 damage.<br>On-hurt: Gain "Keen" for 5 seconds.<br>On-crit: Heal 3 health. |
| Sleeveless (brown) | On-hit: If you don't have "Heat", gain "Frost" for 3 seconds.<br>On-hurt: Extend all your conditions by 0.5 seconds. |
| Greater camo jacket | On-hurt: Gain "Invulnerable" for 1 second. |
| Hoodie (red) | On-hurt: Gain "Regenerate" for 3 seconds. |
| Hoodie (brown) | On-dash: Gain "Rush" for 2 seconds. |
| Hoodie (gray) | On-kill: Gain "Keen" for 3 seconds. |
| Sweatshirt | On-dash: Gain "Speedy" for 3 seconds. |
| Tied hoodie (red) | On-hit: 10% chance: gain "Heat" for 3 seconds. |
| Tied hoodie (olive) | On-hurt: Gain "Speedy" for 2 seconds. |
| Tied hoodie (brown) | On-kill: Heal 2 health. |
| Tied hoodie (tan) | On-cash: Gain "Rapid" for 3 seconds. |
| Sandals | On-crit: Gain "Speedy" for 2 seconds. |
| Slippers | On-hurt: Extend all your conditions by 0.5 seconds. |
| Tophat | On-cash: Gain "Shiny" for 3 seconds. |
| Sleeveless (camo) | On-hurt: Gain one of "Frost", "Rush" or "Heat", picked at random, for 3 seconds. |
| Bikini top | When-worn: Gain "Allure" for as long as you wear it. |
| High-vis vest | On-hurt: Gain "Shiny" for 3 seconds. |
| Impaling blades | On-hit: Gain "Bleed" for 5 seconds.<br>On-hurt: Gain "Sanguine Strength" for 3 seconds.<br>On-kill: Gain "Regenerate" for 5 seconds. |
| Grunge pants, Grunge pants (blue) | On-dash: Take 1 damage. A wave gives everything within 3 m "Curse" for 10 seconds. |
| Utility belt | On-hit: If the target has "Bleed", it gains "Curse" for 5 seconds. Otherwise, if it has "Frost", it gains "Bleed" for 3 seconds. Otherwise, if it has "Soaked", it gains "Frost" for 3 seconds. |
| Small Scarlet Tome | No effects text: +50 strength, +50 max-health, -999 cash_gain (kills drop no coins). |
| Enchanted Tome | On-hit: Your attack turns towards the closest enemy it hasn't hit yet (moving attacks only). |
| Screwdriver | On-hit: Extend every condition on the target by 1 second. |
| Spiky shield | On-hurt: Attack in a random direction for 50% of the damage taken. |
| Dark Tome | On-crit: Target gains "Curse" for 10 seconds. |
| Luminous Tome | On-hit: Gain "Chaos" for 3 seconds. |
| Wrench | On-hit: Extend all your conditions by 1 second. |
| Love-potion | On-hit: 5% chance: gain "Regenerate" for 3 seconds. |
| Reverberation-blade | On-hit: The target sends out a wave that deals 1 damage to every other enemy within 3 m and gives them a copy of each of its conditions, for the time it has left. |

The exact authored stat amounts and roll ranges are in each `.tres`; this table
lists the IDs, names, slots and which items roll.

IDs 1, 2 and 3 were reused when the item set was expanded: they now belong to
Duck floatie, Cowboy Belt and Fez. A pre-expansion save that still holds the old
Sword (1), Axe (2) or Hat (3) can therefore restore a different item instead of
logging an unknown ID. Old Helmet (6) and Glasses (7) IDs are still unknown and
are dropped with a warning.

The Chestplate and Leather Armor are the live roll examples: `max_health` 15–25
and 1–5 respectively. Another 42 items, including most weapons, also roll.

Player gameplay reads max health, move speed, strength, damage percent, attack
speed, attack velocity, attack size, crit chance, cash gain and stance. Crit
multiplier only matters to the Broken Sword's fixed-damage strategy; normal
crits are hard-coded to double damage. `body_size` affects enemies. Defence,
i-frames and life steal are stored and displayed but not read. See
[NP-015](known-problems.md#np-015-defense-i-frames-and-life-steal-are-still-unused).

### Icons and models

Every item has an icon and a model reference. Most icons are Easter eggs rather
than item art:

- Every head item except Childhood Joy uses `Sombrero.jpg`.
- Sword, Dagger and Broken Sword use `Berserk.jpg`.
- Mace, Halberd and Ghetto Bludgeon use `MindBogglingEffects.png`.
- Childhood Joy uses `PropellerDog.jpg`.
- Armour, held items and shoes use files under `Assets/2D/UI/ItemIcons/`;
  several share one icon (all chest items use `chestplate.PNG`, for example).

Models are used for pickups and equipped visuals. Worn chest, legs and shoes use
their skinned meshes when the item art has one; the chestplate, leather armor and
belt now do and bend with the player. Hats still use the hat-stack placement
described above.

---

## Obtaining items

### Hub

The current hub has no free `ItemPickup` instances. Its chest is a reward chest:
`hub_reward = true` and `hub_loot_room` points at the treasure room. It offers
loot through the treasure tag pool while an unclaimed boss reward is pending
(`RunManager.hub_reward_pending`). The flag is saved in
`GameData.is_hub_chest_unlocked`, restored on load, and cleared when one item is
claimed, so the chest stays available across restarts until used. Otherwise it
stays locked and chained. Opening a chest also heals the player to full. You can
still add a hand-placed pickup when authoring a scene.

### Treasure room

`Resources/Rooms/Treasure/01Treasure.tres` uses `loot_mode = CHEST` and
`loot_tags = [&"treasure"]`. `BaseRoom` calls `ItemFactory.pick_room_items()` on
clear, then `LootChest.setup()` rolls each offer through `ItemFactory.create()`.
Weapons have `loot_weight` 0.1, and the Broken Sword has 0, so the treasure pool
never picks the Broken Sword or the Training sword; the weapon rack is their source. The Training
sword (`training_sword_item.tres`, the wooden sword model, `training_sword_weapon.tres`) sits halfway
between unarmed and the rack Sword: 2 damage (unarmed 1, Sword 3 with its +2 attack), strength
scaling 0.625 (0.5 and 0.75), 0.625 s between swings (0.75 s and 0.50 s with the Sword's +10 %
attack speed). Same swing, size and reach as the Sword; no stat bonuses.

The treasure scene has one `ItemSpawnMarkers/ItemSpawn` marker. `loot_choice_count`
defaults to 3; the chest offers up to three distinct items and the player claims
one. `loot_count` is for pickup-mode rooms.

While the debug menu is open, `R` rerolls the open chest's offers through
`LootChest.reroll()`: it draws a fresh set from the source room when there is
one, otherwise it rerolls the stats of the offers already held.

Combat, elite, and boss rooms have no loot configuration, so they spawn no loot.

<a id="automatic-loot-tags-scaffolded"></a>

### Automatic loot tags

`RoomData` exports:

```gdscript
@export var loot_tags: Array[StringName] = []
@export var loot_tags_match_all: bool = true
@export var loot_exclude_ids: Array[String] = []
```

and `ItemData` exports `loot_tags` and `loot_weight`. A room can say
`loot_tags = [&"treasure"]` instead of listing items.

**This path is implemented.** `ItemRegistery` indexes tags at startup;
`get_pool()` returns the matching items (all tags must match when
`loot_tags_match_all` is on) and `pick_weighted()` chooses distinct items by
`loot_weight`, skipping `loot_exclude_ids` and zero-weight items. The treasure
room uses it today. The current tags are `treasure`, `armor`, `chest`, `head`,
`legs`, `shoes`, `held` and `weapon`.

### Rings

Rings are `RingData`, bought and upgraded at the hub's ring shop; see
[Rings](rings.md). They are not `InventoryItem`s.

### Hub shop

The shopkeeper (the "wares shop", shown only while the debug menu is open; see
[Rings](rings.md#5-the-hub-shops)) has a `ShopStock` resource at
`Resources/Shop/hub_stock.tres`. The hub scene sets `stock_every_item = true`,
so at ready the shop rebuilds its stock from every item in `ItemRegistery`,
priced from `hub_stock.tres` where listed and from `default_price` (5) otherwise.
It currently lists all 55 items. Interacting opens `ShopPanel`; the panel shows
prices and unlimited stock, previews item stats, checks cash and inventory
capacity, grants the item, and saves after a successful purchase. There is no
generated `SHOP` room.

**The shop does not roll stats yet.** `ShopPanel` uses
`InventoryItem.new(entry.item)` for the preview and the purchase, so shop items
have empty `rolled_stats`. A future fix should cache one
`ItemFactory.create(entry.item)` per offer and use it for both.

### Drops

The player can right-click a **bag** item to drop it:

1. If the item is equipped, try to unequip it first.
2. Remove it from storage.
3. Instantiate `item_pickup.tscn` and call
   `setup_from_inventory_item(item)`.
4. Add it to the current level (`GameManager.spawn_parent()`).

Dropping preserves the same `InventoryItem`, including `rolled_stats`, quantity,
affixes, and cooldowns. The pickup is cleared on the next room change by
`GameManager`'s `item_pickup` group sweep, so a dropped item is lost if the room
changes.

### Pickup flow

`ItemPickup._ready()`:

- creates a rolled instance with `ItemFactory.create(item_data)` if no instance
  was supplied;
- keeps a supplied instance intact (dropped items, room pickups);
- uses `model_scene` if set, otherwise `item_data.model`;
- instantiates the model under `Model`.

`ItemPickup.on_interact()`:

1. Ignores an already-taken or data-less pickup.
2. Finds the player.
3. Calls `player.acquire_item(inventory_item)`.
4. Leaves the pickup in the world if acquisition fails.
5. Marks itself taken and frees itself.

`Player.acquire_item()` routes through `InventoryManager.acquire_item()`. In the
default equipment-only mode, an item equips into its slot and a replaced item is
dropped as a pickup. In backpack mode it may go to the bag.

---

## `InventoryManager`

`Scripts/Managers/inventory_manager.gd` is a `Node` child of the player.

### Storage

- `max_storage_slots = 16`.
- `storage` is an `Array[InventoryItem]` resized to 16 on ready.
- Empty slots are `null`.
- `equipment` is a dictionary keyed by `EquipmentSlot.Type` with one item per
  slot: Hand, Chest, Legs, Shoes, Off-hand. It has no head key; `hats` owns the
  head, and the old ring slots are not in the dictionary.
- `hats` holds the worn hats, bottom to top. See [Hats](#hats).

The bag is not resizable in normal play and is not saved.

### Adding and stacking

`add_item(item)`:

1. Returns false for null.
2. Tries `_add_to_existing_stack()`.
3. Returns false if storage is full.
4. Places the item in the first null slot.
5. Emits `stats_changed` on success.

Stacking rules:

- only if the incoming `ItemData.is_stackable` is true;
- same `data` object;
- neither item has `rolled_stats`;
- neither item has affixes;
- combined quantity must not exceed `max_stack_size`;
- a stack can merge into an equipped stack as well as a stored one.

Rolled items are unique instances and never merge. Do not set
`is_stackable = true` on an item with `stat_rolls`.

### Equipping

`equip_item(item, target_slot)`:

1. Rejects null and invalid slot types.
2. If the target slot holds a different item and the bag is full, rejects.
3. Removes the incoming item from storage.
4. Clears it from any other equipment slot.
5. Moves the previous item into storage if there is one.
6. Assigns the new item and emits `stats_changed`.

Validation:

- Ring items accept either Ring 1 or Ring 2.
- Every other item must match its exact slot.
- `NONE` items are not equippable.

`equip_to_free_slot(item)` equips into the first empty valid slot.

### Hats

The head is not a slot in `equipment`: `hats` is the only owner of worn hats,
bottom to top, in pickup order (decided 2026-12-01).

- Picking up or equipping a hat puts it on top. Nothing comes off, the same hat can
  be worn several times, and there is no limit.
- `get_equipped_item(HEAD)` and `remove_equipped(HEAD)` mean the top hat.
  `remove_top_hat()` takes it off. Any worn hat can be dropped on its own:
  `Player.drop_item()` calls `remove_hat()`, and the hats above it move down
  (decided 2026-12-02, replacing "drop the top one").
- In the inventory, the head card shows one hat at a time, starting with the top one,
  with its picture. With two or more hats, `<` and `>` appear either side of Drop and
  step up and down the stack, wrapping round (down from the bottom hat gives the top
  one); the title shows the position, such as `Head 2/5`. Drop drops the hat shown.
  Every card shows the selected item turning slowly: an `ItemSpinView` is added in code
  and fills the `ItemPicture` box, so the box's size and
  place are set in the scene.
- `get_equipped_items()` lists every hat, so each one's strategies apply, added in
  pickup order. Duplicates multiply their effects; that is intended (endless runs).
- Death (`clear_run_items()`) removes every hat.
- Only the bottom hat is saved, through the same `HEAD` keys as before: a stack
  can never be saved, and the save format did not change.
- The comparison and reward cards show a hat as added on top ("Goes on top of
  N hats"), and `preview_delta()` removes nothing for it.
- Every worn hat is drawn. The bottom hat sits on the head where it was modelled and tilts with
  it. Each hat above it stands upright: its `Bottom` point meets the `Top` point of the hat
  below, and its own `Bottom` and `Top` are straight above each other along the player model's
  up, whatever angle the head is at (the head is tipped 12-17° in the current animations).
  These hats are children of the Skeleton3D and are placed again every time the skeleton's
  pose updates (`Skeleton3D.skeleton_updated`), from the head bone's pose. A hat scene without these points uses the
  middle of its lowest or highest side. `EquipmentVisuals` keeps the drawn hats between
  refreshes and rebuilds only the ones above the first change, so a tall stack is not rebuilt
  on every stat change. The inventory preview uses the same code, so it shows the stack too.
  The preview is not zoomed out to fit a tall stack: hats going past the top of the box is
  intended, a sign that the player is starting to break the game (artist's call, 2026-12-02).
  `InventoryModelPreview` (`reach_screen_top`, on by default) stretches its viewport from the box
  up to the top of the screen and widens the camera by the same amount, so the model keeps its
  size and place and the stack is drawn over the UI above. Clicks and hover above the box are
  ignored.

### Bonuses

The player's `StatsComponent` holds every strategy applying to it, each tagged
with its source and group. On `stats_changed` the player syncs it with what is
worn:

- an item no longer worn is removed with `remove_source(item)`;
- a newly worn item is added with
  `add_source(item, item.get_strategies(), StatsComponent.Group.RUN)`, after
  everything already held, so strategies apply in equip order.

`item.get_strategies()` returns the shared authored strategies for unrolled
items and per-instance copies for rolled items. The player rebuilds once at the
end with `stats.rebuild()`, so a swap never clamps health to an in-between
maximum.

The source is the `InventoryItem`, so two identical items are two sources.
`InventoryItem.bonus_stats` (legacy affixes) is still tooltip-only.

### Preview

`InventoryManager.preview_delta()` builds a separate `CharacterStats` from
`stats.get_stat_strategies(current)` and
`candidate.get_strategies()`, so the comparison card sees the candidate's rolled
values. It never mutates the player.

### Saving

- `export_single_equipment_ids()` returns slot key → item ID for equipped items.
  For `HEAD`, the bottom hat only.
- `export_equipped_rolls()` returns slot key → `{"stats", "seed"}` for items
  with rolls, the bottom hat's for `HEAD`.
- `restore_from_save(stats)` clears equipment and hats, recreates items by ID,
  applies `stats.item_rolls`, validates the slot, and restores legacy hats. The
  saved hat becomes the only one in `hats`.
- `Player.populate_save_data()` also copies `rings.levels`, `rings.slots` and
  `unlocked_weapon_ids`; the weapon rack uses those IDs to decide what is owned.
- **The bag is not saved.** Storage IDs are legacy `PlayerStats` fields from v6
  and are not written by the current player. A rolled item in the bag loses its
  roll on reload.
- Restoration cannot restore quantities, affixes, `bonus_stats`, or cooldowns.
  See [NP-017](known-problems.md#np-017-save-omits-volatile-state-and-stack-data).

---

## The item registry

`ItemRegistery` is an autoload (the misspelling is part of the project):

- recursively scans `res://Resources/Items/` at startup;
- loads both `.tres` and `.res` files;
- sorts paths before loading, so the order is deterministic;
- registers resources that are `ItemData`, keyed by `id`;
- warns on empty IDs and duplicates and keeps the **first** duplicate in sorted
  path order;
- runs `get_loot_warnings()` on every item and prints any authoring warnings;
- indexes `loot_tags` and exposes `get_pool(tags, match_all)`;
- implements `pick_weighted(pool, count, rng, exclude_ids)`;
- prints `ItemRegistery: 55 items, 8 tags` at the current commit.

Consequences:

- an item resource outside `Resources/Items/` is not registered;
- a duplicate ID deterministically keeps one file, but the other still cannot be
  restored by ID;
- renaming an ID breaks existing saves, and reusing an ID silently changes what
  an old save restores;
- tag-based room loot works, and the treasure room uses it.

See [NP-033](known-problems.md#np-033-item-registry-ignores-res-and-keeps-the-first-duplicate-id)
and [NP-048](known-problems.md#np-048-room-pool-order-is-filesystem-dependent).
External items and duplicate IDs remain the main registry limits.

---

## Editor workflow

For a step-by-step editor-only workflow, see
[Adding an item](guides/adding-items.md). It covers choosing a class and ID,
filling in the new random-stat and loot-pool fields, making the item obtainable,
and testing rolls and the save round trip.

---

## Known inventory limitations

- The shop does not roll item stats yet.
- The item registry drops items outside `Resources/Items/` and keeps only the
  first of a duplicate ID. The tag pool itself is implemented.
- The bag is not saved, so bag item rolls are lost on reload.
- `BaseRoom` warns when loot is configured but the pool returns nothing; rooms
  with no loot configuration are silent.
- Stack quantities, affixes, and cooldowns are not saved.
- Storage has no live UI and is not restored from a save; the equipment panel is
  click-based, with no drag/drop.
- Inventory errors appear only in the hidden debug console.
- A tall hat stack is rigid and can draw past the inventory preview box (a looser
  look is planned).
- Sort exists in `InventoryManager` but has no live UI; loadout and cooldown UI
  remain dead.
- The hub wares shop lists every item but is debug-only and does not roll; the
  ring shop and weapon rack are the live hub purchases. There is no selling or
  non-ring item-upgrade path, and no generated `SHOP` room.

The complete register is in [Known problems](known-problems.md).

*China #1*
