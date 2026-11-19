# Inventory and items

The inventory is an implemented equipment-and-bag system with a working UI. It
supports seven equipment slots, a 16-slot bag, stacking, stat bonuses, tooltips,
left-click equip/unequip, right-click dropping from the bag, and ID-based save
restoration. It is not a complete item system: weapon resources do not drive
combat, item effects are never executed, most bonuses do nothing, and several
UI paths are unfinished.

This page covers item definitions, the manager, pickups, obtainability, and the
item catalogue. The screen layout and input details are in [UI](ui.md). The
future design is in [Stats roadmap](stats-plan.md): rings become hub purchases
with levels, run items are lost on death, hats stack in the head slot, other
slots replace and destroy, and identical items never merge.

---

## Item resource types

### `ItemData`

`Scripts/Resources/item_data.gd`, extends `Resource`.

| Field | Type | Purpose |
| --- | --- | --- |
| `id` | `String` | Unique save key |
| `item_name` | `String` | Display name |
| `description` | `String` (multiline) | Tooltip text |
| `model` | `PackedScene` | 3D model used by `ItemPickup` |
| `icon` | `Texture2D` | Inventory and tooltip icon |
| `is_stackable` | `bool` | Allows merging identical items |
| `max_stack_size` | `int` | Maximum quantity per stack |
| `strategies` | `Array[Strategy]` | What the item does while worn. Stat strategies work; attack strategies are not built yet |

### `EquipmentData`

`Scripts/Resources/equipment_data.gd`, extends `ItemData`.

| Field | Type | Purpose |
| --- | --- | --- |
| `equipment_slot_type` | `EquipmentSlot.Type` | Hand, Head, Chest, Legs, Shoes, Ring 1, Ring 2, or NONE |

Item bonuses are one `StatBonusStrategy` in `strategies`, embedded in the item's
`.tres`. It lists every stat, 0 for the ones the item leaves alone:

| `stat` | Gameplay |
| --- | --- |
| `max_health` | Added to the player's max health |
| `move_speed` | Added to move speed |
| `attack` | Added to weapon damage |
| `attack_speed` | Percent more attacks: shortens the weapon cooldown |
| `attack_velocity` | m/s added to attack travel speed (flat); not how often attacks come out |
| `attack_size` | Multiplies the weapon's attack size |
| `defence`, `crit_chance`, `crit_multi` | Displayed, not used |
| `iframes`, `life_steal` | Hidden in sheet, not used |
| `stance` | Works: damage shrugged off before a hit staggers; no sheet row |
| `windup_time`, `recovery_time` | Existing stats, but no sheet row; only the gargoyle reads them. Weapons hold their own |

`get_effective_stats()` returns the `StatBonusStrategy`'s stats that are not 0; the tooltip uses it. `get_slot_type_ord()` returns the enum value,
used for sorting.

### `WeaponData`

