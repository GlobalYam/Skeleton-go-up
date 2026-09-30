# Inventory & equipment

The inventory/equipment layer is **half built**. The data model is sound, the
manager has working equip/unequip logic, and one real item resource exists — but
nothing puts items into the backpack, nothing connects the equipment to player
stats, and nothing is saved.

This document covers what exists, what is missing, and an ordered plan to finish
it. For the specific missing link between equipment and the stat block, see
**[Wiring `update_equipment_bonuses()`](equipment-bonuses.md)**.

Everything marked **verified** was confirmed by running Godot 4.7.2 headlessly.

---

## What exists

| File | Class | Role |
| --- | --- | --- |
| `Scripts/Resources/item_data.gd` | `ItemData` | Base item: identity, presentation, stacking |
| `Scripts/Resources/equipment_data.gd` | `EquipmentData` | `ItemData` + slot type + nine stat bonuses |
| `Scripts/Resources/equipment_slot.gd` | `EquipmentSlot` | An enum of eight slot types. **Not** a `Resource` |
| `Scripts/Managers/inventory_manager.gd` | `InventoryManager` | Storage array + equipped-slot dictionary |
| `Resources/Items/Weapons/sword.tres` | `EquipmentData` | The one real item |
| `Scenes/Items/Weapons/01_sword.tscn` | — | The sword's world model |

### ItemData

```gdscript
class_name ItemData
extends Resource

@export var id: String = ""              # Unique ID for saving
@export var name: String = ""
@export_multiline var description: String = ""
@export var model: PackedScene
@export var icon: Texture2D
@export var is_stackable: bool = false
@export var max_stack_size: int = 1
```

