# Finishing the inventory system

The inventory and equipment layer is **wired but empty**. The data model is
sound, `equip_item()` / `unequip_slot()` work, and equipment bonuses now reach
`PlayerStats` — but the backpack is unreachable, nothing can be picked up,
nothing is saved, and there is no screen to look at any of it.

This document is the guide to finishing it: what exists, what is actually broken
today, and an ordered plan with code. It is a **plan, not a description** —
nothing here has been applied.

Everything marked **verified** was confirmed by running Godot 4.7.2 headlessly
against the working tree.

---

## Where the layer got to

Two commits landed the two pieces that were previously only plans:

| Commit | What it added |
| --- | --- |
| `5659325` | `get_equipped_items()` / `apply_equipment_bonuses()` on `InventoryManager`, the `killed` → `on_enemy_killed` connection in `BaseRoom`, `GameData` wiring, `add_item()` |
| `01bbb2b` | `Player._on_inventory_changed()`, the save bridge restored, `SaveGame.CURRENT_VERSION` = 4, `storage` / `equipment` made `@export`, `get_total_stat_bonuses()` deleted |

So the old two failure modes are gone: **equipping a sword really does raise
`total_attack` to `11.0`**, and `equip_item()` no longer destroys the item it
displaces. What is left is everything downstream of "the player has an item".

| | State |
| --- | --- |
| Item data model (`ItemData` / `EquipmentData` / `EquipmentSlot`) | ✅ sound |
| `equip_item()` / `unequip_slot()` slot validation | ✅ works |
| Equipment → `PlayerStats` bonuses | ✅ works, idempotent |
| Displaced items survive | ✅ fixed |
| Backpack reachable from gameplay | ❌ no pickup path, `add_item()` bypasses its own slots |
| Capacity enforced | ❌ `max_storage_slots` is decorative |
| Equipment saved | ❌ nothing writes it |
| Inventory UI | ❌ does not exist |
| Item icons | ❌ none in the project |

---

## What exists

| File | Class | Role |
| --- | --- | --- |
| `Scripts/Resources/item_data.gd` | `ItemData` | Base item: identity, presentation, stacking |
| `Scripts/Resources/equipment_data.gd` | `EquipmentData` | `ItemData` + slot type + ten stat bonuses |
| `Scripts/Resources/equipment_slot.gd` | `EquipmentSlot` | An enum of eight slot types. **Not** a `Resource` |
| `Scripts/Managers/inventory_manager.gd` | `InventoryManager` | Storage array + equipped-slot dictionary |
| `Resources/Items/Weapons/sword.tres` | `EquipmentData` | The one real item |
| `Scenes/Items/Weapons/01_sword.tscn` | — | The sword's world model |

`InventoryManager` **is** instantiated — as a plain child node of the player in
`skellington.tscn`, not as an autoload. So there is exactly one per player, and
it dies with the player. `Player` reaches it as `@onready var inventory:
InventoryManager = $InventoryManager`.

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

`id` exists specifically for saving. `model` was added in `a38d196` so an item
resource can point at its own world model.

**`name` shadows a well-known engine property.** `Resource` does not declare
`name` today (only `Node` does), so it parses and works — but any code that later
treats an `ItemData` as a node, or passes it somewhere expecting `Object.name`,
will be surprised. `display_name` would be safer. Renaming is a data-file change
(`sword.tres` sets `name = "sword"`), so it is cheap now and expensive later.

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
@export var bonus_life_steal: float = 0.0
```

**All ten bonus names match `PlayerStats` exactly.** `life_steal` was added in
`5659325` and there are now **ten** stats, not nine. Keep this true: it is the
only reason `update_equipment_bonuses()` works at all. It takes three edits to
add an eleventh stat — `PlayerStats` (three layers), `EquipmentData` (one
export), and `update_equipment_bonuses()` (one line) — and **all three, or the
accumulation throws.**

**Verified** — `update_equipment_bonuses()` runs clean against the real sword:

```
after equip sword: bonus_attack=10.0  total_attack=11.0  total_attack_speed=11.0
```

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
be edited as an `Object`-typed export, and it will not serialise on its own —
which is why `equipment` has to be a `Dictionary` rather than an array of typed
slots.

`NONE` (0) is the default for a plain item that is not equipment. **Verified:**
an item with `equipment_slot_type = NONE` cannot be equipped into any slot.

### InventoryManager, as it actually is

```gdscript
class_name InventoryManager
extends Node

