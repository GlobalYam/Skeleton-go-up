# Adding an item

> Not a programmer? Use [Adding items in the Godot editor](adding-items-in-the-editor.md)
> instead: the same work as step-by-step clicks, with every strategy explained.

This is the editor workflow for adding an item resource and making it
obtainable. It covers the current per-instance random-stat system: an item can
declare stat ranges, and chest/pickup instances roll their own values.

> **Scope:** this guide changes `.tres` resources and existing scenes through the
> Godot editor. It does not add new scripts unless the item needs a new strategy.
> Random stats, save v8, and chest/pickup rolls are implemented. The tag-based
> loot pool is **scaffolded but not usable yet**; use explicit `loot_table`
> entries for now. The shop does not roll stats yet.

---

## 1. Pick the item class

| Class | Use it for | Current state |
| --- | --- | --- |
| `ItemData` | A non-equippable collectible/quest item | Goes to the bag; no use/consume system |
| `EquipmentData` | Anything that occupies an equipment slot | The standard class for armor and held items |
| `WeaponItemData` | A main-hand weapon item | Extends `EquipmentData`, adds `weapon: WeaponData` |
| `RingData` | A ring | Sold and upgraded in the hub ring shop; not an `InventoryItem` |
| `WeaponData` | A weapon's attack numbers | Read by the `Weapon` component; not an inventory item |

For a **main-hand weapon**, create two files:

- `Resources/Items/Weapons/<name>_item.tres` — a `WeaponItemData` in `HAND`,
  with its `weapon` pointing at the second file;
- `Resources/Weapons/<name>_weapon.tres` — the `WeaponData` with damage, strength
  scaling, size, timing, and look.

For a held item that is not a weapon, use `EquipmentData` with
`equipment_slot_type = OFF_HAND` (value `8`). The Bottle and Can are examples.

For a ring, use `RingData` in `Resources/Rings/` and add it to
`Resources/Rings/ring_catalog.tres`. Do not use an `EquipmentData` ring.

---

## 2. Choose a unique ID

`id` is the permanent save key. It is a string, not an integer, although the
current resources use numeric strings.

Current IDs:

| ID | Item | Slot |
| --- | --- | --- |
| `3` | Hat | Head |
| `6` | Helmet | Head |
| `7` | Glasses | Head |
| `8` | Chestplate | Chest |
| `9` | Belt | Legs |
| `10` | Skirt | Legs |
| `11` | Shoes | Shoes |
| `12` | Boots | Shoes |
| `13` | Bottle | Off-hand |
| `14` | Can | Off-hand |
| `15` | Sword | Main hand |
| `16` | Mace | Main hand |

IDs `1` and `2` belonged to the deleted Sword/Axe; IDs `4` and `5` belonged to
the deleted ring items. Do **not** reuse them.

The next free ID is **`17`**. Check the boot log (`ItemRegistry: 12 items`) and
the folder before choosing.

Rules:

- never reuse an ID, even after deleting an item; old saves reference it;
- never leave `id` empty; the registry rejects it;
- keep IDs unique; the current registry keeps the first duplicate it scans and
  warns, which is filesystem-order dependent;
- save the item as `.tres`; the current registry ignores `.res`;
- keep the resource under `Resources/Items/`; a save restore cannot find it
  elsewhere.

