# Inventory

The **current state** of the item, equipment and inventory layer: what it is, what
works, what is decided, and what is left.

This is a **reference**. For the build order — pickups, a screen, and a weapon in the
player's hand — see
[Item drops, inventory UI, and weapon visuals](item-drops-and-inventory-ui.md).

Re-derived from HEAD `a713c93` (*Implement room loot spawning*) on Godot 4.7.2.
Statements marked **verified** were confirmed by running the game rather than by
reading it.

---

## Status

| | State |
| --- | --- |
| Item data model (`ItemData` / `EquipmentData` / `EquipmentSlot`) | ✅ sound |
| `WeaponData` subclass with `weapon_scene` | ✅ landed |
| `equip_item()` / `unequip_slot()` slot validation | ✅ works |
| Equipment → `PlayerStats` bonuses | ✅ works, idempotent |
| `add_item()` / `remove_item()` capacity + `-> bool` | ✅ works, and emit `stats_changed` |
| `equip_item()` cannot destroy an item | ✅ works |
| Rejection feedback (`inventory_rejected`) | ✅ emits from `equip_item()` |
| `export_inventory()` / `restore_inventory()` round-trip | ✅ works, **equipped only** |
| `PlayerStats.inventory` is written | ✅ wired |
| `ItemPickup` scene + script | ✅ landed, reach-up implemented |
| **`_player_inventory()` works** | ✅ **fixed since the last pass** |
| **Interaction layers (16 = `Interactable`)** | ✅ **verified working** |
| **Hitbox / hurtbox dimensions** | ✅ **fixed since the last pass** |
| **Room loot spawn function** | ⚠️ **written, never called** |
| **Room loot markers** | ⚠️ 2 of 11 scenes have them |
| **`RoomData.loot_table`** | ⚠️ **set on no resource** |
| **`01Sword.tres` will not load** | ❌ points at a deleted scene |
| **Item id registry** | ❌ does not exist — **decided**, see [Saving](#saving) |
| **Backpack on the save** | ❌ not carried — **decided** |
| **Inventory UI** | ❌ does not exist |
| **Item icons** | ❌ none in the project |
| **Weapon model in the hand** | ❌ no socket |
| **Total attack has a consumer** | ❌ `Attack.damage` is a hardcoded `1` |

> **The sword resource does not load.** `01Sword.tres` references
> `Scenes/Items/Weapons/01_sword.tscn`, which was deleted in `a713c93`; the real scene is
> `01sword.tscn`. Nothing in the boot path loads it, so the headless checks pass and it
> stays invisible until the sword is assigned to a pickup or a loot table. **One field,
> and it blocks the weapon-in-hand work.** See
> [P63](known-problems.md#p63--01swordtres-points-at-a-scene-that-no-longer-exists).

---

## Open problems

Ordered by how much they block. Full detail in
[Known problems](known-problems.md).

| ID | Problem | Impact |
| --- | --- | --- |
| [P63](known-problems.md#p63--01swordtres-points-at-a-scene-that-no-longer-exists) | `01Sword.tres` → deleted `01_sword.tscn` | **The sword resource will not load at all** |
| [P67](known-problems.md#p67--_spawn_room_loot-is-never-called) | `_spawn_room_loot()` has no caller | **No room ever spawns a pickup** |
| [P68](known-problems.md#p68--room-loot-assigns-item-after-add_child) | `item` assigned after `add_child()` | Every spawned pickup has an **empty model** |
| [P69](known-problems.md#p69--no-roomdata-resource-sets-a-loot-table) | `loot_table` empty on all ten resources | Even a called spawn would return immediately |
| [P70](known-problems.md#p70--nine-room-scenes-have-no-item-spawn-markers) | 9 of 11 scenes lack `ItemSpawnMarkers` | Those rooms can never hold loot |
| [P59](known-problems.md#p59--hurtbox-calls-a-healthcomponent-method-that-does-not-exist) | `health_component.damage()` does not exist | Throws on first contact |
| [P64](known-problems.md#p64--the-has_method-guard-makes-the-interact-contract-silent) | `has_method` guard on `interact()` | A missing `on_interact()` fails **silently** |
| [P65](known-problems.md#p65--current_interactable-is-never-cleared-after-an-interaction) | Null-out commented out | Repeat triggers; prompt never returns |
| [P66](known-problems.md#p66--an-empty-itempickup-is-parented-to-the-shopkeeper) | Empty pickup on the shopkeeper | Shadows the shopkeeper's prompt |
| [P17](known-problems.md#p17--equipment-is-not-saved) | Only equipped items are saved | The backpack is lost on quit |

Also still open and unchanged: the debug `print` in `player_interact_component.gd`, the
`E` debug stat mutation in `player_script.gd`, `Scripts/Utility/state.gd` orphaned,
`base_weapon.tscn` and `01sword.tscn` being near-duplicates, and `id = "1"` on the
sword.

### Fixed since the last pass

| Was | Now |
| --- | --- |
| [P57](known-problems.md#p57--item_pickup_player_inventory-returns-null) — `_player_inventory()` returned `null` | **Fixed** — the reach-up is implemented |
| [P58](known-problems.md#p58--hurtboxcomponent-is-an-area2d-script-on-an-area3d-node) — `extends Area2D` | **Fixed** — `hurtbox_component.gd` is now `Area3D` |
| [P60](known-problems.md#p60--the-area-entered-handler-on-hitboxcomponent-is-typed-area2d) — `Area2D` param | **Fixed** — now `Area3D` |
| [P61](known-problems.md#p61--the-treasure-rooms-item-marker-is-misspelled) — `ItemSpawnMarker` | **Fixed** — renamed to `ItemSpawnMarkers` |
| [P62](known-problems.md#p62--item_spawners-are-collected-and-never-used) — never used | **Partly fixed** — `_spawn_room_loot()` written, but never called and assigns `item` too late |
| [P63](known-problems.md#p63--01swordtres-points-at-a-scene-that-no-longer-exists) — pointed at the script-less scene | **Worse** — that scene is now deleted; the resource will not load |

---

## Mistakes worth not repeating

Patterns from the problems above. The narrative versions are in
[Known problems](known-problems.md).

### Deleting a file without repointing its references

`a713c93` deleted `Scenes/Items/Weapons/01_sword.tscn` — correctly, since
`01sword.tscn` supersedes it. But `01Sword.tres` still referenced it by `ext_resource`,
so the sword resource became unloadable. **The game still boots clean**, because nothing
in the boot path loads a sword.

The general rule: **before deleting a resource, `grep` its path across `Resources/`,
`Scenes/` and the `.tscn` files** — the same discipline the project already applies
before renaming a property on a shared node. A load check will not catch it, because the
only consumer is not on the boot path.

### Setting a property after `add_child()`

`Scripts/Utility/Generation/base_room.gd` assigns `pickup.item = item` *after*
`add_child()`. `_ready()` fires on `add_child`, so `_instantiate_model()` has already run
with `item == null`. **Verified** — the model holder has 0 children instead of 1.

The general rule: **anything `_ready()` depends on must be set before the node enters
the tree.** This is the same ordering constraint `weapon_component.gd` already respects
for `Attack`, applied there and missed here.

### `get_node_or_null` on a container that must exist

Nine of eleven room scenes lack `ItemSpawnMarkers`, and the null guard means no room
errors. `get_node_or_null` converts a loud load-time error into a silent runtime
absence. Use it for genuinely optional containers, `$` for ones that are part of the
contract. This is the same class as
[P49](known-problems.md#p49--three-combat-rooms-name-their-spawn-marker-spawnposition)
and [P61](known-problems.md#p61--the-treasure-rooms-item-marker-is-misspelled).

### A private helper with no caller

`_spawn_room_loot()` is complete, correct-looking code that nothing invokes. Grep found
exactly one hit — the definition. **A function that no one calls is indistinguishable
from a function that is called from somewhere you have not looked for**, which is the
lesson of
[P9](known-problems.md#p9--the-duck-typed-bridge-cannot-tell-a-no-op-from-a-no-op-that-works).
Wiring it up is a one-line change; it was simply not done.

---

## The data model

| File | Class | Role |
| --- | --- | --- |
| `Scripts/Resources/item_data.gd` | `ItemData` | Identity, presentation, world model |
| `Scripts/Resources/equipment_data.gd` | `EquipmentData` | `ItemData` + slot type + ten stat bonuses |
| `Scripts/Resources/equipment_slot.gd` | `EquipmentSlot` | An enum of eight slot types. **Not** a `Resource` |
| `Scripts/Items/Weapons/weapon_data.gd` | `WeaponData` | `EquipmentData` + `weapon_scene` |
| `Scripts/Items/item_pickup.gd` | `ItemPickup` | The world representation of a droppable item |
| `Scripts/Items/Weapons/base_weapon.gd` | `BaseWeapon` | Scene root for a weapon instance |

---

## The data model

### ItemData

### ItemData

```gdscript
# Scripts/Resources/item_data.gd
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

`id` exists **specifically for saving** and is currently unused by any code — but it is
the field the save format is being built on. **The sword sets `id = "1"`**, which was
`01sword` before the resource was renamed. Too generic for a registry key; see
[Saving](#saving).

`model` is superseded by `WeaponData.weapon_scene` and is now unused. `name` is
**`item_name`**, not `name` — renamed in `a38d196` so an `ItemData` is not mistaken for a
`Node`. Do not revert.

### EquipmentData

```gdscript
# Scripts/Resources/equipment_data.gd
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

**All ten bonus names match `PlayerStats` exactly.** That is the only reason
`update_equipment_bonuses()` works. Adding an eleventh stat takes **three** edits —
`Scripts/Resources/player_stats.gd` (the `base_`, `bonus_` and `total_` layers),
`equipment_data.gd`, and `update_equipment_bonuses()` in `player_stats.gd` — and **all
three, or the accumulation throws.**

### EquipmentSlot

```gdscript
# Scripts/Resources/equipment_slot.gd
class_name EquipmentSlot
enum Type { NONE, HAND, HEAD, CHEST, LEGS, SHOES, RING_1, RING_2 }
```

A bare `class_name` with an enum, so it implicitly `extends RefCounted`. Legitimate as a
type namespace, with two consequences: it cannot be an `Object`-typed export, and it will
not serialise on its own — which is why `equipment` is a `Dictionary` rather than an
array of typed slots.

`NONE` (0) is the default for a non-equipment item. **Verified:** an item with
`equipment_slot_type = NONE` cannot be equipped into any slot. `RING_1` and `RING_2` are
**interchangeable** — `_is_valid_slot_for_item()` accepts either for a ring-type item, so
no UI may hard-code a ring to one finger.

### WeaponData

```gdscript
# Scripts/Items/Weapons/weapon_data.gd
class_name WeaponData
extends EquipmentData

@export var weapon_scene: PackedScene
```

A `WeaponData` **is** an `EquipmentData`, so `storage`, `equipment`,
`get_equipped_items()`, `update_equipment_bonuses()` and
`PlayerStats.inventory: Array[EquipmentData]` all work on it unchanged.

**Do not confuse it with `Weapon`.** `Scripts/Components/weapon_component.gd`
(`class_name Weapon`, `extends Node`) is the *attack* component on the player. Three
similar names now exist — `Weapon` (component), `WeaponData` (resource), `BaseWeapon`
(scene root) — plus a `HitboxComponent` on the weapon scene.

### ItemPickup

```gdscript
# Scripts/Items/item_pickup.gd
class_name ItemPickup
extends Node3D

@export var item: ItemData
@export var model_scene: PackedScene          # fallback when not a WeaponData

@onready var model_holder: Node3D = $Model

var is_taken: bool
```

The world representation of a droppable item. **The reach-up works** — see
[Part 1 of the guide](item-drops-and-inventory-ui.md#part-1--the-pickup-scene--✅-done).

**One constraint to know:** `_ready()` calls `_instantiate_model()`
unconditionally, so the model is built from `item` **as it stands when the node enters
the tree**. Anything that sets `item` after `add_child()` gets an empty model — which is
exactly what `_spawn_room_loot()` currently does. See
[P68](known-problems.md#p68--room-loot-assigns-item-after-add_child).

---

## InventoryManager

A `Node`, instantiated as a plain child of the player in `skellington.tscn` — **not** an
autoload. So there is exactly one per player, and it dies with the player.
`Player` reaches it as `@onready var inventory_manager: InventoryManager = $InventoryManager`.

```gdscript
# Scripts/Managers/inventory_manager.gd
class_name InventoryManager
extends Node

signal stats_changed
signal inventory_rejected(reason: String)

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
    storage.resize(max_storage_slots)          # pads with null
```

`storage` is a **fixed-length array padded with `null`**, not a growable list. Every
method uses `storage.find(null)` to find a free slot, and the padding is what makes that
work. A `null` entry is an empty slot.

### Public API

| Method | Returns | Emits | Notes |
| --- | --- | --- | --- |
| `add_item(item: ItemData)` | `bool` | `stats_changed` | `false` if the bag is full |
| `remove_item(item: ItemData)` | `bool` | `stats_changed` | Linear scan, nulls the first match |
| `equip_item(item: EquipmentData, slot)` | `bool` | `stats_changed` | Also emits `inventory_rejected` on all three failures |
| `unequip_slot(slot)` | `bool` | `stats_changed` | **Does not emit `inventory_rejected`** |
| `get_equipped_items()` | `Array[EquipmentData]` | — | Properly typed — see below |
| `apply_equipment_bonuses(stats)` | `void` | — | Takes stats as an argument |
| `export_inventory()` | `Array[EquipmentData]` | — | **Equipped only** |
| `restore_inventory(items)` | `void` | — | Rebuilds `equipment` from a flat array |

There is **no** `has_item`, count query, `is_full()`, `move`/`swap`, or drop.

### What works

**Verified** against the real manager:

| Call | Result |
| --- | --- |
| `add_item(x)` × 25 into a fresh 20-slot manager | 20 return `true`, 5 return `false`, `storage.size()` stays **20** |
| `equip_item(sword, HAND)` | `true`, `total_attack` 1.0 → **11.0** |
| `equip_item(ring, HAND)` where ring is `RING_1` | `false`, emits `"Incorrect slot for Ring!"` |
| `equip_item(ring, RING_1)` | `true` |
| `equip_item(null, HAND)` | `false`, emits `"No item!"` — no crash |
| `equip_item(x, HAND)` with a full bag and `HAND` occupied | `false`, emits `"Backpack full!"`, **nothing mutated** |
| `unequip_slot(HAND)` with a full bag | `false`, item stays equipped, **no signal** |

### equip_item() — the ordering rule

```gdscript
# Scripts/Managers/inventory_manager.gd
func equip_item(item: EquipmentData, target_slot: EquipmentSlot.Type) -> bool:
    if item == null:
        inventory_rejected.emit("No item!")
        return false
    if not _is_valid_slot_for_item(item, target_slot):
        inventory_rejected.emit("Incorrect slot for %s!" % [item.item_name])
        return false

    var previous := equipment[target_slot] as EquipmentData

    if previous != null and previous != item and _is_storage_full():
        inventory_rejected.emit("Backpack full!")
        return false          # <- capacity checked BEFORE any mutation

    storage.erase(item)

    if previous != null and previous != item:
        add_item(previous)    # <- cannot fail now

    equipment[target_slot] = item
    stats_changed.emit()
    return true
```

**Validate first, mutate last**, so every failure path is a plain early return rather
than a rollback.

The `storage.erase` / `add_item(previous)` pair is load-bearing: the erase frees the slot
the incoming item came from, which is what lets the displaced item go back into a bag
that was previously full. **Do not reorder those two lines.**

### apply_equipment_bonuses() takes stats as an argument

```gdscript
# Scripts/Managers/inventory_manager.gd
func apply_equipment_bonuses(stats: PlayerStats) -> void:
    if stats:
        stats.update_equipment_bonuses(get_equipped_items())
```

The manager is ignorant of `PlayerStats`; the player pushes into it. That is the correct
ownership direction and it is why the old `@onready` back-references could be deleted
rather than fixed. **Keep this shape** — the manager must never reach for the player.

### Dictionary.values() cannot be passed to update_equipment_bonuses()

The parameter is `Array[EquipmentData]`; `values()` returns an untyped `Array`, and
GDScript does not narrow it at a call boundary. A **hard runtime error**, not a
coercion. `get_equipped_items()` exists to build the typed array properly.

### `equipment` is a Dictionary and that is a latent save problem

Keyed by enum ints, which will not round-trip through `ResourceSaver` usably. Invisible
today because the dictionary never reaches one — and it is why
[the save design](#saving) stores ids rather than serialising `equipment`.

---

## The wiring to stats

Done, correct, and load-bearing:

```gdscript
# Scripts/Characters/Player/player_script.gd
@onready var inventory_manager: InventoryManager = $InventoryManager

func _ready() -> void:
    inventory_manager.stats_changed.connect(_on_inventory_changed)
    SaveManager.load_game(1)
    _on_inventory_changed()          # last: load_game may have replaced player_stats

func _on_inventory_changed() -> void:
    inventory_manager.apply_equipment_bonuses(player_stats)
```

and again after a load, because `duplicate()` drops the bonus layer.

Three properties you must not break:

1. **`Dictionary.values()` cannot be passed to `update_equipment_bonuses()`.**
2. **`duplicate()` wipes `bonus_*`.** Plain script variables, not exported properties.
   **Verified:** a `PlayerStats` with `total_attack = 11.0` duplicates to `1.0`.
3. **Never write to `total_*`.** Getter-only. Assignment is **silently ignored** —
   `total_attack = 999.0` leaves it at `1.0`, no error, no warning.

---

## Weapons

### The sword resource

`Resources/Items/Weapons/01Sword.tres` — **currently unloadable**:

```ini
[gd_resource type="Resource" script_class="WeaponData" format=3 uid="uid://dsbuquuvrfn74"]

[ext_resource type="Script" uid="uid://cjqcfr3gx7uyh" path="res://Scripts/Items/Weapons/weapon_data.gd" id="1_ju4sm"]
[ext_resource type="PackedScene" uid="uid://cso3dfp8ynuob" path="res://Scenes/Items/Weapons/01_sword.tscn" id="2_4w1rq"]

[resource]
script = ExtResource("1_ju4sm")
weapon_scene = ExtResource("2_4w1rq")
equipment_slot_type = 1
bonus_attack = 0.5
id = "1"
item_name = "Sword"
description = "A wooden sword, as simple as they come."
```

**Verified** failure:

```
ERROR: Cannot open file 'res://Scenes/Items/Weapons/01_sword.tscn'.
ERROR: res://Resources/Items/Weapons/01Sword.tres:8 - Parse Error:
       [ext_resource] referenced non-existent resource
```

Four things to fix:

- **`weapon_scene` points at a deleted file.** Repoint at `01sword.tscn`.
- **`id = "1"`** — renamed from `01sword` during the file rename. Too generic for a
  registry key.
- **`equipment_slot_type = 1`** is the raw enum rather than `EquipmentSlot.Type.HAND`.
- **No `icon`**, and there are no item icon assets in the project.

`bonus_attack` dropped from `10.0` to `0.5`. Plausible as a testing change — note it
means the old acceptance test (`total_attack` reads `11.0` when the sword is worn) now
reads `1.5`.

### The weapon scenes

| Scene | Script | Shape |
| --- | --- | --- |
| `Scenes/Items/Weapons/01sword.tscn` | `base_weapon.gd` | `Model` → `sword_A2`, `Handle`, `HitboxComponent` |
| `Scenes/Items/Weapons/base_weapon.tscn` | `base_weapon.gd` | `Model` → `sword_A2`, `Handle` |

`01sword.tscn` is the real one — `Handle` marks the grip and `HitboxComponent` sits above
it, so the model authors at the origin and both the hand and the hitbox have somewhere to
go. **That is the shape to keep.**

`base_weapon.tscn` is a near-duplicate. Either delete it, or keep it as a template and
build per-weapon scenes from it.

`01_sword.tscn` was deleted in `a713c93` — correctly, since it was the bare script-less
model — but the `.tres` was not repointed. See
[P63](known-problems.md#p63--01swordtres-points-at-a-scene-that-no-longer-exists).

### base_weapon.gd

```gdscript
# Scripts/Items/Weapons/base_weapon.gd
class_name BaseWeapon
extends Node3D

var is_on_ground: bool = false

func _ready() -> void:
    pass # Replace with function body.

func _process(delta: float) -> void:
    pass
```

Still a stub. `is_on_ground` is a good name for the drop/hold duality — a weapon that
knows whether it is lying in the world or held should be what decides whether it
interacts or attacks. The generated `# Replace with function body.` comments are editor
scaffolding and should go.

---

## Hitbox / hurtbox

A second damage path, added alongside `Weapon → Attack → HealthComponent`. The dimensions
were recently corrected; the shape is still unresolved.

```gdscript
# Scripts/Components/hitbox_component.gd
class_name HitboxComponent
extends Area3D

@export var damage: float = 5

func _on_area_entered(area: Area3D) -> void:
    if area is HurtboxComponent:
        var attack = Attack.new()
        attack.damage = damage
        area.take_damage(attack)
```

```gdscript
# Scripts/Components/hurtbox_component.gd
class_name HurtboxComponent
extends Area3D

@export var health_component: HealthComponent

func take_damage(attack: Attack):
    if health_component:
        health_component.damage(attack)   # <-- HealthComponent has no damage()
```

Both are on physics layer 128 (`Components`, added in `f536401`). **No hurtbox exists
anywhere in the project**, so nothing has run.

**The two paths disagree about who owns damage.** `Attack.damage` is
`@export var damage := 1` and the existing path never sets it; `HitboxComponent.damage` is
a `float` defaulting to `5`; `HurtboxComponent.take_damage` wants an `Attack` object;
`HealthComponent.take_damage` wants a `float`. Three of four disagree.

Pick one:

- **`Attack` as the payload (current intent).** Add `take_damage(attack: Attack)` to
  `Scripts/Components/health_component.gd` and keep crit logic near the contact point.
  `Attack` then stops being a moving sensor and becomes a damage descriptor — a larger
  refactor of [Combat](combat.md).
- **A number (minimal change).** The hurtbox becomes
  `func take_damage(damage: float): health_component.take_damage(damage)` and the hitbox
  stops allocating an `Attack`. The crit roll then has nowhere to live.

Either way, both paths should converge on **one** function. Also note `Attack.new()` is
called without adding the node to the tree, so `_ready()` never runs — harmless for a pure
data carrier, but it means `Attack` is being used as a struct.

---

## Saving

### The chain that works

```
SaveGame (Resource, saved)
├── player_stats (PlayerStats, saved)
│   └── inventory (Array[EquipmentData], saved)
└── game_data (GameData, saved)
```

`InventoryManager` is a `Node` hanging off the player. It never reaches a
`ResourceSaver`, so its `@export`ed `storage` and `equipment` are in no save file at all.
`@export` does not mean "saved".

```gdscript
# Scripts/Characters/Player/player_script.gd
func populate_save_data(target: PlayerStats) -> void:
    ...
    target.inventory         = inventory_manager.export_inventory()

func load_from_save_data(source: PlayerStats) -> void:
    if source == null:
        print("Save not loaded. No source in load_from_save_data.")
        return
    player_stats = source.duplicate(true) as PlayerStats
    inventory_manager.restore_inventory(source.inventory)
    _on_inventory_changed()
```

The ordering is load-bearing. `restore_inventory()` must run **before**
`_on_inventory_changed()`, or a loaded save comes back wearing the right equipment with
none of its bonuses.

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

`restore_inventory()` reconstructs the slot from `equipment_slot_type`, which is why
`NONE` items are skipped. The consequence: **a `NONE` item that was somehow equipped is
silently dropped on load.**

### What is decided

**1. The save carries the backpack as well as what is worn.** `export_inventory()`
returns equipped items only. `storage` is a fixed-length array with holes, so it needs
its own container and a slot-preserving encoding.

**2. Items are identified by `id`, resolved through a registry — not by resource path.**

Items currently serialise as `ext_resource` **path references**:

```ini
inventory = Array[ExtResource("2_871wd")]([ExtResource("3_knb58")])
```

Path references are correct behaviour — the `.tres` stays the single source of truth and
a rebalance propagates to every save. The consequence to plan around: **moving or
renaming an item `.tres` breaks every save that referenced it.**

That is no longer hypothetical. `sword.tres` → `01Sword.tres` changed the resource path,
so any save written before the rename can no longer resolve its sword — while the save
format still carries the old path.

### The registry

There is **no registry in the project today.** One is needed:

```gdscript
# Scripts/Managers/item_registry.gd — autoload `ItemRegistry`, no class_name
extends Node

var _items: Dictionary = {}      ## String id -> ItemData

func register(item: ItemData) -> void:
    if item == null or item.id.is_empty():
        push_warning("Item with no id: " + str(item))
        return
    if _items.has(item.id):
        push_warning("Duplicate item id: " + item.id)
        return
    _items[item.id] = item

func get_item(id: String) -> ItemData:
    return _items.get(id, null)

func has_item(id: String) -> bool:
    return _items.has(id)
```

- **How items get registered.** Scanning `Resources/Items/` recursively at boot is the
  zero-maintenance option: adding a `.tres` file is enough. An explicit
  `@export var items: Array[ItemData]` on the autoload is greppable but needs editing
  every time an item is added. Scan.
- **When to scan.** The registry is an autoload, so it loads before the main scene.
  `DirAccess` on `res://` works at boot — but resources are only included in a `.pck` if
  something references them, and an unreferenced `.tres` may be stripped. **There is no
  `export_presets.cfg` in the repo**, so this has never been tested against an export.
  Add an explicit list, or verify the scan survives a build before relying on it.
- **Naming.** Autoload scripts follow the project rule: the node name is the script's
  identity and the script gets **no `class_name`** — `SaveManager` and `SettingsManager`
  are both bare names for this reason.

### The save shape

Ids are robust, but `storage` is a **sparse fixed-length array** and slot position is
meaningful to the UI. Two arrays, both indexed by position:

```gdscript
# Scripts/Resources/player_stats.gd
@export var equipped_ids: Array[String] = []   ## index == EquipmentSlot.Type value, "" = empty
@export var storage_ids: Array[String] = []    ## index == storage slot,           "" = empty
```

Indexed rather than appended, so a bag with holes survives with its layout intact. `""` as
the empty marker, not `null`, because a typed `Array[String]` cannot hold null.

This replaces the current `inventory: Array[EquipmentData]` on `PlayerStats`. The `Player`
bridge becomes id → resolve → apply, and `Scripts/Managers/inventory_manager.gd` gains
`export_equipped_ids()`, `export_storage_ids()` and `restore_from_ids()`. Full snippets in
[the guide, Part 8](item-drops-and-inventory-ui.md#part-8--saving--⬜-todo).

**`_on_inventory_changed()` must stay last.** A loaded save that comes back wearing the
right equipment with none of its bonuses is the failure mode to watch for.

**Unknown ids must be skipped, not fatal.** If a save references an id the registry does
not have, restore it as empty and carry on. A hard error there would make one bad save
permanently unbootable.

### Stacking: deferred

**Decided: skip stacking for now.** `is_stackable` and `max_stack_size` stay declared and
unused. One `ItemData` instance per occupied slot, no quantities.

The cost of deferring, stated so it is a decision rather than an oversight: five identical
swords take five slots, so `max_stack_size = 20` on a `+10 attack` sword means 20 slots
for 200 attack, and the save grows one entry per item. When stacking arrives it is a
`quantity` field beside the id, in the id arrays above.

---

## Where to put new things

| Kind | Where | Notes |
| --- | --- | --- |
| Item resource | `Resources/Items/<Category>/<name>.tres` | |
| Weapon resource | `Resources/Items/Weapons/<name>.tres` | script = `WeaponData` |
| Weapon scene | `Scenes/Items/Weapons/<n><name>.tscn` | pick one casing |
| Item scripts | `Scripts/Items/` | ✅ item code now lives in one tree |
| Weapon scripts | `Scripts/Items/Weapons/` | `weapon_data.gd`, `base_weapon.gd` |
| Pickup scene | `Scenes/Items/item_pickup.tscn` | ✅ |
| Hitbox / hurtbox | `Scripts/Components/`, `Scenes/Components/` | components, not items |
| Inventory panel | `Scripts/UI/inventory_panel.gd`, `Scenes/UI/` | ⬜ does not exist |
| Item icons | `Assets/2D/Items/` | ⬜ does not exist |
| Registry | `Scripts/Managers/item_registry.gd` → autoload `ItemRegistry` | ⬜ does not exist |

**On the pickup location.** It was built under `Scripts/Components/` and has since moved
to `Scripts/Items/`, which resolves the earlier split — item code is now in one tree,
components in another. That is the right arrangement.

Filenames are snake_case matching the `class_name` (`item_pickup.gd` → `ItemPickup`).
Every `.gd` under `Scripts/` needs a matching `.uid`; the editor generates them on import.

---

## Checklist

**Fix first — nothing downstream is observable:**

- [ ] [P63](known-problems.md#p63--01swordtres-points-at-a-scene-that-no-longer-exists) repoint `01Sword.tres` at `01sword.tscn`
- [ ] [P67](known-problems.md#p67--_spawn_room_loot-is-never-called) call `_spawn_room_loot()` from `base_room.gd`
- [ ] [P68](known-problems.md#p68--room-loot-assigns-item-after-add_child) assign `pickup.item` **before** `add_child()`
- [ ] [P69](known-problems.md#p69--no-roomdata-resource-sets-a-loot-table) set `loot_table` / `loot_count` on at least one room
- [ ] [P70](known-problems.md#p70--nine-room-scenes-have-no-item-spawn-markers) add `ItemSpawnMarkers` to the nine remaining rooms
- [ ] [P59](known-problems.md#p59--hurtbox-calls-a-healthcomponent-method-that-does-not-exist) reconcile `damage(attack)` with `take_damage(float)`
- [ ] [P64](known-problems.md#p64--the-has_method-guard-makes-the-interact-contract-silent) revert the `has_method` guard
- [ ] [P65](known-problems.md#p65--current_interactable-is-never-cleared-after-an-interaction) restore `current_interactable = null`, before the call
- [ ] [P66](known-problems.md#p66--an-empty-itempickup-is-parented-to-the-shopkeeper) remove or populate the shopkeeper's pickup

Done:

- [x] Delete `InventoryManager.player` / `.player_stats` — resolves P45
- [x] `equip_item()`: capacity check before mutation — resolves P51
- [x] Add `remove_item()`
- [x] Add `export_inventory()` / `restore_inventory()`, wired into the save bridge
- [x] Recompute bonuses **after** `restore_inventory`
- [x] `add_item()` / `remove_item()` emit `stats_changed`
- [x] `inventory_rejected` emitted on all three `equip_item()` failures
- [x] `WeaponData : EquipmentData` with `weapon_scene`
- [x] `InteractComponent` on layer 16, `PlayerInteractComponent` masking 16
- [x] Fix `_on_area_exited` — resolves P34
- [x] Fix the `interact` input — resolves P24
- [x] `ItemPickup` scene + script, with a working `_player_inventory()` — resolves P57
- [x] `HitboxComponent` / `HurtboxComponent` are 3D — resolves P58, P60
- [x] Treasure room marker renamed — resolves P61
- [x] `_spawn_room_loot()` written — partly resolves P62
- [x] `room_data` plumbed from `GameManager`

Housekeeping:

- [ ] Delete the debug `print` in `player_interact_component.gd`
- [ ] Delete `Scripts/Utility/state.gd` — [P43](known-problems.md#p43--scriptsutilitystategd-is-orphaned)
- [ ] Delete the `E` debug stat mutation in `player_script.gd` — [P14](known-problems.md#p14--debug-stat-mutation-ships-in-the-interact-handler)
- [ ] Delete one of `base_weapon.tscn` / `01sword.tscn`
- [ ] Fix `id = "1"` on the sword
- [ ] Use `EquipmentSlot.Type.HAND` instead of `1`
- [ ] Strip the generated `# Replace with function body.` comments from `base_weapon.gd`
- [ ] Delete `ItemData.model` — superseded by `WeaponData.weapon_scene`

Saving:

- [ ] Add the `ItemRegistry` autoload
- [ ] Add `PlayerStats.equipped_ids` / `.storage_ids`, drop `inventory: Array[EquipmentData]`
- [ ] Add `export_equipped_ids()` / `export_storage_ids()` / `restore_from_ids()`
- [ ] Skip unknown ids on restore rather than erroring
- [ ] **Bump `SaveGame.CURRENT_VERSION`** — it destroys every existing save

Still unbuilt — all in [the guide](item-drops-and-inventory-ui.md):

- [ ] A drop action for a carried item
- [ ] A real enemy death path, then enemy drops
- [ ] Icons, then the inventory panel
- [ ] `BoneAttachment3D` on `hand.R`, and the equipped weapon follows `stats_changed`
- [ ] Wire `Attack.damage` to `total_attack` — without it the sword is cosmetic