`Scripts/Items/Weapons/weapon_data.gd`. Since chunk W1 it extends `Resource`, not
`EquipmentData`: weapons are not inventory items. Each `Weapon` component reads
one, see [Combat](combat.md#weapons). Main hand items are `WeaponItemData`
(`Scripts/Resources/weapon_item_data.gd`, extends `EquipmentData`, adds `weapon`):
the Sword and Mace attack with their weapon while held.

### Slot rules

An item's `equipment_slot_type` decides its slot. `_is_valid_slot_for_item()`
allows only that slot (either ring slot for rings), and the main hand only for a
`WeaponItemData`. Equipping, picking up and **loading a save** all use it: a save
that puts an item in the wrong slot loads without it and logs a warning. Held items
that are not weapons (Bottle, Can) use `OFF_HAND`, appended last to
`EquipmentSlot.Type` so the other slot numbers in item files stay the same. Slots
are saved under their enum name (`HAND`, `OFF_HAND`), not their display name
("Main Hand", "Off-hand").

### Strategies

`Scripts/Strategies/`. `Strategy` is the shared base. `StatStrategy` has one hook,
`apply(sheet)`, called on the holder's `total` stat sheet every time it is rebuilt.
`StatBonusStrategy` is the generic one every current item uses: it adds `amount`
to one stat of the sheet. Attack strategies are not built yet. See the
[stats plan](stats-plan.md).

### `EquipmentSlot`

`Scripts/Resources/equipment_slot.gd` is an enum holder, not a resource:

| Value | Name | UI label |
| --- | --- | --- |
| 0 | `NONE` | — (not equippable) |
| 1 | `HAND` | Hand |
| 2 | `HEAD` | Head |
| 3 | `CHEST` | Chest |
| 4 | `LEGS` | Legs |
| 5 | `SHOES` | Shoes |
| 6 | `RING_1` | Ring |
| 7 | `RING_2` | Ring |

Ring items use `RING_1` in their resource but validate against either ring slot.
When left-clicking a ring, the panel picks Ring 1 if empty, then Ring 2, then
replaces Ring 1.

### `InventoryItem`

A runtime `RefCounted` wrapper:

| Field | Purpose |
| --- | --- |
| `data` | The `ItemData` resource |
| `quantity` | Stack size |
| `bonus_stats` | Per-instance affix bonuses (tooltip only) |
| `affixes` | Affix labels; blocks stacking when non-empty |
| `cooldown_until_ms` | Runtime cooldown timestamp |

`get_effective_stats()` merges the resource's `EquipmentData` bonuses with
`bonus_stats`. `is_equippable()` is true when the slot is not `NONE`.
`can_stack_with()` requires the same `data` object and empty affixes; it does
not compare `bonus_stats`.

---

## Item catalogue

There are **12** item resources under `Resources/Items/`. All are
`EquipmentData`; none is a `WeaponData`. IDs 4 and 5 were the Health Ring and
Attack Ring, deleted on 2026-11-16; rings are now `RingData`, bought in the
hub's ring shop and kept outside the inventory, see [Rings](rings.md).

| ID | Name | Slot | Bonuses | Stackable | Treasure chest | Hub shop |
| --- | --- | --- | --- | --- | --- | --- |
| 3 | Hat | Head | Max health +1, Defence +1 | No | Yes | Yes |
| 6 | Helmet | Head | Max health +1, Defence +2 | No | Yes | Yes |
| 7 | Glasses | Head | Attack +0.5, Crit chance +10 | No | Yes | **No** |
| 8 | Chestplate | Chest | Max health +2, Defence +3 | No | Yes | Yes |
| 9 | Belt | Legs | Max health +1, Defence +1 | No | Yes | Yes |
| 10 | Skirt | Legs | Move speed +2 | No | Yes | Yes |
| 11 | Shoes | Shoes | Move speed +2 | No | Yes | Yes |
| 12 | Boots | Shoes | Move speed +1, Defence +2 | No | Yes | Yes |
| 13 | Bottle | Off-hand | Max health +2, Life steal +0.1 | No | Yes | Yes |
| 14 | Can | Off-hand | Attack speed +20, Attack velocity +50, crackle trail (`AttackTrailStrategy`) | No | Yes | Yes |
| 15 | Sword | Main hand | None: weapon `sword_weapon` (damage 2) | No | **No** | Yes (wares shop, 4) |
| 16 | Mace | Main hand | None: weapon `mace_weapon` (damage 4, wide, slow) | No | **No** | Yes (wares shop, 6) |

The old Sword (id 1) and Axe (id 2) were removed on 2026-11-18. A save that still
holds either loads without it, with an unknown-id warning; the save format is
unchanged.

Only max health, move speed, attack, and stance affect player gameplay. Enemy
AI also reads its own windup and recovery times. The rest are stored and
displayed. See
[NP-015](known-problems.md#np-015-only-four-player-stats-affect-gameplay).

### Icons and models

Every item has an icon and a model reference. Several icons are Easter-egg images rather than item art:

- Sword uses `Berserk.jpg` (placeholder until weapon icons exist).
- Mace uses `MindBogglingEffects.png` (placeholder).
- Hat uses `Sombrero.jpg`.
- The other equipment uses files under `Assets/2D/UI/ItemIcons/`.

Models are used only for pickups; equipped items are never
attached to the player. See
[NP-035](known-problems.md#np-035-equipment-has-no-visible-model).

---

## Obtaining items

### Hub

The current hub has no free `ItemPickup` instances. It includes a chest prop, but
that instance has no offers configured and is decorative. Items are obtained
from room loot; you can still add a hand-placed pickup when authoring a scene.

### Treasure room

`Resources/Rooms/Treasure/01Treasure.tres` has a 12-item `loot_table` containing
all current item resources, including the Hat. Its
`loot_mode` is `CHEST`.

The treasure scene has one `ItemSpawnMarkers/ItemSpawn` marker. When the room
clears, `BaseRoom` spawns a `LootChest` there. `loot_choice_count` defaults to 3;
the chest offers up to three distinct items and gives the player one selected
item. `loot_count` is used for pickup-mode rooms, not this chest-mode room.

Loot offers are generated when the room clears. Combat, elite, and boss rooms
currently have empty loot tables.

### Rings

Rings are no longer items. They are bought, upgraded and equipped at the hub's
ring shop; see [Rings](rings.md). The old `RING_1` and `RING_2` equipment slots
are still in `EquipmentSlot` and the inventory panel, but stay empty.

### Hub shop

The shopkeeper (the "wares shop", shown only while the debug menu is open; see
[Rings](rings.md#5-the-hub-shops)) has a `ShopStock` resource at `Resources/Shop/hub_stock.tres`.
Interacting opens `ShopPanel`; the panel shows prices and stock, previews item
stats, checks cash and inventory capacity, grants the item, and saves after a
successful purchase. Most entries have unlimited stock; the stock field uses
`-1` for unlimited. The current stock includes 11 of the 12 item resources;
Glasses are only in the treasure chest table. There is no generated `SHOP` room.

### Drops

The player can right-click a **bag** item to drop it:

1. If the item is equipped, try to unequip it. If the bag is full, stop.
2. Remove it from storage.
3. Instantiate `item_pickup.tscn` in front of the player.
4. Set its `item_data` and add it to the current level (`GameManager.spawn_parent()`).

Dropping recreates the pickup from `ItemData`, so quantity, affixes, and
cooldowns are lost. Equipped items cannot be right-clicked in the gear slots
because those slots do not connect the secondary-click signal. Dropped pickups
are cleared on the next room change by `GameManager`'s `item_pickup` group sweep.

### Pickup flow

`ItemPickup._ready()`:

- creates `InventoryItem.new(item_data)` with quantity 1;
- uses `model_scene` if set, otherwise `item_data.model`;
- instantiates the model under `Model`.

`ItemPickup.on_interact()`:

1. Ignores an already-taken or data-less pickup.
2. Finds the player's `InventoryManager`.
3. Calls `add_item()`.
4. If the bag is full, logs and leaves the pickup in the world.
5. If the item ended up in storage, calls `equip_to_free_slot()`.
6. Marks itself taken and frees itself.

Auto-equip means the first sword, helmet, shoes, and so on go straight onto the
character if their slot is empty. Rings would equip to Ring 1 or Ring 2 if they
were obtainable. A stacked item merges into an existing stack and is not
auto-equipped.

---

## `InventoryManager`

`Scripts/Managers/inventory_manager.gd` is a `Node` child of the player.

### Storage

- `max_storage_slots = 16`.
- `storage` is an `Array[InventoryItem]` resized to 16 on ready.
- Empty slots are `null`.
- `equipment` is a dictionary keyed by `EquipmentSlot.Type` with seven slots:
  Hand, Head, Chest, Legs, Shoes, Ring 1, Ring 2.

The bag is not resizable in normal play.

### Adding

`add_item(item)`:

1. Returns false for null.
2. Tries `_add_to_existing_stack()`.
3. Returns false if storage is full.
4. Places the item in the first null slot.
5. Emits `stats_changed` on success.

**Important:** `add_item()` returning false does not emit
`inventory_rejected`. Only pickups and the UI produce a message, and only to
`DebugUI`.

Stacking rules:

- only if the incoming `ItemData.is_stackable` is true;
- same `data` object;
- neither stack has affixes;
- combined quantity must not exceed `max_stack_size`;
- a stack can merge into an equipped stack as well as a stored one.

The stacking implementation is a placeholder and is removed by the
[stats plan](stats-plan.md): identical items never merge, hats stack as separate
entries in the head slot, and rings get levels outside the inventory.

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

`equip_to_free_slot(item)` iterates the equipment dictionary in insertion order
and equips into the first empty valid slot. This is what makes pickups
auto-equip.

### Unequipping

`unequip_slot(slot)`:

- returns false for an empty slot;
- finds the first empty bag slot and moves the item there;
- emits `stats_changed` on success;
- emits `inventory_rejected("Backpack full!")` on failure.

There is no drop-to-ground fallback for a full bag.

### Removing and moving

- `remove_item(item)` removes an item from **storage only** and emits
  `stats_changed`. It does not unequip.
- `move(from, to)` moves a storage item into another index, overwriting the
  destination. It is not used by the current UI.
- `exchange(container, a, b)` swaps two entries. If the items are stackable and
  compatible, it merges the source into the destination instead. It returns
  `null` when the source is fully consumed, otherwise the remaining source item.
  It does not emit `stats_changed`; the caller refreshes.
- `sort_in_place(mode)` exists and supports TYPE/NAME, but no UI calls it. The
  Sort button is hidden.

### Bonuses

The player's `StatsComponent` (`Scripts/Components/stats_component.gd`, reached as
`player.stats`) holds every strategy applying to it, each tagged with its source and a group.
On `stats_changed` the player syncs it with what is worn:

- an item no longer worn is removed with `remove_source(item)`;
- a newly worn item is added with
  `add_source(item, item.data.strategies, StatsComponent.Group.RUN)`, after
  everything already held, so strategies apply in equip order.

Changing the component does not touch the stats. The player rebuilds once at
the end of the sync with `stats.rebuild()`: `stats.base` is copied into `stats.total`
and each stat strategy runs on it in order. Current health is then clamped to the new max health.
Rebuilding once means swapping one max health item for another does not clamp
health to the lower max in between.

The source is the `InventoryItem`, so two identical items are two sources. A
stack with `quantity` above 1 counts once; stacking is removed in the next step
of the [stats plan](stats-plan.md). `InventoryItem.bonus_stats` (affixes) is still
tooltip-only.

### Saving IDs

- `export_equipped_ids()` returns an 8-entry `Array[String]` indexed by slot
  enum. Empty slots are `""`.
- `export_storage_ids()` returns one ID per storage slot, including empty
  strings.
- `restore_from_ids(equipped, stored)` clears the inventory, resizes storage to
  `max(16, stored.size())`, looks up each ID in `ItemRegistery`, and creates
  fresh `InventoryItem`s with quantity 1.

Restoration validates equipment slot types and skips invalid or unknown items
with a warning. It cannot restore quantities, affixes, bonus stats, or
cooldowns. See
[NP-017](known-problems.md#np-017-save-omits-volatile-state-and-stack-data) and
[NP-022](known-problems.md#np-022-a-restore-can-create-invisible-bag-slots).

---

## The item registry

`ItemRegistery` is an autoload (the misspelling is part of the project):

- recursively scans `res://Resources/Items/` at startup;
- loads every `.tres` file;
- registers resources that are `ItemData`, keyed by `id`;
- warns on empty IDs and duplicates;
- keeps the **first** duplicate and ignores later ones;
- ignores `.res` files entirely;
- prints `ItemRegistry: 12 items` at the current commit.

Consequences:

- an item resource saved outside `Resources/Items/` is not registered;
- an item with a duplicate ID may be replaced by whichever file is scanned
  first, which is filesystem-order dependent;
- a `.res` item is invisible to the registry and cannot be restored from a save;
- renaming an ID breaks existing saves.

See [NP-033](known-problems.md#np-033-item-registry-ignores-res-and-keeps-the-first-duplicate-id).

---

## Editor workflow

For a step-by-step editor-only workflow, see [Adding an item](guides/adding-items.md).
It covers duplicating a resource, choosing a type and slot, creating an icon and
model, making the item obtainable, and testing the save round trip.

---

## Known inventory limitations

- Weapons are sold in the wares shop as Hand items until the weapon shop exists.
- Item effects are inert; affixes are display-only.
- Seven of ten bonuses have no gameplay effect.
- The hub has no free pickups; its item source is the stock-backed shop.
- The treasure room offers three choices from the 12-item table; the player
  claims one item.
- Stack quantities, affixes, and cooldowns are not saved.
- A restore can create bag slots with no UI.
- Drag/drop only works between bag slots.
- Inventory errors appear only in the hidden debug console.
- Equipped items have no visible model.
- Sort, loadout, and cooldown UI are dead.
- The hub shop supports buying from configured stock and spends saved cash; there
  is no selling or item-upgrade path, and no generated `SHOP` room.

The complete register is in [Known problems](known-problems.md).

*China #1*