`id` exists specifically for saving — see
[Persistence](#6-persistence). `model` was added in `a38d196` so an item resource
can point at its own world model.

**`name` shadows a well-known engine property.** `Resource` does not declare
`name` today (only `Node` does), so it parses and works — but any code that later
treats an `ItemData` as a node, or passes it somewhere expecting `Object.name`,
will be surprised. `display_name` would be safer. Renaming is a data-file change
(`sword.tres` sets `name = "sword"`), so it is cheap to do now and expensive later.

### EquipmentData

```gdscript
class_name EquipmentData
extends ItemData

@export var equipment_slot_type: EquipmentSlot.Type = EquipmentSlot.Type.NONE

@export var bonus_max_health: float = 0.0
@export var bonus_move_speed: float = 0.0
@export var bonus_attack: float = 0.0
@export var bonus_attack_speed: float = 0.0
@export var bonus_attack_size: float = 0.0
@export var bonus_defence: float = 0.0
@export var bonus_crit_chance: float = 0.0
@export var bonus_crit_multi: float = 0.0
@export var bonus_iframes: int = 0
```

**All nine bonus names match `PlayerStats` exactly.** This is the single most
important fact about the layer and it was only fixed in `a38d196` — earlier
versions had seven differently-named fields including a `bonus_health` that
nothing read and a `bonus_stamina` that had no counterpart, which made
`update_equipment_bonuses()` throw on the first item.

**Verified** — `update_equipment_bonuses()` runs clean against the real sword:

```
sword slot_type=1 atk=10.0 atk_spd=1.0
bonus_attack=10.0  bonus_attack_speed=1.0
total_attack=11.0   total_attack_speed=11.0
```

One type inconsistency remains: `bonus_iframes` is `int` here and `int` on
`PlayerStats`, but `PlayerStats.total_iframes` is `float`. Harmless today; a
latent bug when i-frames are frame counts.

### EquipmentSlot

```gdscript
class_name EquipmentSlot
enum Type {
    NONE,
    HAND,
    HEAD,
    CHEST,
    LEGS,
    SHOES,
    RING_1,
    RING_2
}
```

A bare `class_name` with an enum, so it implicitly `extends RefCounted`. That is
a legitimate Godot pattern for a type namespace, but two consequences: it cannot
be edited as an `Object`-typed export, and it will not serialise on its own — which
is why `equipment` has to be a `Dictionary` rather than an array of typed slots.

`NONE` (0) is the default for a plain item that is not equipment. **Verified**:
an item with `equipment_slot_type = NONE` cannot be equipped into any slot, and
the `equipment` dictionary never gains a key `0` as a result.

### InventoryManager

```gdscript
class_name InventoryManager
extends Node

signal stats_changed

@export var max_storage_slots: int = 20
var storage: Array[ItemData] = []

var equipment: Dictionary = {
    EquipmentSlot.Type.HAND: null,
    EquipmentSlot.Type.HEAD: null,
    EquipmentSlot.Type.CHEST: null,
    EquipmentSlot.Type.LEGS: null,
    EquipmentSlot.Type.SHOES: null,
    EquipmentSlot.Type.RING_1: null,
    EquipmentSlot.Type.RING_2: null,
}
```

It **is** instantiated — as a plain child node of the player in
`skellington.tscn`, not as an autoload. So there is exactly one per player, and it
dies with the player.

`_ready()` pads `storage` to `max_storage_slots` with nulls. That padding is load-
bearing: `Array[ItemData].find(null)` returns `-1` on an empty array but a real
index on a padded one. **Verified.**

> The fields were renamed between commits: `max_inventory_slots` →
> `max_storage_slots`, and `inventory: Array[ItemData]` → `storage`. Older
> documentation still refers to `inventory`.

#### Methods

| Method | Behaviour |
| --- | --- |
| `equip_item(item, target_slot) -> bool` | Validates the slot, assigns, emits `stats_changed` |
| `unequip_slot(slot) -> bool` | Moves the item to the first empty storage slot, emits `stats_changed` |
| `_is_valid_slot_for_item(item, slot) -> bool` | Exact match, except rings fit either ring slot |
| `_unequip_to_storage(slot) -> bool` | The storage mechanics; returns `false` if storage is full |
| `get_total_stat_bonuses()` | **Dead stub.** Builds a dictionary, returns `null` |

**Verified** full method list — there is **nothing** for adding, removing, moving
or dropping items. `storage` can only ever be written by `unequip_slot()`.

#### What works

```gdscript
equip_item(hand_sword, EquipmentSlot.Type.HAND)   # -> true
equip_item(ring,     EquipmentSlot.Type.RING_2)   # -> true  (rings cross-fit)
equip_item(ring,     EquipmentSlot.Type.CHEST)    # -> false (wrong slot)
equip_item(none_item, EquipmentSlot.Type.HAND)    # -> false (NONE fits nothing)
unequip_slot(EquipmentSlot.Type.RING_1)          # -> true, lands at storage[0]
unequip_slot(EquipmentSlot.Type.RING_2)          # -> false (already empty)
```

#### What does not

**`equip_item()` silently destroys whatever was in the target slot.** It
overwrites without returning the displaced item to storage and without warning.

**Verified** — equip `a` into `RING_1`, then `b` into `RING_1`: both return
`true`, `RING_1` ends up holding `b`, and `a` is **not in storage**. It is gone.

This is the worst bug in the layer, because it is silent and unrecoverable.

**`equip_item()` does not remove the item from `storage`.** **Verified:** after
equipping, `storage.has(item)` is `false` — because `equip_item` never touched
storage, not because it moved the item. So a pickup-and-equip flow must remove the
item itself, and if it does not, the item exists in both places.

**`unequip_slot()` fails cleanly when storage is full.** It returns `false` and
the item stays equipped. **Verified.** Correct behaviour, but there is no signal
for "you cannot unequip that right now", so a UI will appear to do nothing.

**`stats_changed` is emitted and nothing listens.** **Verified:** equipping and
then unequipping leaves `PlayerStats.total_attack` untouched. See
[Wiring `update_equipment_bonuses()`](equipment-bonuses.md).

**`get_total_stat_bonuses()` returns `null`.** **Verified.** It builds a
dictionary of nine string keys and falls off the end of the function.

```gdscript
func get_total_stat_bonuses():
    var totals = {
        "bonus_max_health": 0.0,
        # ... eight more ...
        "bonus_iframes": 0.0,
    }
    # <-- no return, no accumulation
```

It is now **redundant**: `PlayerStats.update_equipment_bonuses()` does exactly
this job, with real types instead of string keys. Delete it rather than finishing
it. See [P16](known-problems.md#p16--get_total_stat_bonuses-is-a-redundant-dead-stub).

### The sword

`Resources/Items/Weapons/sword.tres`:

```ini
[gd_resource type="Resource" script_class="EquipmentData" format=3 uid="uid://c75cr6vu1gi5j"]

[resource]
script = ExtResource("equipment_data.gd")
equipment_slot_type = 1          # EquipmentSlot.Type.HAND
bonus_attack = 10.0
bonus_attack_speed = 1.0
id = "01sword"
name = "sword"
description = "A simple sword that has served many adventurers well"
model = ExtResource("01_sword.tscn")
```

This is the pattern to copy for new items: a stable `id`, a display `name`, a
description, a slot, bonuses, and a model.

It has **no `icon`**, and `Resources/Items/Weapons/` has no icon assets — so an
inventory UI has nothing to draw yet. See [UI layer](#7-ui-layer).

`Scenes/Items/Weapons/01_sword.tscn` is a bare `Node3D` with a single instanced
KayKit `sword_A.gltf` child:

```
01Sword (Node3D)
└── sword_A2 (sword_A.gltf instance)
```

No collision shape, no socket or `Marker3D` for the grip, no import preset that
would make it a weapon in its own right. When you add the visual side, add a
`Marker3D` the player can parent the model to, so equipping does not require the
model to live at the origin.

### The four-container problem

Four separate places hold "the player's stuff". Only one of them is saved, and
nothing copies between them.

| Container | Type | Saved? | Used by |
| --- | --- | --- | --- |
| `Player.inventory` | `Array[EquipmentData]` | no | **nothing** — dead field |
| `PlayerStats.inventory` | `Array[EquipmentData]` | **yes** (`@export`) | nothing — never written |
| `InventoryManager.storage` | `Array[ItemData]` | no | `unequip_slot` only |
| `InventoryManager.equipment` | `Dictionary` (7 slots) | no | `equip_item`, `unequip_slot` |

**Pick one before adding any item.** The obvious answer is `InventoryManager` for
both containers — it is the only one with behaviour — and then persist it
explicitly. `Player.inventory` should be deleted outright.

`PlayerStats.inventory` is the awkward one: it *is* serialised, which makes it
tempting to use as the save representation. But a save format should not be the
runtime model — see [Persistence](#6-persistence).

---

## Finishing the inventory system

Ordered cheapest-value-first. Steps 1–3 are the minimum to make equipment mean
something; steps 4–7 make it a system.

### 1. Delete the dead code

Three deletions, no risk:

- `InventoryManager.get_total_stat_bonuses()` — redundant with
  `PlayerStats.update_equipment_bonuses()`.
- `Player.inventory` — a never-read third copy.
- The two debug lines in the player's interact handler that mutate
  `base_max_health` — unrelated to inventory but they corrupt save data.

### 2. Stop `equip_item()` from destroying items

Give it a displacement path and make the caller explicit about what happens to
the outgoing item. The minimal correct version:

```gdscript
func equip_item(item: EquipmentData, target_slot: EquipmentSlot.Type) -> bool:
    if item == null:
        return false
    if not _is_valid_slot_for_item(item, target_slot):
        return false

    var previous := equipment[target_slot] as EquipmentData
    # Take the item out of storage first so it cannot be in two places.
    storage.erase(item)
    equipment[target_slot] = item

    if previous and previous != item:
        if not add_item(previous):
            equipment[target_slot] = previous   # roll back, do not lose it
            storage.erase(item)
            return false

    stats_changed.emit()
    return true
```

This needs `add_item()` from step 3, which is why the order matters. Note the
rollback: an equip that cannot store the displaced item fails cleanly rather than
eating it.

### 3. Add `add_item()` / `remove_item()` — the missing backpack API

**This is the core gap.** Without it, `storage` is unreachable: the only writer is
`unequip_slot()`, so the backpack can only ever contain items the player was
already wearing. There is no way to pick anything up.

```gdscript
func add_item(item: ItemData) -> bool:
    if item == null:
        return false

    # Try to merge into an existing stack.
    if item.is_stackable:
        for i in storage.size():
            var existing := storage[i] as ItemData
            if existing == null or existing.id != item.id:
                continue
            if existing.max_stack_size <= _stack_size(existing):
                continue
            # A full stack of a stackable item cannot be partially filled;
            # fall through to a fresh slot.
            if _stack_size(existing) + 1 <= existing.max_stack_size:
                _set_stack_size(existing, _stack_size(existing) + 1)
                return true

    var empty_index := storage.find(null)
    if empty_index == -1:
        return false
    storage[empty_index] = item
    return true

func remove_item(item: ItemData, count: int = 1) -> bool:
    ...
```

Decide up front whether stacks are **counted** or **duplicated**:

- **Counted** — one `ItemData` instance per stack, quantity stored alongside. Needs
  either a `quantity` field on `ItemData` or a parallel array. This is what
  `is_stackable` and `max_stack_size` imply, and it keeps the save file small.
- **Duplicated** — N instances in N slots. Simpler, and needs no new fields, but
  `max_stack_size` becomes meaningless and the save file grows linearly.

The existing two fields lean strongly toward counted. Whatever you pick, add a
`_stack_size()` / `_set_stack_size()` pair rather than leaving it implicit.

### 4. Wire the bonuses to the stats

Full guide in **[Wiring `update_equipment_bonuses()`](equipment-bonuses.md)**. The
short version:

```gdscript
# inventory_manager.gd
func get_equipped_items() -> Array[EquipmentData]:
    var equipped: Array[EquipmentData] = []
    for slot in equipment:
        var item := equipment[slot] as EquipmentData
        if item:
            equipped.append(item)
    return equipped

func apply_equipment_bonuses(stats: PlayerStats) -> void:
    if stats:
        stats.update_equipment_bonuses(get_equipped_items())
```

```gdscript
# player_script.gd
func _ready() -> void:
    pause_menu = get_tree().get_first_node_in_group("pause_menu")
    inventory.stats_changed.connect(_on_inventory_changed)
    SaveManager.load_game(1)
    _on_inventory_changed()      # last: load_game may have replaced player_stats

func _on_inventory_changed() -> void:
    inventory.apply_equipment_bonuses(player_stats)
```

Do **not** pass `equipment.values()` to `update_equipment_bonuses()` — it is a
hard type error, verified.

### 5. Give items a way into the world

A pickup needs three things that do not exist yet:

- **A world representation of an item.** `01_sword.tscn` is a model. A pickup is
  a `Node3D` with a model, an `InteractComponent`, and a reference to the
  `ItemData` it grants. Put it in `Scenes/Items/Pickups/` or give
  `ItemData` a `world_scene` export alongside `model`.
- **A way to reach the player's inventory.** Either an `add_item()` call on the
  pickup, or a signal the inventory listens for. Pick one; do not have both.
- **A place to drop them.** Rooms have no spawn-point list for items. `BaseRoom`
  has `DoorSpawnMarkers` and a `SpawnPoint`; an item spawn list would be the
  natural sibling.

Then give the rooms something to spawn. `RoomData` has `reward_icon` and nothing
else — a `loot_table: Array[ItemData]` or `possible_loot` would let the run
generator place items without editing each room scene by hand.

The `Shopkeeper` already has six placeholder dialogue lines and a `RoomType.SHOP`
enum value with no rooms behind it. A shop is the other natural item source, and
the inventory it would sell is a natural extension of `add_item()` /
`remove_item()` with a price.

### 6. Persistence

**Nothing about equipment is saved today**, and this is a format decision, not an
oversight.

- `InventoryManager.storage` and `.equipment` are **plain variables, not
  `@export`ed**, so Godot never serialises them.
- `PlayerStats.inventory` **is** `@export`ed and therefore *would* be written — but
  nothing ever populates it, so it is always `[]`.
- `InventoryManager` is a **child of the player**, and the save bridge
  (`populate_save_data` / `load_from_save_data`) is commented out on both sides
  anyway. See [P3](known-problems.md#p3--the-save-system-never-writes-player-stats).

**Verified** that the mechanism does work when a typed array is populated:

```ini
[sub_resource type="Resource" id="Resource_s0wt8"]
script = ExtResource("player_stats.gd")
base_attack = 3.0
inventory = Array[ExtResource("equipment_data.gd")]([ExtResource("sword.tres")])
```

Item resources serialise as **`ext_resource` path references**, not embedded
copies. That is the right behaviour — it means `Resources/Items/Weapons/sword.tres`
stays the single source of truth and a rebalance propagates to every save.

The consequence to plan for: **moving or renaming an item `.tres` breaks every
save that referenced it.** `ItemData.id` exists for exactly this reason. Either
serialise the `id` and resolve it against a registry at load time, or accept the
path coupling and document it. The `id` route is more work and much more robust;
if you take it, the resolution step is:

```gdscript
func item_from_id(id: String) -> ItemData:
    return ITEM_REGISTRY.get(id, null)   # built once by scanning Resources/Items
```

Finally, `equipment` is a `Dictionary` keyed by enum ints. It will not serialise as
itself. Flatten it into a save-friendly shape — a `Dictionary` of
`slot -> item_id`, or a plain `Array` in slot order — and rebuild it on load.

### 7. UI layer

There is none. `GameUI` is the natural host and already has show/hide helpers and a
typewriter tween to copy.

Minimum viable inventory screen:

- A grid of `storage` slots showing `icon` (or the model's thumbnail) and a stack
  count.
- A row of the seven equipment slots, showing what is worn.
- Drag-to-equip, or click-to-select then click-a-slot.
- A tooltip with `name`, `description`, and **the actual stat deltas** — which
  means calling `update_equipment_bonuses()` with hypothetical contents, or
  computing the delta directly. This is the clearest payoff of wiring the bonuses
  up: without it the screen has nothing to show.
- Wire it to `PlayerStats.stats_changed` so it updates on equip, unequip, and
  `base_*` upgrades alike.

**There are no item icons in the project.** `ItemData.icon` exists and
`Assets/KayKit Weapons/gltf/weapons_bits_texture.png` is a plausible atlas
source, but nothing imports or slices it. That is a prerequisite task.

### 8. Stacking, sorting and the remaining `ItemData` fields

- `is_stackable` / `max_stack_size` are declared and unused.
- `icon` is declared and unused.
- `description` is declared, set on the sword, and never displayed.
- There is no sort or filter order for `storage`; it is insertion order.

---

## Where to put new items

| Kind | Where |
| --- | --- |
| Equipment resource | `Resources/Items/<Category>/<name>.tres` |
| Equipment world model | `Scenes/Items/<Category>/<n>_<name>.tscn` |
| Pickup scene | `Scenes/Items/Pickups/` (does not exist yet) |
| Icon | needs a home; nothing exists |

`sword.tres` uses `equipment_slot_type = 1` (the raw enum value) rather than
`EquipmentSlot.Type.HAND`. Both work, but the named form is far more readable and
survives someone reordering the enum.

---

## Checklist

- [ ] Delete `get_total_stat_bonuses()`, `Player.inventory`, the debug health mutation
- [ ] Add `add_item()` / `remove_item()`; decide counted vs duplicated stacks
- [ ] Make `equip_item()` displace safely and roll back on failure
- [ ] Connect `stats_changed` → `update_equipment_bonuses()` on the player
- [ ] Recompute bonuses after any load or `duplicate()`
- [ ] Add a pickup scene and a way for rooms to place items
- [ ] Decide the save shape (`id` registry vs path coupling); flatten `equipment`
- [ ] Restore the save bridge so any of it is written at all
- [ ] Add icons, then the inventory UI
- [ ] Use the sword as the template; `total_attack` should read `11.0` when worn

The last line is the acceptance test. When the sword is in `HAND` and
`PlayerStats.total_attack` reads `11.0` (base `1.0` + bonus `10.0`), the layer is
wired. Everything above that line is about making the sword obtainable, saveable
and visible.