signal stats_changed

@onready var player: Player = get_tree().get_first_node_in_group("player")
@onready var player_stats: PlayerStats = player.player_stats

@export var max_storage_slots: int = 20
@export var storage: Array[ItemData] = []

@export var equipment: Dictionary = {
    EquipmentSlot.Type.HAND: null,
    EquipmentSlot.Type.HEAD: null,
    EquipmentSlot.Type.CHEST: null,
    EquipmentSlot.Type.LEGS: null,
    EquipmentSlot.Type.SHOES: null,
    EquipmentSlot.Type.RING_1: null,
    EquipmentSlot.Type.RING_2: null,
}

func _ready() -> void:
    storage.resize(max_storage_slots)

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

func equip_item(item: EquipmentData, target_slot: EquipmentSlot.Type) -> bool:
    if not _is_valid_slot_for_item(item, target_slot):
        return false
    if equipment[target_slot] != null:
        storage.append(equipment[target_slot])
    equipment[target_slot] = item
    stats_changed.emit()
    return true

func unequip_slot(slot: EquipmentSlot.Type) -> bool:
    if equipment.get(slot) == null:
        return false
    if _unequip_to_storage(slot):
        stats_changed.emit()
        return true
    return false

func add_item(item: ItemData):
    if item:
        storage.append(item)
```

That is the whole file. **Verified** public method list: `get_equipped_items`,
`apply_equipment_bonuses`, `equip_item`, `unequip_slot`, `add_item`. There is no
`remove_item`, no `has_item`, no `drop`, no `move`.

### What works

```gdscript
equip_item(hand_sword, EquipmentSlot.Type.HAND)   # -> true
equip_item(ring,     EquipmentSlot.Type.RING_2)   # -> true  (rings cross-fit)
equip_item(ring,     EquipmentSlot.Type.CHEST)    # -> false (wrong slot)
equip_item(sword,    99)                          # -> false (bad slot number)
unequip_slot(EquipmentSlot.Type.RING_2)          # -> false (already empty)
unequip_slot(99)                                  # -> false (bad slot number)
```

**Displacement works.** **Verified:** equip `a` into `RING_1`, then `b` into
`RING_1` — both return `true`, `RING_1` ends up holding `b`, and `a` **is** in
storage. The silent item-destroyer that used to live here is fixed.

**`unequip_slot()` fails cleanly when storage is full.** **Verified:** with all
20 slots occupied, `unequip_slot(RING_1)` returns `false` and the item stays
equipped. Correct behaviour — but there is no signal for "you cannot unequip that
right now", so a UI will appear to do nothing.

### The wiring to stats

This part is done and correct. `Player` subscribes and recomputes:

```gdscript
# Scripts/Characters/Player/player_script.gd
@onready var inventory: InventoryManager = $InventoryManager

func _ready() -> void:
    pause_menu = get_tree().get_first_node_in_group("pause_menu")
    inventory.stats_changed.connect(_on_inventory_changed)
    SaveManager.load_game(1)
    _on_inventory_changed()      # last: load_game may have replaced player_stats

func _on_inventory_changed() -> void:
    inventory.apply_equipment_bonuses(player_stats)
```

and again after a load, because `duplicate()` drops the bonus layer:

```gdscript
func load_from_save_data(source: PlayerStats) -> void:
    if source == null:
        return
    player_stats = source.duplicate(true) as PlayerStats
    _on_inventory_changed()