See [NP-033](../known-problems.md#np-033-item-registry-ignores-res-and-keeps-the-first-duplicate-id)
and [NP-048](../known-problems.md#np-048-room-and-item-registry-order-is-filesystem-dependent).

---

## 3. Create the resource

### Recommended: duplicate a template

1. In the FileSystem dock, duplicate the closest existing resource:
   - main-hand weapon: `Resources/Items/Weapons/sword_item.tres`;
   - head armor: `Resources/Items/Armor/Head/item_fedora.tres`;
   - chest/legs/shoes: the matching armor resource;
   - held item: `Resources/Items/Held/item_bottle.tres`.
2. Name it `item_<name>.tres` (lowercase, `_` between words), for example
   `Resources/Items/Armor/Head/item_crown.tres`. Weapons are `<name>_item.tres`.
3. Open it and change every field in step 4, especially `id`.
4. Save with **Ctrl+S**.

Duplicating keeps the correct script class and a known-good field layout.

### From scratch

1. Right-click the target folder under `Resources/Items/`.
2. Choose **Create New → Resource…**.
3. Search for **EquipmentData**, **WeaponItemData**, or **ItemData**.
4. Save as `item_<name>.tres`.
5. Fill in the fields below.

Do not save the resource outside `Resources/Items/`.

---

## 4. Fill in the fields

### All items

| Field | Required | Notes |
| --- | --- | --- |
| `id` | Yes | Unique, permanent, non-empty. Next free is `17` |
| `item_name` | Yes | Shown in pickups, tooltips, and logs |
| `description` | Yes | Vanity/flavor text shown below the item's effects |
| `effects` | No | What the item does, written separately from the vanity text |
| `icon` | Recommended | `Texture2D` used only when the item has no `model`. Otherwise the UI shows a render of the model (see [Item pictures](#item-pictures)) |
| `model` | Recommended | Scene from `Assets/3D/asset_scenes/`. Shown on the ground, on reward cards and on the player (see [How worn items are shown](#how-worn-items-are-shown)) |
| `is_stackable` | No | Leave `false` for rolled items. Stacking is a placeholder |
| `max_stack_size` | No | Leave `1` unless you intentionally use unrolled stacks |
| `strategies` | No | What the item does while worn |
| `loot_tags` | No | Planned automatic-pool tags; not usable yet |
| `loot_weight` | No | Planned pool weight; `0` removes it from future pools |
| `stat_rolls` | No | Per-instance stat ranges. This is the random-stat feature |
| `quality_names` | No | Optional labels, worst to best; not displayed yet |

A pickup with no `model` is still interactable; the `ItemPickup` scene has its
own interaction area. A pickup's model is drawn at the size it has on the player
(`EquipmentVisuals.drawn_scale()`: 1.7 for worn items, the placement's scale for held
ones), so it does not change size when picked up. It is lifted so its lowest point rests on the
pickup's origin, so dropped items and room loot sit on the floor instead of sinking
into it. Spawn markers should therefore be placed at floor height. On the floor the
item turns slowly and floats up and down a little (`ItemPickup`'s Idle motion exports),
with white sparkles round it (a `Shine` instance of the sparkle preset, fitted to the
model's size).

### How worn items are shown

`EquipmentVisuals` (on the player model's `Skeleton3D`) attaches the item's `model` by slot.
Every wearable is modelled on a copy of Skelly at Blender scale, so nothing is tuned per item:

| Slot | How it is attached |
| --- | --- |
| Chest, Legs, Shoes | Rigged: the skinned meshes move onto the player's skeleton and bend with it. A mesh with no rig yet (chestplate, leather armor, the temporary belt) is fixed to the chest or hip bone where it was modelled |
| Head | Fixed to `SocketHead` where it was modelled on Skelly, like an unrigged worn item. A hat above it stands upright with its `Bottom` on the lower hat's `Top`. (`HatPoint` under `SocketHead` is no longer used, but kept) |
| Main hand, Off-hand | The hand-tuned placement in the item's `visual_profile`, as before |

Asset scene names start with the slot: `hat_`, `chest_`, `legs_`, `shoes_`, `hand_`.
To move how an item sits, edit its asset scene, not the item. Pickups and reward cards centre
worn items on their mesh, since they are modelled at body height.

### Item pictures

The UI never needs a hand-made icon for an item with a `model`. `ItemRender.icon_for(data)`
renders the model once (3/4 view, see-through background, 128×128) and caches the picture; bag
slots, the tooltip, the shop and the equipment list use it. The chest's reward cards and the
weapon rack show the model turning slowly instead (`ItemSpinView`, and the card's own view).
Headless runs do not render, so they show `icon`.

### EquipmentData only

| Field | Notes |
| --- | --- |
| `equipment_slot_type` | See the enum table below |

| Value | Slot |
| --- | --- |
| `0` | `NONE` (cannot equip) |
| `1` | `HAND`, main hand; use `WeaponItemData` |
| `2` | `HEAD` |
| `3` | `CHEST` |
| `4` | `LEGS` |
| `5` | `SHOES` |
| `6` | `RING_1` (obsolete; rings use `RingData`) |
| `7` | `RING_2` (obsolete) |
| `8` | `OFF_HAND`: held items that are not weapons |

### Fixed stat bonuses

Add one **`StatBonusStrategy`** to `strategies` and set every stat the item
changes; leave the rest at 0. The strategy is saved inside the item's `.tres`.

| `stat` | Effect |
| --- | --- |
| `max_health` | Adds to the player's max health |
| `move_speed` | Adds to move speed |
| `attack` | Added to weapon damage, the same for every weapon (so it is worth most to fast ones) |
| `strength` | Added to weapon damage times the weapon's `strength_scaling`. Prefer it over `attack` for damage items |
| `attack_speed` | Percent more attacks; shortens the weapon cooldown |
| `attack_velocity` | Flat m/s added to attack travel speed |
| `attack_size` | Multiplies the weapon's attack size |
| `stance` | Damage shrugged off before a hit staggers |
| `defence`, `crit_chance`, `crit_multi` | Displayed only; not read by combat |
| `iframes`, `life_steal` | Hidden/display only; not read by combat |
| `windup_time`, `recovery_time` | Existing stats; enemy AI reads them. Player weapons use `WeaponData` |

### Random stat ranges

Add elements to **Random Stats → `stat_rolls`**. Each element is a
`StatRollRange`:

| Field | Meaning |
| --- | --- |
| `stat` | A stat name from `CharacterStats.stat_names()` |
| `min_value`, `max_value` | Inclusive range; order is normalized |
| `step` | `1` for whole numbers, `0.5` for halves; never 0 |
| `distribution` | Optional `Curve` sampled 0–1; null is uniform |

**The roll replaces the authored value for that stat.** It does not add to it.
This lets the Chestplate keep its authored `max_health = 2` as the fallback for
old saves while new instances roll 1–10.

Worked example — Chestplate 1–10 max health:

1. Open `Resources/Items/Armor/Chest/item_chestplate.tres`.
2. Under **Random Stats**, add a `StatRollRange` with:
   - `stat` = `max_health`
   - `min_value` = `1.0`
   - `max_value` = `10.0`
   - `step` = `1.0`
3. Save.
4. Keep the existing `max_health = 2` in the base `StatBonusStrategy`.

The editor writes a sub-resource similar to:

```text
[sub_resource type="Resource" id="StatRollRange_chest_health"]
script = ExtResource("stat_roll_range")
stat = &"max_health"
min_value = 1.0
max_value = 10.0
step = 1.0
```

and on the item:

```text
stat_rolls = Array[ExtResource("stat_roll_range")]([SubResource("StatRollRange_chest_health")])
```

What happens:

- a new chest or pickup instance rolls 1–10 max health;
- the tooltip shows the rolled value and `Rolled: Max Health 7 (Max Health 1..10)`;
- the equipment panel shows the same value;
- the item saves `item_rolls["CHEST"]` with the value and seed;
- an old v7 save keeps the authored `+2`;
- two rolled chestplates never stack.

Do not put `stat_rolls` on an item with `is_stackable = true`.

### Quality names (optional, not wired)

`quality_names` is exported for a future quality label:

```text
quality_names = ["Crude", "Fine", "Superior", "Masterwork"]
```

Nothing currently displays it. Adding quality labels is a separate UI change.

### Attack strategies: the Can as an example

To change the attack itself, add an `AttackStrategy` to `strategies`. The Can
(`Resources/Items/Held/item_can.tres`) has:

| Entry | What it does |
| --- | --- |
| `StatBonusStrategy`: `attack_speed` 20, `attack_velocity` 10 | Faster attacks and faster travel |
| `AttackTrailStrategy`, `trail_scene = crackle_trail.tscn` | Every attack leaves a crackle trail |

Strategies keep no state. One `.tres` may be shared by many items; anything that
changes during one attack belongs on the `Attack`.

---

## 5. Make the item obtainable

Creating the `.tres` does not place it anywhere. Use one of the current paths.

### A. Room loot table (recommended, working now)

1. Open the room's `RoomData` under `Resources/Rooms/`, for example
   `Resources/Rooms/Treasure/01Treasure.tres`.
2. Expand `loot_table`.
3. Add an array element and drag the item resource into it.
4. Save the resource.

Loot spawns when the room clears. The current treasure resource uses
`loot_mode = CHEST`, has all 12 item resources in `loot_table`, and offers three
distinct choices by default. Add the new resource to that table to make it
obtainable there.

For a room using `loot_mode = PICKUPS`:

1. Open the room scene.
2. Ensure `ItemSpawnMarkers` has one direct `Marker3D` per item.
3. Set `loot_count` on the `RoomData` to the number of items to spawn.
4. Save both.

`BaseRoom` calls `ItemFactory.pick_room_items()` on clear. For an explicit table
it selects distinct items and then `ItemFactory.create()` rolls each chest offer
or pickup. A chest mode room spawns one `LootChest` at the first marker; a pickup
room spawns up to `min(loot_count, marker_count)` items.

Current caveat: the explicit-table shuffle in `pick_room_items()` uses
`randi_range(0, 1)` instead of `randi_range(0, i)`, so selection is biased toward
the first entries. The roll itself is fine.

### B. Tag-based room pools (scaffolded, not usable)

`RoomData` already has `loot_tags`, `loot_tags_match_all`, and
`loot_exclude_ids`; `ItemData` has `loot_tags` and `loot_weight`. The intended
workflow is:

1. Tag the item, for example `treasure, armor, head`.
2. Set a room's `loot_tags` to `[&"treasure"]`.
3. The registry returns every tagged item, weighted by `loot_weight`.

**Do not use this yet.** `ItemRegistery.get_pool()` is a stub and
`pick_weighted()` does not exist. A room with `loot_tags` errors at runtime.
Keep using `loot_table` until the registry pool is implemented.

### C. Shop

The hub's debug shopkeeper (`Shopkeeper` with `stock_every_item = true`, only visible while the
debug menu is open) sells every item in `ItemRegistery` by itself, sorted by slot then name.
`hub_stock.tres` now only sets prices: a listed item keeps its entry's price, any other costs
`default_price` (5). To set a price:

1. Open `Resources/Shop/hub_stock.tres`.
2. Add a `ShopStockEntry` to `entries` and assign the item's `ItemData`.
3. Set `price`; leave `stock = -1` for unlimited, or set a finite count.
4. Save and test a purchase through the shopkeeper.

**Shop items do not roll yet.** `ShopPanel` still creates
`InventoryItem.new(entry.item)` for the preview and the purchase, so a shop item
has empty `rolled_stats`. Use a chest or pickup to test rolls.

### D. Hub pickup

The current hub has no free `ItemPickup` instances. To add one:

1. Open `Scenes/Levels/hub.tscn`.
2. Instantiate `Scenes/Items/item_pickup.tscn` as a child.
3. Assign `item_data` in the Inspector.
4. Place it above the floor.
5. Save and test.

`ItemPickup._ready()` rolls the item with `ItemFactory.create()`. The pickup
respawns whenever the hub scene is recreated, so do not add free pickups unless
that repeatable source is intended.

### E. Do not hand-place run-room pickups

Use `ItemSpawnMarkers` and the room's `loot_table` for run loot. Hand-placed
pickups are not tied to the room clear and are cleared on room change.

---

## 6. Test the item

1. Run the headless boot check:

   ```bash
   godot --headless --path . --quit-after 5
   ```

   The item count should increase by one:

   ```text
   ItemRegistry: 13 items
   ```

   (12 before your item. The room count is currently 17.)

2. Start the full game from the main menu. Do not run the item scene alone.
3. Obtain the item:
   - **Chest/pickup:** confirm the model is visible and reachable;
   - **Shop:** remember the shop does not roll stats yet;
   - **Hub pickup:** confirm the model and interaction.
4. Check the item:
   - correct slot or bag;
   - icon and name in the inventory;
   - tooltip shows the expected fixed stats;
   - if it has `stat_rolls`, the tooltip shows the rolled value and range;
   - equipping changes the stat sheet and gameplay for max health, move speed,
     attack, attack speed, attack velocity, attack size, or stance.
5. Save by quitting from the hub, relaunch, and confirm:
   - the item is restored by ID;
   - its rolled value is identical, not rerolled;
   - a v7 save keeps the authored value.
6. If the item is stackable, save a stack of 2+ and confirm the quantity is lost
   on load. This is expected; see
   [NP-017](../known-problems.md#np-017-save-omits-volatile-state-and-stack-data).
   Rolled items never stack.

### If the item does not appear

| Symptom | Check |
| --- | --- |
| Item count did not increase | Resource outside `Resources/Items/`, saved as `.res`, empty `id`, or not an `ItemData` |
| Item count increased but count is wrong | Duplicate `id` or an extra `.tres` in the folder |
| Warning "duplicate item id" | Two resources share an `id`; the first scanned wins |
| Pickup is invisible | `model` is empty and the `ItemPickup.model_scene` fallback is also empty |
| Pickup cannot be reached | Interact area is above/below the floor, or collision is missing |
| Item goes straight to the bag | The matching slot is occupied, or the item is not equippable |
| Equip does nothing | `equipment_slot_type` is `NONE`, or the bag is full when swapping |
| Tooltip has no icon/name | `icon` / `item_name` not set |
| Fixed bonus has no gameplay effect | Only max health, move speed, attack, attack speed, attack velocity, attack size, and stance are read |
| No rolled value | No `stat_rolls`; item came from the shop; or an old save was loaded |
| Rolled value changes on reload | Save did not write `item_rolls`; check `populate_save_data()` and `export_equipped_rolls()` |
| Two rolled items merged | `can_stack_with()`/`_add_to_existing_stack()` should block rolls |
| Chest is empty after setting `loot_tags` | The tag registry pool is not implemented; use `loot_table` |
| Item vanishes after reload | Save predates the item, ID changed, or the item is outside `Resources/Items/` |
| Stack count resets to 1 | Known save limitation; quantity is not stored |

---

## 7. Checklist

- [ ] Resource saved under `Resources/Items/` as `.tres`.
- [ ] `id` is new, non-empty, and recorded; next free was `17`.
- [ ] `item_name`, `description`, and `icon` set.
- [ ] `model` set or the pickup is deliberately invisible.
- [ ] Class is `EquipmentData`/`WeaponItemData` for anything equippable.
- [ ] `equipment_slot_type` matches the intended slot; held non-weapons use `8`.
- [ ] Fixed bonuses are one `StatBonusStrategy`; unaffected stats at 0.
- [ ] If random: `stat_rolls` ranges added, `step` is not 0, and the item is not stackable.
- [ ] If random: the authored value for each rolled stat is kept as the legacy fallback.
- [ ] Item added to a room `loot_table` or the shop stock (shop does not roll).
- [ ] Loot room has enough markers for the requested `loot_count`.
- [ ] Headless boot shows one more registered item (`13 items` after this one).
- [ ] Full-game chest/pickup, tooltip, equip, save/reload test passed.
- [ ] Rolled value survives a save/reload.
- [ ] Old v7 save still shows the authored value.

---

## 8. Current limitations

- Tag-based pools are scaffolded; `ItemRegistery.get_pool()` is a stub.
- The shop does not roll item stats.
- No item has `stat_rolls` yet; the Chestplate example is not authored.
- The bag is not saved, so bag item rolls are lost on reload.
- Explicit-table selection is biased by the shuffle bug in
  `ItemFactory.pick_room_items()`.
- The registry still ignores `.res`, does not sort paths, and keeps the first
  duplicate in filesystem order.
- `BaseRoom` warns on rooms with no loot config until `_spawn_room_loot()` gets
  an early return.

For the full current-state list, see [Inventory](../inventory.md) and
[Known problems](../known-problems.md).

*China #1*
