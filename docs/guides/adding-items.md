# Adding an item

This is an editor workflow for adding an item resource, placing it in the world,
and putting it in a loot table. It uses the existing `ItemData` / `EquipmentData`
classes, `ItemPickup` scene, and `RoomData.loot_table`; no new script is needed for
an item that only changes the working stats.

> **Scope:** this guide changes `.tres` resources and existing scenes through the
> Godot editor. Do not build a new item system, edit `WeaponData`, or write item
> effects while following it. Those paths are declared but not executed yet; see
> [Stats, items and weapons: the plan](../stats-plan.md).

---

## 1. Pick the item class

| Class | Use it for | Current state |
| --- | --- | --- |
| `ItemData` | A non-equippable collectible/quest item | Goes to the bag; there is no use, consume, or quest system |
| `EquipmentData` | Anything that occupies an equipment slot, including weapons and rings | The only class used by the current 12 items |
| `WeaponData` | A future weapon that defines its own attack | **Unused and unread**; do not use it for new content yet |

For a weapon today, create an `EquipmentData` with `equipment_slot_type = HAND`
and a `StatBonusStrategy` on `attack`. It will use the fixed swing, reach, and cooldown of the
player's `Weapon` component. Creating `WeaponData` will not change those values;
see [NP-014](../known-problems.md#np-014-weapondata-is-unused).

For a ring, use `EquipmentData` with `equipment_slot_type = RING_1` (value `6`).
The inventory accepts either ring value in either ring slot, so both rings can be
equipped. Existing ring resources use `6`.

---

## 2. Choose a unique ID

`id` is the permanent save key. It is a string, not an integer, although the
current resources use numeric strings.

Current IDs in use:

| ID | Item | Slot | Working bonuses |
| --- | --- | --- | --- |
| `1` | Sword | Hand | +1 attack |
| `2` | Axe | Hand | +2 attack |
| `3` | Hat | Head | +1 max health |
| `6` | Helmet | Head | +1 max health |
| `7` | Glasses | Head | +0.5 attack |
| `8` | Chestplate | Chest | +2 max health |
| `9` | Belt | Legs | +1 max health |
| `10` | Skirt | Legs | +2 move speed |
| `11` | Shoes | Shoes | +2 move speed |
| `12` | Boots | Shoes | +1 move speed |
| `13` | Bottle | Off-hand | +2 max health |
| `14` | Can | Off-hand | +20% attack speed, +50% attack velocity, crackle trail |
| `15` | Sword | Main hand | Weapon `sword_weapon` |
| `16` | Mace | Main hand | Weapon `mace_weapon` |

IDs `4` and `5` belonged to the deleted ring items; do not reuse them, so old
saves never load the wrong item. The next free ID is **`15`**. Check the boot log (`ItemRegistry: 12 items`) and
the folder before choosing.

Rules:

- never reuse an ID, even after deleting the item; old saves reference it;
- never leave `id` empty; the registry rejects it;
- keep IDs unique; a duplicate is rejected and the first file scanned wins,
  which is filesystem-dependent;
- `.res` items are ignored by the registry; save `.tres`.

See [NP-033](../known-problems.md#np-033-item-registry-ignores-res-and-keeps-the-first-duplicate-id)
and [NP-048](../known-problems.md#np-048-room-and-item-registry-order-is-filesystem-dependent).

---

## 3. Create the resource

### Recommended: duplicate a template

1. In the FileSystem dock, duplicate the closest existing resource:
   - hand item/weapon: `Resources/Items/Weapons/sword_item.tres`. A weapon is two
     files named after it: `<name>_item.tres` here (the item) and
     `Resources/Weapons/<name>_weapon.tres` (its `WeaponData`, set as the item's
     `weapon`). Weapon items use `WeaponItemData` and the main hand; a held
     item that is not a weapon uses `EquipmentData` and `OFF_HAND` (copy
     `Resources/Items/Held/01Bottle.tres`), see [Combat](../combat.md#weapons);
   - head armor: `Resources/Items/Armor/Head/02Helmet.tres`;
   - chest/legs/shoes: the matching armor resource;
2. Rename it with the folder's numbering pattern, for example
   `Resources/Items/Armor/Head/04Crown.tres`.
3. Open it and change every field listed in step 4, especially `id`.
4. Save with **Ctrl+S**.

Duplicating keeps the correct script class and gives you a known-good field
layout.

### From scratch

1. Right-click the target folder under `Resources/Items/`.
2. Choose **Create New → Resource…**.
3. Search for **EquipmentData** (or **ItemData** for a non-equippable item).
4. Save as `<NN><Name>.tres`.
5. Fill in the fields below.

Do not save the resource outside `Resources/Items/`. The registry only scans that
root, and a save restore by ID will not find an item elsewhere.

---

## 4. Fill in the fields

### All items

| Field | Required | Notes |
| --- | --- | --- |
| `id` | Yes | Unique, permanent, non-empty string. Next free is `15` |
| `item_name` | Yes | Shown in pickups, tooltips, and logs |
| `description` | Yes | Multiline tooltip text |
| `icon` | Recommended | `Texture2D` for the bag slot and tooltip; missing icon is blank |
| `model` | Recommended | `PackedScene` shown on the ground; missing model makes the pickup invisible |
| `is_stackable` | No | Default `false`. Only the two rings set `true` today |
| `max_stack_size` | No | Default `1`. Set above 1 only with `is_stackable = true` |
| `strategies` | No | What the item does. One `StatBonusStrategy` for its bonuses, see below |

A pickup with no `model` is still interactable: the `ItemPickup` scene has its
own interaction area and collision shape even when the visual holder is empty.

### EquipmentData only

| Field | Notes |
| --- | --- |
| `equipment_slot_type` | See the enum table below |

To give the item a bonus: in the Inspector, open `strategies`, add an element,
choose **New StatBonusStrategy**, then open it: every stat is listed, all at 0.
Set the ones the item changes and leave the rest at 0. One `StatBonusStrategy`
per item. The strategies are saved inside the item's `.tres`.

| `stat` | Effect |
| --- | --- |
| `max_health` | **Works**: adds to `stats.total.max_health` |
| `move_speed` | **Works**: adds to `stats.total.move_speed` |
| `attack` | **Works**: added to the weapon's damage |
| `attack_speed` | **Works**: percent; attacks come out more often (shorter cooldown) |
| `attack_velocity` | **Works**: flat m/s added to the weapon's travel speed; attacks travel faster. Not how often they come out |
| `attack_size` | **Works**: multiplies the weapon's attack size (1 = the weapon's own) |
| `defence` | Displayed only; not read by combat |
| `crit_chance` | Displayed only; not read by combat |
| `crit_multi` | Displayed only; not read by combat |
| `iframes` | Displayed only in item data; the stat-sheet row is hidden |
| `life_steal` | Displayed in tooltips only; not read by combat |
| `stance` | **Works**: damage shrugged off before a hit staggers; no stat-sheet row |
| `windup_time`, `recovery_time` | Existing stats; only the gargoyle reads them. Weapons hold their own |

`equipment_slot_type` values:

| Value | Slot |
| --- | --- |
| `0` | `NONE` (cannot equip) |
| `1` | `HAND`, the main hand: weapon items (`WeaponItemData`) only |
| `2` | `HEAD` |
| `3` | `CHEST` |
| `4` | `LEGS` |
| `5` | `SHOES` |
| `6` | `RING_1` |
| `7` | `RING_2` |
| `8` | `OFF_HAND`: held items that are not weapons |

Use `6` for rings. `_is_valid_slot_for_item()` treats both ring values as valid
for either ring slot, so a ring resource with `6` can occupy slot 1 or 2.

Rings are no longer items (see [Rings](../rings.md)). For a weapon, make a
`WeaponItemData` in `HAND` with its `weapon` set, see step 3. Anything else held
in a hand is `EquipmentData` in `OFF_HAND`.

### Attack strategies: the Can as a worked example

Stat bonuses change numbers. To change the attack itself (its look, or the
damage per hit), add an **attack strategy** to the same `strategies` list. The
Can (`Resources/Items/Held/02Can.tres`, off-hand) is the example item and has
two entries:

| Entry | What it does |
| --- | --- |
| `StatBonusStrategy`: `attack_speed` 20, `attack_velocity` 10, every other stat 0 | Attacks come out 20% more often and travel 10 m/s faster |
| `AttackTrailStrategy`, `trail_scene` = `Scenes/Dynamics/crackle_trail.tscn` | Every attack leaves a crackle trail in the attack's own colour |

How the trail works:

- `AttackTrailStrategy` (`Scripts/Strategies/attack_trail_strategy.gd`) extends
  `AttackStrategy`. Its `on_spawn(attack)` runs once per attack, after the weapon
  has set up the attack. It adds `trail_scene` to the level (`GameManager.spawn_parent`),
  `offset` (1 m up) above the attack's origin. It also sets the particles' colour to the swing's
  (`swing.modulate`, from the weapon's `attack_tint`) on a copy of the process
  material, so the trail always matches the attack.
- `crackle_trail.tscn` is a `GPUParticles3D` with the `AttackTrail` script
  (`Scripts/Effects/attack_trail.gd`). It follows the attack each physics frame.
  When the attack is gone it stops emitting, lets the last particles play out
  (`lifetime / speed_scale`) and frees itself, so the trail lingers after the
  attack. Being in the level, it is still freed on a room change. **Local Coords
  off** is what makes it a trail: particles stay where they were emitted while
  the attack moves on. Any other trail scene needs the same script on its root.
- The look is all in the scene, tuned in the Inspector:
  - draw pass: a `QuadMesh` (0.6 × 0.6 m) whose material shows
    `Assets/2D/Effects/crackle-Sheet.png` (8 frames of 32 × 32, white, so the
    colour tints it): unshaded, alpha, nearest filter, **Billboard: Particle
    Billboard**, **Particles Anim** H Frames 8, V Frames 1, Loop off, and
    **Vertex Color: Use as Albedo** on (so the process material's colour tints it);
  - process material: emission shape Sphere (radius 1.2 m, the spawn area),
    `initial_velocity` 1-2.5 in every direction with damping 1.5-3 (sparks burst
    out and slow down), `anim_speed` 1 (the 8 frames play once over each
    particle's life), no gravity. `color` is overwritten by the strategy;
  - node: `amount` 20 (`amount_ratio` 0.665), `lifetime` 0.88 s at
    `speed_scale` 1.9, **Local Coords off** (the particles stay where they were
    emitted, which is what makes a trail).

To make another attack effect: copy `crackle_trail.tscn`, change the texture
and frame count, and add a new `AttackTrailStrategy` pointing at it. For
something the existing strategies cannot do, write a new script that extends
`AttackStrategy` and overrides `on_spawn` (change the attack when it appears)
or `modify_hit_damage` (change the damage per hit). Strategies keep no state:
one `.tres` may be shared by many items, so anything that changes during one
attack belongs on the `Attack`.

### What the player actually gets

Four bonuses change player gameplay:

- `max_health` changes the HUD's bone count and the starting health on the
  next scene load;
- `move_speed` changes walking and dash speed;
- `attack` changes weapon damage;
- `stance` changes how much damage a character absorbs before a stagger.

Two important side effects:

- Changing max health does **not** heal; losing max health clamps current health. Equipping a
  +2 health item at full health shows two missing bones immediately. See
  [NP-031](../known-problems.md#np-031-changing-max-health-does-not-heal).
- Equipping a second item into an occupied slot requires a free bag slot for the
  old item. If the bag is full, the swap is rejected and the only feedback is in
  the hidden debug console.

See [NP-015](../known-problems.md#np-015-only-four-player-stats-affect-gameplay).

---

## 5. Make the item obtainable

Creating the `.tres` does not place it anywhere. Use one of the current paths.

### A. Hub pickup

The current hub has no free `ItemPickup` instances. To add a hand-placed pickup:

1. Open `Scenes/Levels/hub.tscn`.
2. Select the hub root or an appropriate dressing node.
3. Right-click → **Instantiate Child Scene…** and choose
   `Scenes/Items/item_pickup.tscn`.
4. Rename the instance, for example `CrownPickup`.
5. In the Inspector, assign `item_data` to the new resource.
6. Position it above the floor in an open area. The pickup root's origin is where
   the model appears; use the model's own transform or a wrapper scene if it needs
   scaling or rotation.
7. Save the scene and test in the full game.

`ItemPickup` auto-equips the item if a matching slot is free; otherwise it goes to
the bag. If the bag is full, the pickup is rejected and only the debug console
shows "Backpack full".

Any hand-placed hub pickup respawns when the hub scene is recreated. Do not add
free pickups unless that repeatable source is intended.

### B. Room loot table

1. Open the room's `RoomData` resource under `Resources/Rooms/`, for example
   `Resources/Rooms/Treasure/01Treasure.tres`.
2. Expand `loot_table`.
3. Add an array element and drag the item resource into it.
4. Save the resource.

Loot spawns when the room clears. The current treasure resource uses
`loot_mode = CHEST`, has all 12 item resources in `loot_table`, and offers three
distinct choices by default. The player chooses one item from the chest. Add the
new resource to that table to make it obtainable there.

For a room using `loot_mode = PICKUPS`, the scene needs `ItemSpawnMarkers` with
direct `Marker3D` children. `loot_count` is capped by the marker count. To spawn
more pickup-mode items:

1. Open the room scene.
2. Duplicate `ItemSpawnMarkers/ItemSpawn` so there is one marker per item.
3. Set `loot_count` on the `RoomData` to the number of markers you want to use.
4. Save both.

Pickup-mode selection is uniform **with replacement**: duplicates are possible,
and adding the same resource twice increases its chance. Chest mode filters
duplicate IDs from its offers. There is no weight field.

Any room with markers and a table can drop loot, not only the treasure room.
Combat rooms currently have empty tables.

### C. Shop

The hub shop is functional and spends saved `PlayerStats.cash`. To add an item:

1. Open `Resources/Shop/hub_stock.tres`.
2. Add a `ShopStockEntry` to `entries` and assign the item's `ItemData` resource.
3. Set `price`; leave `stock = -1` for unlimited stock or set a finite count.
4. Save the resource and test a purchase through the shopkeeper.

There is no generated `SHOP` room, and selling/upgrading are not implemented.
See [Inventory](../inventory.md#hub-shop) and the historical
[chest/shop runbook](shop-inventory-and-chest-loot.md) for background.

### D. Direct placement in a run room

Do not place an `ItemPickup` in a run-room scene for normal loot. Use
`ItemSpawnMarkers` and the room's `loot_table`. Hand-placed pickups are not tied to
the room clear, are cleared on room change by the `item_pickup` group, and make
the room's loot behaviour harder to reason about.

---

## 6. Test the item

1. Run the headless boot check:

   ```bash
   godot --headless --path . --quit-after 5
   ```

   The item count should increase by one:
   `ItemRegistry: 15 items` (14 before your item).

2. Start the full game from the main menu. Do not run the item scene alone.
3. Pick the item up with `E` and check:
   - the pickup model is visible and reachable;
   - the item lands in the correct slot or the bag;
   - the icon and name appear in the inventory;
   - the tooltip shows the expected values;
   - equipping changes the stat sheet and, for max health, move speed, attack,
     and stance, gameplay.
4. Save by quitting from the hub, relaunch, and confirm the item is restored by
   ID.
5. If the item is stackable, save a stack of 2+ and confirm the quantity is lost
   on load. This is expected; see
   [NP-017](../known-problems.md#np-017-save-omits-volatile-state-and-stack-data).

The bag has 16 slots. Rings stack to 9999; everything else defaults to one per
slot. Drag-and-drop only works bag-to-bag; use left click to equip/unequip and
right-click on a bag item to drop it. See
[NP-021](../known-problems.md#np-021-inventory-drag-and-drop-is-incomplete).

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
| Bonus has no gameplay effect | Only max health, move speed, attack, and stance are read |
| Item vanishes after reload | Save predates the item, ID changed, or the item is outside `Resources/Items/` |
| Stack count resets to 1 | Known save limitation; quantity is not stored |

---

## 7. Checklist

- [ ] Resource saved under `Resources/Items/` as `.tres`.
- [ ] `id` is new, non-empty, and recorded; next free was `15`.
- [ ] `item_name`, `description`, and `icon` set.
- [ ] `model` set or the pickup is deliberately invisible.
- [ ] Class is `EquipmentData` for anything equippable.
- [ ] `equipment_slot_type` matches the intended slot; rings use `6`.
- [ ] Only max health, move speed, attack, and stance bonuses are expected to work.
- [ ] Bonuses are one `StatBonusStrategy` in `strategies`, unaffected stats at 0.
- [ ] `is_stackable` / `max_stack_size` intentional; stack loss on save accepted.
- [ ] Item placed through a hub pickup, a room loot table, or both.
- [ ] Loot room has enough markers for the requested `loot_count`.
- [ ] Headless boot shows one more registered item.
- [ ] Full-game pickup, equip, tooltip, and save/reload test passed.

*China #1*