```

Three properties of this you must not break:

1. **`Dictionary.values()` cannot be passed to `update_equipment_bonuses()`.**
   The parameter is `Array[EquipmentData]`; `values()` returns an untyped
   `Array`, and GDScript does not narrow it at a call boundary. It is a hard
   runtime error, not a coercion. `get_equipped_items()` exists to build the
   typed array properly.
2. **`duplicate()` wipes `bonus_*`.** They are plain script variables, not
   exported properties, so they are not part of stored state. **Verified:** a
   `PlayerStats` with `total_attack = 11.0` duplicates to `1.0`. That is why
   `_on_inventory_changed()` is called after `load_game` and not only on change.
3. **Never write to `total_*`.** They are getter-only. Assignment is silently
   ignored — **verified**, `total_attack = 999.0` leaves it at `42.0`.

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
inventory UI has nothing to draw yet.

`Scenes/Items/Weapons/01_sword.tscn` is a bare `Node3D` with a single instanced
KayKit `sword_A.gltf` child. No collision shape, no socket or `Marker3D` for the
grip, no import preset that would make it a weapon in its own right. When you add
the visual side, add a `Marker3D` the player can parent the model to, so
equipping does not require the model to live at the origin.

---

## What is broken today

### 1. `add_item()` appends past the backpack

`storage.resize(max_storage_slots)` pads the array with 20 nulls, and
`_unequip_to_storage()` correctly fills the first null. But `add_item()` uses
`storage.append(item)` — it never looks for an empty slot.

**Verified:** with a freshly resized 20-slot `storage`, `add_item(sword)` leaves
`storage.size() == 21` and `storage[0] == null`. The item lands at **index 20**,
after all the padding. Add 25 items to the same manager and `size` is 45 with
**20 nulls still sitting at the front**.

So the padding is effectively dead: every item is reachable, but the array is
"20 empty slots followed by N items", and `max_storage_slots` means nothing.

The same applies to `equip_item()`'s displacement path, which also uses
`storage.append(...)`. **Verified:** equipping two items into `RING_1` takes
`storage.size()` from 20 to 21.

### 2. `add_item()` returns `null`, not `false`

```gdscript
func add_item(item: ItemData):
    if item:
        storage.append(item)
```

No return statement, and no `else`. **Verified:** `add_item(null)` returns
`null`. The idiomatic caller is therefore wrong:

```gdscript
if not inventory.add_item(item):   # null == falsy -> ALWAYS reports failure
    DebugUI.print("backpack full!")
