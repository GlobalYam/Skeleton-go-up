# Finishing the inventory system

The inventory and equipment layer is **wired and mostly correct, but empty**. The
data model is sound, `equip_item()` / `unequip_slot()` work, capacity is enforced,
and equipment bonuses reach `PlayerStats` — but the backpack is unreachable,
nothing can be picked up, nothing is saved, and there is no screen to look at any
of it.

This document is the guide to finishing it: what exists, what is actually broken
today, and an ordered plan with code. It is a **plan, not a description** — nothing
here has been applied.

Statements marked **verified** were confirmed by running Godot 4.7.2 headlessly
against the working tree.

---

## Where the layer got to

| Commit | What it added |
| --- | --- |
| `5659325` | `get_equipped_items()` / `apply_equipment_bonuses()` on `InventoryManager`, the `killed` → `on_enemy_killed` connection in `BaseRoom`, `GameData` wiring |
| `01bbb2b` | `Player._on_inventory_changed()`, the save bridge restored, `SaveGame.CURRENT_VERSION` = 4, `storage` / `equipment` made `@export`, `get_total_stat_bonuses()` deleted |
| `a38d196` | The item data model, `equip_item()` / `unequip_slot()` / slot validation, `sword.tres`, `ItemData.name` → `item_name` |
| **`db7773e`** | `add_item()` returns `bool`, uses `storage.find(null)`, respects capacity; `equip_item()` null-guards |
| **working tree** | `equip_item()` removes the incoming item from `storage` and stores the displaced item via `add_item()` — **but introduced an item-loss bug**, see [P51](known-problems.md#p51--equipping-while-the-backpack-is-full-destroys-the-item) |

Status now:

| | State |
| --- | --- |
| Item data model (`ItemData` / `EquipmentData` / `EquipmentSlot`) | ✅ sound |
| `equip_item()` / `unequip_slot()` slot validation | ✅ works |
| Equipment → `PlayerStats` bonuses | ✅ works, idempotent |
| `add_item()` capacity + `-> bool` | ✅ works — **verified**: 25 attempts, 20 accepted |
| `equip_item()` removes the incoming item from `storage` | ✅ in the working tree, ⚠️ with a data-loss regression |
| **Backpack reachable from gameplay** | ❌ no pickup path at all |
| **Equipment saved** | ❌ nothing writes it |
| **Inventory UI** | ❌ does not exist |
| **Item icons** | ❌ none in the project |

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
`skellington.tscn`, not as an autoload. So there is exactly one per player, and it
dies with the player. `Player` reaches it as
`@onready var inventory: InventoryManager = $InventoryManager`.

### ItemData

```gdscript
class_name ItemData
extends Resource

@export var id: String = ""              # Unique ID for saving
@export var item_name: String = ""
@export_multiline var description: String = ""
@export var model: PackedScene
@export var icon: Texture2D
@export var is_stackable: bool = false
@export var max_stack_size: int = 1
```

`id` exists specifically for saving. `model` was added in `a38d196` so an item
resource can point at its own world model.

**The `name` shadowing problem is already fixed.** The field is `item_name`, not
`name` — renamed in `a38d196`, which is why `sword.tres` reads `item_name = "Sword"`.
`Resource` does not declare `name` (only `Node` does), so the old version worked,
but any code treating an `ItemData` as a node would have been surprised. Do not
revert the rename.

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
`5659325` and there are now **ten** stats, not nine. Keep this true: it is the only
reason `update_equipment_bonuses()` works at all. It takes three edits to add an
eleventh stat — `PlayerStats` (three layers), `EquipmentData` (one export), and
`update_equipment_bonuses()` (one line) — and **all three, or the accumulation
throws.**

**Verified** — `update_equipment_bonuses()` runs clean against the real sword:

```
equip_item(sword, HAND) -> true
bonus_attack = 10.0   total_attack = 11.0   total_attack_speed = 11.0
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

A bare `class_name` with an enum, so it implicitly `extends RefCounted`. That is a
legitimate Godot pattern for a type namespace, with two consequences: it cannot be
edited as an `Object`-typed export, and it will not serialise on its own — which is
why `equipment` has to be a `Dictionary` rather than an array of typed slots.

`NONE` (0) is the default for a plain item that is not equipment. **Verified:** an
item with `equipment_slot_type = NONE` cannot be equipped into any slot.

### InventoryManager, as it actually is

Working-tree version, which includes the uncommitted `equip_item()` rewrite:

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
    if item == null:
        DebugUI.print("No item.")
        return false
    if not _is_valid_slot_for_item(item, target_slot):
        DebugUI.print("Incorrect slot for item.")
        return false

    var previous := equipment[target_slot] as EquipmentData
    storage.erase(item)                        # <-- taken out BEFORE the capacity check
    if previous != null and previous != item:
        if not add_item(previous):
            return false                        # <-- item is now gone from both places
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

func add_item(item: ItemData) -> bool:
    if item == null:
        return false
    if _is_storage_full():
        return false
    var empty_index := _get_empty_storage_slot()
    storage[empty_index] = item
    return true

func _get_empty_storage_slot() -> int:
    return storage.find(null)

func _is_storage_full() -> bool:
    return storage.find(null) == -1

func _unequip_to_storage(slot: EquipmentSlot.Type) -> bool:
    var item = equipment[slot]
    if item == null:
        return true
    var empty_index = storage.find(null)
    if empty_index != -1:
        storage[empty_index] = item
        equipment[slot] = null
        return true
    return false
```

**Verified public methods:** `get_equipped_items`, `apply_equipment_bonuses`,
`equip_item`, `unequip_slot`, `add_item`. There is no `remove_item`, no `has_item`,
no `drop`, no `move`.

### What works

**Verified** against the real manager:

| Call | Result |
| --- | --- |
| `add_item(x)` × 25 into a fresh 20-slot manager | 20 return `true`, 5 return `false`, `storage.size()` stays **20** |
| `equip_item(sword, HAND)` | `true`, `total_attack` 1.0 → **11.0** |
| `equip_item(ring, HAND)` where ring is `RING_1` | `false`, logs `"Incorrect slot for item."` |
| `equip_item(ring, RING_1)` | `true` |
| `equip_item(null, HAND)` | `false`, logs `"No item."` — no crash |
| `unequip_slot(HAND)` with a full backpack | `false`, item stays equipped |

Capacity is enforced, null is guarded, rings cross-fit between `RING_1` and
`RING_2`, and bonuses land. `unequip_slot` failing when the backpack is full is
correct behaviour — but there is no signal for it, so a UI will appear to do
nothing.

### The data-loss regression

`storage.erase(item)` runs **before** the capacity check for the displaced item. If
the backpack is full, `add_item(previous)` returns `false`, `equip_item` returns
`false` — and the item you were equipping is no longer in `storage` and was never
put in the slot. **Verified:**

```
storage full, A equipped in HAND, B sitting in storage[0]
equip_item(B, HAND) -> false
HAND is still A
B still in storage = false        <-- B was destroyed
```

Even the *happy* path fails when the backpack is full, because `erase` frees the
one slot and then the displaced item wants it back:

```
storage[0] = null, HAND = A, B in storage[0]
equip_item(B, HAND) -> false      <-- erase(B) re-filled storage[0], so add_item(A) has nowhere to go
```

The fix is to check capacity *before* mutating anything:

```gdscript
func equip_item(item: EquipmentData, target_slot: EquipmentSlot.Type) -> bool:
    if item == null:
        DebugUI.print("No item.")
        return false
    if not _is_valid_slot_for_item(item, target_slot):
        DebugUI.print("Incorrect slot for item.")
        return false

    var previous := equipment[target_slot] as EquipmentData
    if previous != null and previous != item and _is_storage_full():
        DebugUI.print("Backpack full.")
        return false                 # nothing has been mutated yet

    storage.erase(item)
    if previous != null and previous != item:
        add_item(previous)           # cannot fail now
    equipment[target_slot] = item
    stats_changed.emit()
    return true
```

See [P51](known-problems.md#p51--equipping-while-the-backpack-is-full-destroys-the-item).

### `InventoryManager._ready()` hard-crashes without a player

```gdscript
@onready var player: Player = get_tree().get_first_node_in_group("player")
@onready var player_stats: PlayerStats = player.player_stats
```

`@onready` runs on `_enter_tree`, before `_ready`, so simply adding an
`InventoryManager` to any tree with no player in the `player` group produces:

```
SCRIPT ERROR: Invalid access to property or key 'player_stats' on a base object
of type 'null instance'.
   at: InventoryManager.@implicit_ready (res://Scripts/Managers/inventory_manager.gd:7)
```

**Verified.** Both fields are also **unused** — nothing in the project reads them.
And `player_stats` is captured once and never refreshed, so after
`load_from_save_data()` swaps in a fresh `PlayerStats` it points at the
**discarded** object; anyone who starts using it will apply bonuses to a resource
nobody reads. Delete both. See
[P45](known-problems.md#p45--inventorymanager-carries-two-dead-stale-onready-back-references).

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
   The parameter is `Array[EquipmentData]`; `values()` returns an untyped `Array`,
   and GDScript does not narrow it at a call boundary. It is a hard runtime error,
   not a coercion. `get_equipped_items()` exists to build the typed array properly.
2. **`duplicate()` wipes `bonus_*`.** They are plain script variables, not exported
   properties, so they are not part of stored state. **Verified:** a `PlayerStats`
   with `total_attack = 11.0` duplicates to `1.0`. That is why
   `_on_inventory_changed()` is called after `load_game` and not only on change.
3. **Never write to `total_*`.** They are getter-only. Assignment is silently
   ignored — **verified**, `total_attack = 999.0` leaves it at `1.0`.

### The sword

`Resources/Items/Weapons/sword.tres`:

```ini
[gd_resource type="Resource" script_class="EquipmentData" format=3]

[resource]
script = ExtResource("equipment_data.gd")
equipment_slot_type = 1          # EquipmentSlot.Type.HAND
bonus_attack = 10.0
bonus_attack_speed = 1.0
id = "01sword"
item_name = "Sword"
description = "A simple sword that has served many adventurers well"
model = ExtResource("01_sword.tscn")
```

This is the pattern to copy for new items: a stable `id`, a display `item_name`, a
description, a slot, bonuses, and a model.

It has **no `icon`**, and `Resources/Items/Weapons/` has no icon assets — so an
inventory UI has nothing to draw yet.

`Scenes/Items/Weapons/01_sword.tscn` is a bare `Node3D` with a single instanced
KayKit `sword_A.gltf` child, and it is **never instantiated by anything** — it
exists only as the `model` field on `sword.tres`. No collision shape, no socket or
`Marker3D` for the grip. When you add the visual side, add a `Marker3D` the player
can parent the model to, so equipping does not require the model to live at the
origin.

---

## What is broken today

### 1. There is no way to get an item, or get rid of one

This is the core gap. There is no pickup scene, no `remove_item()`, no drop, and no
room-level loot placement. `RoomData` has `reward_icon` and nothing else.
`BaseRoom` has `DoorSpawnMarkers` and a spawn marker; an item spawn list would be
the natural sibling.

The `Shopkeeper` already has six placeholder dialogue lines and a
`RoomData.RoomType.SHOP` (3) with no rooms behind it. A shop is the other natural
item source, and a natural extension of `add_item()` / `remove_item()` with a
price.

See [P30](known-problems.md#p30--there-is-still-no-way-to-put-an-item-into-storage-from-gameplay).

### 2. `equip_item()` destroys the incoming item on a failed swap

The working-tree regression described above. **Verified.**

### 3. Equipment is not saved

`storage` and `equipment` are `@export`ed, which looks like it should be enough. It
is not: `@export` only affects serialisation if the object itself reaches a
`ResourceSaver`. The chain is

```
SaveGame (Resource, saved)
├── player_stats (PlayerStats, saved)
│   └── inventory (Array[EquipmentData], saved)  <- always []
└── game_data (GameData, saved)
```

`InventoryManager` is a `Node` hanging off the player. It is never handed to
`ResourceSaver`, and `populate_save_data()` does not mention it. **Verified:** after
a full boot, save and reload cycle, `player_stats.inventory` is still empty.

The `equipment` `Dictionary` keyed by enum ints is a second, latent problem: it
would not survive serialisation as itself even if it were reachable.

### 4. `PlayerStats.inventory` is a dead export

`@export var inventory: Array[EquipmentData] = []` exists on `PlayerStats`,
`populate_save_data()` copies it faithfully, and **nothing ever writes to it**.
**Verified:** `saved inventory size = 0` while `player.inventory` (the node) has
one item equipped.

It is the *only* thing that could carry equipment through the save. Two
containers, one live and one dead.

### 5. Two dead `@onready` back-references

Described above under [InventoryManager `_ready()`](#inventorymanager_ready-hard-crashes-without-a-player).
They are unused, stale after a load, and they make the manager impossible to
instantiate outside a live player.

### 6. `is_stackable` / `max_stack_size` / `icon` are declared and unused

`description` is set on the sword and never displayed. `storage` is in insertion
order with no sort or filter.

### 7. Only one stat has a consumer

`total_move_speed` is read by `Player.get_input()` (and raised by the dash).
`total_attack` is read by **nothing** — `Attack.damage` is a hardcoded `1` — and
neither are `total_defence`, `total_max_health`, `total_crit_chance` or
`total_life_steal`. See [Combat](combat.md).

So a `+10` attack sword is currently indistinguishable from no sword at all. This is
the honest reason to finish the layer: without consumers, equipment is cosmetic
bookkeeping.

---

## The plan

Ordered cheapest-value-first. Steps 1–3 make the backpack safe; steps 4–7 make it a
system.

### Step 1 — Delete the dead code

Four deletions, no behaviour change:

- `InventoryManager.player` and `InventoryManager.player_stats` (the stale
  `@onready` back-references that also crash outside a player context).
- The commented-out `#var inventory: Array[EquipmentData] = []` on
  `player_script.gd`.
- The two debug lines in `Player._unhandled_input` that add `+5` to
  `base_max_health` on every `E` press. Unrelated to inventory, but they corrupt
  the save data you are about to start relying on — and they are in your test path.
- `Scripts/Utility/state.gd` (`class_name State`, orphaned by the enemy rewrite).

### Step 2 — Fix the `equip_item()` data loss

Move the capacity check above the mutation, as shown under
[The data-loss regression](#the-data-loss-regression). That is a five-line change
and it is the only *correctness* bug left in the layer.

### Step 3 — Make `add_item()` / `remove_item()` the real backpack API

`add_item()` is now correct. What is missing is the rest of the API:

```gdscript
func remove_item(item: ItemData, count: int = 1) -> bool:
    for i in storage.size():
        if storage[i] == item:
            storage[i] = null
            return true
    return false

func is_full() -> bool:
    return storage.find(null) == -1

func count_of(item: ItemData) -> int:
    var n := 0
    for entry in storage:
        if entry == item:
            n += 1
    return n
```

And decide **up front whether stacks are counted or duplicated.** The existing
`is_stackable` / `max_stack_size` pair leans strongly toward **counted**: one
`ItemData` instance per stack, quantity stored alongside, either as a `quantity`
field on `ItemData` or in a parallel array. That keeps the save file small.
**Duplicated** is simpler and needs no new fields, but `max_stack_size` becomes
meaningless and the save grows linearly. Either way, add a `_stack_size()` /
`_set_stack_size()` pair rather than leaving the quantity implicit.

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

Note this only round-trips **equipped** items. The backpack (`storage`, an array
with holes) has no serialisation story yet — decide whether the save carries the
whole inventory or only what is worn.

**Decide the id strategy before you ship this.** Item resources serialise as
`ext_resource` **path references**, not embedded copies. **Verified:**

```ini
inventory = Array[ExtResource("2_871wd")]([ExtResource("3_knb58")])  # <- not a markdown link
```

That is the right behaviour — `sword.tres` stays the single source of truth and a
rebalance propagates to every save. The consequence to plan for: **moving or
renaming an item `.tres` breaks every save that referenced it.** Either accept the
path coupling and document it, or serialise `ItemData.id` and resolve it against a
registry built by scanning `Resources/Items/` at load time:

```gdscript
func item_from_id(id: String) -> ItemData:
    return ITEM_REGISTRY.get(id, null)
```

The `id` route is more work and much more robust. `id` already exists on
`ItemData` and the sword already sets one (`01sword`), so the field is there
either way.

### Step 5 — Give items a way into the world

A pickup needs three things that do not exist:

- **A world representation.** `01_sword.tscn` is a model. A pickup is a `Node3D`
  with a model, an `InteractComponent`, and a reference to the `ItemData` it
  grants. Put it in `Scenes/Items/Pickups/`.
- **A way to reach the inventory.** Either an `add_item()` call on the pickup or a
  signal the inventory listens for. Pick one; do not have both.
- **A place to put them.** Rooms have no item spawn list. An `ItemSpawnMarkers`
  sibling to `DoorSpawnMarkers` is the natural shape.

Then give the generator something to place. `RoomData` has `reward_icon` and nothing
else — a `loot_table: Array[ItemData]` would let the run generator place items
without editing each room scene by hand.

Two bugs to fix in the interaction path before loot exists, both documented in
[Known problems](known-problems.md):

- `PlayerInteractComponent._on_area_exited()` does not check *which* area left.
  With two pickups in range, walking out of one hides the other's prompt.
- The `E` handler in `Player._unhandled_input` uses `Input.is_action_just_pressed()`
  inside `_unhandled_input`, which re-fires on any unhandled event. Use
  `event.is_action_pressed("interact")`.

### Step 6 — Add icons, then the UI

There are **no item icons in the project**. `ItemData.icon` exists and
`Assets/KayKit Weapons/gltf/weapons_bits_texture.png` is a plausible atlas source,
but nothing imports or slices it. That is a prerequisite task, not a polish task.

`GameUI` is the natural host and already has show/hide helpers and a typewriter
tween to copy. Minimum viable inventory screen:

- A grid of `storage` slots showing `icon` and a stack count.
- A row of the seven equipment slots, showing what is worn.
- Click-to-select then click-a-slot, or drag-to-equip.
- A tooltip with `item_name`, `description`, and **the actual stat deltas** — which
  means calling `update_equipment_bonuses()` on hypothetical contents, or
  subtracting the current bonus layer. This is the clearest payoff of the wiring
  that already exists: without it the screen has nothing to show.
- Wire it to `PlayerStats.stats_changed`. That signal is declared and still never
  emitted — emit it at the end of `update_equipment_bonuses()` so equipment changes
  and `base_*` upgrades are one event. See
  [P22](known-problems.md#p22--playerstatscurrent_health-and-stats_changed-are-orphaned).

`equip_item()` / `unequip_slot()` returning `false` has no signal, so a UI will
appear to do nothing when the backpack is full. Add one.

### Step 7 — Give the stats something to read

Ten stats, one consumer. `total_move_speed` is read by `Player.get_input()`;
nothing reads attack, defence, health, crit or life steal, because damage is a
hardcoded `1` and there is no crit roll anywhere in the project. See
[Combat](combat.md) for the wiring list.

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

- [ ] Delete `InventoryManager.player` / `.player_stats`, the commented-out
      `Player.inventory` line, the `E` debug mutation, `Scripts/Utility/state.gd`
- [ ] Fix `equip_item()`: capacity check before mutation, so a failed swap cannot
      destroy the incoming item
- [ ] Add `remove_item()`, `is_full()` and a count/size query
- [ ] Decide counted vs duplicated stacks; add `_stack_size()` / `_set_stack_size()`
- [ ] Add `export_inventory()` / `restore_inventory()` around `PlayerStats.inventory`
- [ ] Recompute bonuses **after** `restore_inventory`, not before
- [ ] Decide `id` registry vs path coupling for the save format
- [ ] Decide whether the save carries the whole backpack or only equipped items
- [ ] Add a pickup scene, item spawn markers on `BaseRoom`, and `RoomData.loot_table`
- [ ] Add icons, then the inventory UI with real stat-delta tooltips
- [ ] Emit `PlayerStats.stats_changed`
- [ ] Use the sword as the template; `total_attack` should read `11.0` when worn

The last line is the acceptance test for the *wiring*, and it already passes. The
lines above it are about making the sword obtainable, saveable and visible.