```

Either return `bool` or document it as `-> void`. Do not leave it ambiguous.

### 3. `equip_item()` throws on a null item

There is no `if item == null` guard, so a null reaches
`_is_valid_slot_for_item()`. **Verified:**

```
SCRIPT ERROR: Invalid access to property or key 'equipment_slot_type' on a base
object of type 'Nil'.
          at: InventoryManager._is_valid_slot_for_item (res://Scripts/Managers/inventory_manager.gd:55)
```

It returns `false` afterwards, but the error is logged every time. Combined with
problem 2 this matters: a pickup that fails to resolve its `ItemData` will spam
the console.

### 4. `equip_item()` does not remove the item from `storage`

**Verified:** `add_item(sword)` then `equip_item(sword, HAND)` leaves the sword
in `storage`. `equip_item` never touches `storage` for the incoming item. A
pickup-and-equip flow must remove the item itself, and if it forgets, the sword
exists in both places — unequippable duplicates.

### 5. Two dead `@onready` back-references

```gdscript
@onready var player: Player = get_tree().get_first_node_in_group("player")
@onready var player_stats: PlayerStats = player.player_stats
```

**Both are unused** — **verified**, the manager's script variables are exactly
`player`, `player_stats`, `max_storage_slots`, `storage`, `equipment`, and
nothing in the project reads the first two.

They are also actively wrong-shaped. `player_stats` is captured once at `_ready`
and never refreshed, so after `load_from_save_data()` swaps in a fresh object it
points at the **discarded** one. And `player` is a back-reference from a child to
its own parent, which is the ownership inversion the layer otherwise avoids: the
player owns its `PlayerStats`, the manager owns items.

Delete both. `apply_equipment_bonuses(stats)` already takes the stats as an
argument, which is the right shape.

### 6. `PlayerStats.inventory` is still a dead export

`@export var inventory: Array[EquipmentData] = []` exists on `PlayerStats`,
`populate_save_data()` copies it, and **nothing ever writes to it**. **Verified:**
after a full boot, save and reload cycle it is still empty.

It is the *only* thing that could carry equipment through the save, because
`InventoryManager` is a `Node` — see the next point. Two containers, one of them
live and one of them dead. See [Persistence](#9-persistence).

### 7. Equipment is not saved

`storage` and `equipment` are `@export`ed now (`01bbb2b`), which looks like it
should be enough. It is not: `@export` only affects serialisation if the object
itself reaches a `ResourceSaver`. The chain is

```
SaveGame (Resource, saved)
├── player_stats (PlayerStats, saved)
│   └── inventory (Array[EquipmentData], saved)  <- always []
└── game_data (GameData, saved)
```

`InventoryManager` is a `Node` hanging off the player. It is never handed to
`ResourceSaver`, and `populate_save_data()` does not mention it. **Verified:** a
save written from the live world contains `player_stats` and `game_data` blocks
and no equipment at all.

The `equipment` `Dictionary` keyed by enum ints is a second, latent problem: it
would not survive serialisation as itself even if it were reachable.

### 8. No way to get an item, or get rid of one

There is no pickup scene, no `remove_item()`, no drop, and no room-level loot
placement. `RoomData` has `reward_icon` and nothing else. `BaseRoom` has
`DoorSpawnMarkers` and a `SpawnPoint`; an item spawn list would be the natural
sibling.

The `Shopkeeper` already has six placeholder dialogue lines and a
`RoomData.RoomType.SHOP` (3) with no rooms behind it. A shop is the other natural
item source, and it is a natural extension of `add_item()` / `remove_item()` with
a price.

### 9. `is_stackable` / `max_stack_size` / `icon` are declared and unused

`description` is set on the sword and never displayed. `storage` is in insertion
order with no sort or filter.

### 10. Only one stat has a consumer

Even with the bonuses correctly applied, `total_attack`, `total_defence`,
`total_max_health`, `total_crit_chance`, `total_life_steal` and the rest are read
by **nothing** — there is no health, damage or crit system. The only stat
gameplay touches is `total_move_speed`, in `Player.get_input()`.

So a +10 attack sword is currently indistinguishable from a +10 attack sword in
a box. This is the honest reason to finish the layer: without consumers,
equipment is cosmetic bookkeeping.

---

## The plan

Ordered cheapest-value-first. Steps 1–3 make the backpack real; steps 4–7 make
it a system.

### Step 1 — Delete the dead code

Four deletions, no behaviour change:

- `InventoryManager.player` and `InventoryManager.player_stats` (the stale
  `@onready` back-references).
- The commented-out `#var inventory: Array[EquipmentData] = []` on
  `player_script.gd`.
- The two debug lines in `Player._unhandled_input` that add `+5` to
  `base_max_health` on every `E` press. Unrelated to inventory, but they corrupt
  the save data you are about to start relying on — and they are in your test
  path.
- `Scripts/Utility/state.gd` (`class_name State`, orphaned by the enemy
  rewrite).

### Step 2 — Make `add_item()` / `remove_item()` the real backpack API

**This is the core gap.** Without a capacity check and a remove path, `storage`
is a write-only array.

```gdscript
func add_item(item: ItemData) -> bool:
    if item == null:
        return false

    # Try to merge into an existing stack first.
    if item.is_stackable:
        for i in storage.size():
            var existing := storage[i] as ItemData
            if existing == null or existing.id != item.id:
                continue
            if _stack_size(existing) + 1 <= existing.max_stack_size:
                _set_stack_size(existing, _stack_size(existing) + 1)
                return true

    var empty_index := storage.find(null)
    if empty_index == -1:
        return false
    storage[empty_index] = item
    return true

func remove_item(item: ItemData, count: int = 1) -> bool:
    for i in storage.size():
        if storage[i] == item:
            storage[i] = null
            return true
    return false

func is_full() -> bool:
    return storage.find(null) == -1
```

The two changes that matter are `storage.find(null)` instead of `append()` — so
the 20-slot padding starts doing its job — and an explicit `bool` return.

**Decide up front whether stacks are counted or duplicated.** The existing
`is_stackable` / `max_stack_size` pair leans strongly toward **counted**: one
`ItemData` instance per stack, quantity stored alongside, either as a `quantity`
field on `ItemData` or in a parallel array. That keeps the save file small.
**Duplicated** is simpler and needs no new fields, but `max_stack_size` becomes
meaningless and the save grows linearly. Either way, add a `_stack_size()` /
`_set_stack_size()` pair rather than leaving the quantity implicit.

Also fix `equip_item()`'s displacement to use the same path, and remove the
incoming item from `storage`:

```gdscript
func equip_item(item: EquipmentData, target_slot: EquipmentSlot.Type) -> bool:
    if item == null:
        return false
    if not _is_valid_slot_for_item(item, target_slot):
        return false

    var previous := equipment[target_slot] as EquipmentData

    # Take the new item out of storage first so it cannot be in two places.
    storage.erase(item)

    if previous != null and previous != item:
        if not add_item(previous):
            return false            # roll back; do not lose the outgoing item

    equipment[target_slot] = item
    stats_changed.emit()
    return true
```

Note the order and the rollback: displacing an item must not succeed if the
displaced item cannot be stored. `previous` has to be captured before the
assignment, and the storage write has to be attempted before the slot write, or
a failed swap destroys something.

### Step 3 — Verify capacity and displacement

Do not trust "it compiled". Three checks:

1. **Capacity.** Fill `storage` to `max_storage_slots` with real items.
   `add_item(x)` must return `false`, and `storage.size()` must still be
   `max_storage_slots`. **This is the check that fails today.**
2. **Displacement.** Equip `a` into `RING_1`, then `b`. Both return `true`,
   `RING_1` holds `b`, `a` is in storage, and `storage.size()` is unchanged.
3. **No duplication.** `add_item(sword)`, then `equip_item(sword, HAND)`.
   `storage.has(sword)` must be `false`.

The headless boot checks will not catch any of this — they exit `0` today with
`add_item()` appending past its own capacity.

### Step 4 — Populate `PlayerStats.inventory` and save equipment

`PlayerStats.inventory` is the only container on the save path. Mirror
`InventoryManager`'s contents into it, and rebuild on load.

```gdscript
# Scripts/Managers/inventory_manager.gd
func export_inventory() -> Array[EquipmentData]:
    var out: Array[EquipmentData] = []
    for slot in equipment:
        var item := equipment[slot] as EquipmentData
        if item:
            out.append(item)
    return out

func restore_inventory(items: Array[EquipmentData]) -> void:
    for slot in equipment:
        equipment[slot] = null
    for item in items:
        if item and item.equipment_slot_type != EquipmentSlot.Type.NONE:
            equipment[item.equipment_slot_type] = item
```

Then, on the player:

```gdscript
# player_script.gd — inside populate_save_data, after the base_* copies
target.inventory = inventory.export_inventory()

# player_script.gd — at the end of load_from_save_data
inventory.restore_inventory(source.inventory)
_on_inventory_changed()
```

The bonus recompute has to come **after** `restore_inventory`, or a loaded save
comes back with the right equipment and none of its bonuses.

**Decide the id strategy before you ship this.** Item resources serialise as
`ext_resource` **path references**, not embedded copies. **Verified:**

```ini
[sub_resource type="Resource" id="Resource_21pwg"]
script = ExtResource("4_fl4be")
inventory = Array[ExtResource("2_871wd")]([ExtResource("3_knb58")])
```

That is the right behaviour — `sword.tres` stays the single source of truth and a
rebalance propagates to every save. The consequence to plan for: **moving or
renaming an item `.tres` breaks every save that referenced it.** Either accept
the path coupling and document it, or serialise `ItemData.id` and resolve it
against a registry built by scanning `Resources/Items/` at load time:

```gdscript
func item_from_id(id: String) -> ItemData:
    return ITEM_REGISTRY.get(id, null)
```

The `id` route is more work and much more robust. `id` already exists on
`ItemData` and the sword already sets one (`01sword`), so the field is there
either way.

`equipment` is keyed by enum ints and will not serialise as itself — that is why
this design flattens it into `PlayerStats.inventory` (a flat `Array`) rather than
persisting the `Dictionary`.

### Step 5 — Give items a way into the world

A pickup needs three things that do not exist:

- **A world representation.** `01_sword.tscn` is a model. A pickup is a `Node3D`
  with a model, an `InteractComponent`, and a reference to the `ItemData` it
  grants. Put it in `Scenes/Items/Pickups/`.
- **A way to reach the inventory.** Either an `add_item()` call on the pickup or
  a signal the inventory listens for. Pick one; do not have both.
- **A place to put them.** Rooms have no item spawn list. `BaseRoom` has
  `DoorSpawnMarkers` and a `SpawnPoint`; an `ItemSpawnMarkers` sibling is the
  natural shape.

Then give the generator something to place. `RoomData` has `reward_icon` and
nothing else — a `loot_table: Array[ItemData]` would let the run generator place
items without editing each room scene by hand.

Two bugs to fix in the interaction path before loot exists, both of which are
documented in [Known problems](known-problems.md):

- `PlayerInteractComponent._on_area_exited()` does not check *which* area left.
  With two pickups in range, walking out of one hides the other's prompt.
- The `E` handler in `Player._unhandled_input` uses
  `Input.is_action_just_pressed()` inside `_unhandled_input`, which re-fires on
  any unhandled event. Use `event.is_action_pressed("interact")`.

### Step 6 — Add icons, then the UI

There are **no item icons in the project**. `ItemData.icon` exists and
`Assets/KayKit Weapons/gltf/weapons_bits_texture.png` is a plausible atlas
source, but nothing imports or slices it. That is a prerequisite task, not a
polish task.

`GameUI` is the natural host and already has show/hide helpers and a typewriter
tween to copy. Minimum viable inventory screen:

- A grid of `storage` slots showing `icon` and a stack count.
- A row of the seven equipment slots, showing what is worn.
- Click-to-select then click-a-slot, or drag-to-equip.
- A tooltip with `name`, `description`, and **the actual stat deltas** — which
  means calling `update_equipment_bonuses()` on hypothetical contents, or
  subtracting the current bonus layer. This is the clearest payoff of the wiring
  that already exists: without it the screen has nothing to show.
- Wire it to `PlayerStats.stats_changed`. That signal is declared and still never
  emitted — emit it at the end of `update_equipment_bonuses()` so equipment
  changes and `base_*` upgrades are one event. See
  [P22](known-problems.md#p22--playerstatscurrent_health-and-stats_changed-are-orphaned).

`unequip_slot()` returning `false` on a full backpack has no signal, so a UI will
appear to do nothing. Add one.

### Step 7 — Give the stats something to read

Ten stats, one consumer. `total_move_speed` is read by `Player.get_input()`;
nothing reads attack, defence, health, crit or life steal, because there is no
health system, no damage application and no crit roll anywhere in the project.

Until that exists, equipment is bookkeeping. This is the largest single piece of
remaining work in the game and it is not inventory work — but it is the reason
finishing the inventory is worth anything.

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

- [ ] Delete `InventoryManager.player` / `.player_stats`, `Player.inventory` dead
      field, the `E` debug mutation, `Scripts/Utility/state.gd`
- [ ] `add_item()` returns `bool`, uses `storage.find(null)`, respects capacity
- [ ] Decide counted vs duplicated stacks; add `_stack_size()` / `_set_stack_size()`
- [ ] `equip_item()` null-guards, removes the incoming item from `storage`, and
      rolls back when the displaced item cannot be stored
- [ ] Add `remove_item()` and `is_full()`
- [ ] `export_inventory()` / `restore_inventory()` around `PlayerStats.inventory`
- [ ] Recompute bonuses **after** `restore_inventory`, not before
- [ ] Decide `id` registry vs path coupling for the save format
- [ ] Add a pickup scene, item spawn markers on `BaseRoom`, and `RoomData.loot_table`
- [ ] Add icons, then the inventory UI with real stat-delta tooltips
- [ ] Emit `PlayerStats.stats_changed`
- [ ] Use the sword as the template; `total_attack` should read `11.0` when worn

The last line is the acceptance test for the *wiring*, and it already passes.
The lines above it are about making the sword obtainable, saveable and visible.