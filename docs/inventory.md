# Inventory

The **current state** of the item, equipment and inventory layer: what it is, what
works, what is decided, and what is left.

This is a **reference**. For the build order — how to add pickups, a screen, and a
weapon in the player's hand — see
[Item drops, inventory UI, and weapon visuals](item-drops-and-inventory-ui.md).

Everything here was re-derived from the source at HEAD `2816433` plus the
uncommitted working-tree changes described in [Working tree](#working-tree).
Statements marked **verified** were confirmed by running Godot 4.7.2 headlessly
rather than by reading it.

---

## Status

| | State |
| --- | --- |
| Item data model (`ItemData` / `EquipmentData` / `EquipmentSlot`) | ✅ sound |
| `equip_item()` / `unequip_slot()` slot validation | ✅ works |
| Equipment → `PlayerStats` bonuses | ✅ works, idempotent |
| `add_item()` / `remove_item()` capacity + `-> bool` | ✅ works, **and now emit `stats_changed`** |
| `equip_item()` cannot destroy an item | ✅ fixed |
| Rejection feedback (`inventory_rejected`) | ✅ signal added and emitted |
| `export_inventory()` / `restore_inventory()` round-trip | ✅ works, **equipped only** |
| `PlayerStats.inventory` is written | ✅ wired |
| **`ItemData.id` / `WeaponData` resource** | ✅ landed — see [Weapons](#weapons) |
| **Pickup scene + physics layers** | ⚠️ built, **broken** — see [Problems](#problems) |
| **Room loot markers** | ⚠️ built, **one room misspelled** |
| **Item id registry** | ❌ does not exist — **decided**, see [Saving](#saving) |
| **Backpack on the save** | ❌ not carried — **decided**, see [Saving](#saving) |
| **Anything actually spawns a pickup** | ❌ collected, then unused |
| **A pickup can be collected** | ❌ `_player_inventory()` is a stub |
| **Hurtbox / hitbox damage path** | ❌ **does not compile as a node** |
| **Inventory UI** | ❌ does not exist |
| **Item icons** | ❌ none in the project |
| **Weapon model in the hand** | ❌ no socket, and the `.tres` points at the wrong scene |

> **Nothing in the pickup chain works end to end yet.** The scenes, layers, markers and
> resources are all in place, which is real progress — but a pickup cannot be collected
> and a hurtbox cannot be instantiated. Nine defects, all in
> [Problems](#problems), each with the file and a verification note.

---

## Problems

Nine defects in the new code, ordered by how much they block. All were confirmed by
running Godot 4.7.2 headlessly unless marked otherwise.

### I1 — `_player_inventory()` returns `null` — **nothing can be picked up**

`Scripts/Components/item_pickup.gd`:

```gdscript
func _player_inventory() -> InventoryManager:
    return null
```

The reach-up is still the guide's stub. `on_interact()` therefore always takes the
`inventory == null` branch and returns. **Every pickup in the game is inert.**

**Verified** — instantiating `item_pickup.tscn` in an empty scene:

```
class          = Node3D / ItemPickup
_player_inventory() -> <null>
item is null   = true
still alive after on_interact = true
```

The fix is the one from [the guide](item-drops-and-inventory-ui.md#part-1--the-pickup-scene--built-one-defect-from-working):

```gdscript
func _player_inventory() -> InventoryManager:
    var player := get_tree().get_first_node_in_group("player") as Player
    return player.inventory_manager if player else null
```

Note `player` is the property name, not `inventory` — see
[the stale doc claim](#the-stale-doc-claim).

### I2 — `HurtboxComponent` is an `Area2D` script on an `Area3D` node — **it cannot be instantiated**

`hurtbox_component.gd` declares `extends Area2D`. `hurtbox_component.tscn` creates an
`Area3D`. Godot refuses:

```
ERROR: Script inherits from native type 'Area2D', so it can't be assigned to an
object of type 'Area3D'.
   at: instance_create (modules/gdscript/gdscript.cpp:419)
```

**Verified.** This is not a warning — the node fails to instantiate, so anything
instancing `hurtbox_component.tscn` gets a null child. `hitbox_component.gd` is
correctly `Area3D`; only the hurtbox has the wrong dimension.

Fix: `extends Area3D`.

### I3 — `hurtbox_component.gd` calls a method that does not exist

```gdscript
func take_damage(attack: Attack):
    if health_component:
        health_component.damage(attack)
```

`HealthComponent` has **`take_damage(amount: float)`** — there is no `damage()` method.
This throws the first time a hurtbox is actually hit.

Note the shape change too: the existing pipeline is
`Attack → HealthComponent.take_damage(float)`, and `Attack.damage` is a hardcoded `1`.
Passing an `Attack` object through the hurtbox is a reasonable *direction* — it lets a
crit roll happen at the point of contact — but then `take_damage()` needs a matching
overload or the call needs to become `take_damage(attack.damage)`. **Decide which.**
See [Hitbox / hurtbox](#hitbox--hurtbox) below.

### I4 — `_on_area_entered(area: Area2D)` in a 3D hitbox

`hitbox_component.gd` is an `Area3D` and its handler is typed `Area2D`. `area_entered`
passes an `Area3D`. The `is HurtboxComponent` check will not behave as intended once
I2 is fixed, because the parameter type is wrong for the signal.

Fix: `_on_area_entered(area: Area3D) -> void`.

### I5 — The treasure room's marker is named `ItemSpawnMarker`, not `ItemSpawnMarkers`

`BaseRoom` looks for `ItemSpawnMarkers` (plural). `base_room.tscn` uses the plural.
`01_treasure_room.tscn` uses the **singular** — so `get_node_or_null` returns `null` and
the room collects nothing.

**Verified** — both rooms loaded side by side:

```
== treasure room ==
  ItemSpawnMarkers found = <Object#null>
  ItemSpawnMarker  found = ItemSpawnMarker:<Node3D#48117057069>
  item_spawners.size()   = 0        <-- markers exist in the scene, but are not found
  door_spawners.size()   = 2
== base_room ==
  item_spawners.size()   = 1
```

This is **the same bug class as P49** — three combat rooms name their spawn marker
`SpawnPosition` and silently dump the player at the world origin. Here the failure is
softer: `get_node_or_null` returns null, the room collects zero markers, and no loot
ever appears. Nothing errors.

**Rule worth adopting: `get_node_or_null` hides typos.** A hard `$ItemSpawnMarkers`
would have thrown on load and named the culprit. The null guard is right for
*optional* containers and wrong for *required* ones. The container is only optional
until you have added it everywhere.

### I6 — `room_data` is assigned but never read

`GameManager` now does `new_level.room_data = data`, and `BaseRoom` declares
`@export var room_data: RoomData`. Nothing consumes it. `RoomData` has gained
`loot_table` and `loot_count` — also unread.

**Verified** — `room_data` is `<null>` on a directly-instantiated room, and grep finds
no reader outside the assignment.

So the loot-table chain is: declared on the resource, plumbed onto the room, and then
stops. `_ready()` collects `item_spawners` into an array that nothing iterates.

### I7 — `item_spawners` is collected and never used

`BaseRoom._ready()` fills `item_spawners` from the markers. There is no spawn function.
Nothing instantiates `item_pickup`, so the `preload` of `item_pickup.tscn` is unused
too.

The spawn loop is the missing piece — see
[the guide, room placement](item-drops-and-inventory-ui.md#part-3--placing-items-in-rooms--built-two-defects-from-working).

### I8 — `01Sword.tres` points at the old, script-less `01_sword.tscn`

Two weapon scenes now exist and they differ by a single character of filename:

| Scene | Script | Contents |
| --- | --- | --- |
| `Scenes/Items/Weapons/01_sword.tscn` | **none** | bare `sword_A.gltf` child |
| `Scenes/Items/Weapons/01sword.tscn` | `base_weapon.gd` | `Model`, `Handle`, `HitboxComponent` |

`01Sword.tres` resolves to the **first** one.

**Verified:**

```
weapon_scene = res://Scenes/Items/Weapons/01_sword.tscn
id='1'  slot=1  bonus_attack=0.5
Nonexistent function 'get_global_name' in base 'Nil'   # the scene has no script
```

So a spawned sword has no `BaseWeapon` behaviour, no `Handle`, and no hitbox. Repoint
the `.tres` at `01sword.tscn` and delete `01_sword.tscn`.

This is a **case-sensitivity trap** — the exact class
[Conventions](conventions.md#case-sensitive-paths) warns about. Two files differing only
in case are indistinguishable on Windows and macOS, so a rename will behave differently
per platform. Pick one name and delete the other.

### I9 — Debug `print` left in the interact hot path

```gdscript
func _on_area_exited(area: Area3D) -> void:
    if area != current_interactable:
        print("hehehuhu: ", area)
        return
```

A raw `print` that fires on **every** area exit of every non-tracked interactable,
forever, to the engine log rather than `DebugUI`. There are already two such prints in
this file, flagged in
[Known problems](known-problems.md#p36--item-and-resource-housekeeping).

---

## Mistakes worth not repeating

Patterns from the problems above that cost time here or will cost time later.

### Reaching for a stub and leaving it

`_player_inventory()` was written as `return null` — the shape of the guide's
placeholder, minus the placeholder marker. There is no `TODO`, no comment, nothing to
distinguish it from an intentional early-return. **A stub that returns a constant
should say so**, or it reads as a deliberate design decision and the next person trusts
it. This is the same failure as the misspelled save bridge in
[P9](known-problems.md#p9--the-duck-typed-bridge-cannot-tell-a-no-op-from-a-no-op-that-works),
which has now happened three times in this project.

The general rule: **return a sentinel that is obviously wrong, not one that is quietly
right-looking.** `return null` on a function typed `-> InventoryManager` is the right
shape; what is missing is the comment.

### `get_node_or_null` on a container that must exist

Covered in [I5](#i5--the-treasure-rooms-marker-is-named-itemspawnmarker-not-itemspawnmarkers).
The guard converts a loud load-time error into a silent runtime absence. Use it for
genuinely optional things; use `$` for things that are part of the contract.

### Two files differing only in case

Covered in [I8](#i8--01swordtres-points-at-the-old-script-less-01_swordtscn).
`01_sword.tscn` and `01sword.tscn`. On Linux both exist; on Windows they are the same
file. Any rename touching either behaves differently per platform.

### A 2D component in a 3D project

`extends Area2D` on an `Area3D` node. There is no 2D node in this game — it is
Forward Plus, 3D physics, Jolt, and every other component script is 3D. The hurtbox was
likely copied from a 2D project (the codebase already contains code adapted from an
earlier project, per
[Conventions](conventions.md#code-that-came-from-elsewhere)). Check the `extends` line
against the scene you are instancing it into.

### Passing an object where a number was expected

`health_component.damage(attack)` against a component whose method is
`take_damage(amount: float)`. The `Attack` object carries the right information, but the
callee never agreed to receive it. Changing the *shape* of a call means touching the
callee too — and here nothing does, so the branch is unreachable and untested.

---

## Working tree

`HEAD` is `2816433` (*HUD fix and optimisation*). 24 tracked files are modified, one is
deleted, and 12 paths are new. **None of this is committed.**

### Modified

**`Scripts/Managers/inventory_manager.gd`** — five changes, all correct:

1. The two dead `@onready` back-references are **deleted**. Resolves
   [P45](known-problems.md#p45--inventorymanager-carries-two-dead-stale-onready-back-references).
2. `equip_item()` checks capacity **before** it mutates anything. Resolves
   [P51](known-problems.md#p51--equipping-while-the-backpack-is-full-destroys-the-item).
3. `remove_item()` added, plus `export_inventory()` / `restore_inventory()`.
4. **`add_item()` and `remove_item()` now emit `stats_changed`** — the guide's
   prerequisite 0.1, done.
5. **`signal inventory_rejected(reason: String)` added** and emitted from all three
   `equip_item()` failure paths — the guide's prerequisite 0.2, done.

**`Scripts/Characters/Player/player_script.gd`** — the save bridge is rewired, and the
`interact` input bug is fixed:

```gdscript
if event.is_action_pressed("interact"):    # was Input.is_action_just_pressed(...)
    %PlayerInteractComponent.interact()
```

That resolves [P24](known-problems.md#p24--inputis_action_just_pressed-inside-_unhandled_input-fires-more-than-once).

The save bridge:

```gdscript
func populate_save_data(target: PlayerStats) -> void:
    ...
    target.inventory         = inventory_manager.export_inventory()   # was: player_stats.inventory.duplicate(true)

func load_from_save_data(source: PlayerStats) -> void:
    if source == null:
        print("Save not loaded. No source in load_from_save_data.")
        return
    player_stats = source.duplicate(true) as PlayerStats
    inventory_manager.restore_inventory(source.inventory)
    _on_inventory_changed()
```

The ordering is load-bearing. `restore_inventory()` must run **before**
`_on_inventory_changed()`, or a loaded save comes back wearing the right equipment
with none of its bonuses — `duplicate(true)` wipes the whole `bonus_*` layer.

The dead commented-out `#var inventory: Array[EquipmentData] = []` line is also gone.

**`Scripts/Resources/player_stats.gd`** — comment only, no behaviour change.

**`Scripts/Components/interact_component.gd`** — a `has_method` guard was added:

```gdscript
func interact():
    var parent : Node3D = get_parent()
    if parent.has_method("on_interact"):
        parent.on_interact()
```

**This is a regression, not a fix.** The project convention is explicit that a
duck-typed contract should fail loudly and late rather than silently:
[Conventions](conventions.md#duck-typed-contracts-fail-silently). With this guard, an
interactable whose parent is missing `on_interact()` now **does nothing at all, with no
error** — strictly worse than the throw it replaced. The documented recommendation is to
declare `on_interact()` as a no-op on a shared base class so the type catches it. Revert
the guard.

**`Scripts/Components/player_interact_component.gd`** — the unconditional-exit bug is
fixed correctly:

```gdscript
func _on_area_exited(area: Area3D) -> void:
    if area != current_interactable:
        print("hehehuhu: ", area)      # debug, remove
        return
    game_ui.hide_all()
    current_interactable = null
```

Resolves [P34](known-problems.md#p34--playerinteractcomponent_on_area_exited-is-unconditional).

But **`current_interactable = null` was commented out of `interact()`:**

```gdscript
func interact() -> void:
    if current_interactable != null:
        game_ui.hide_interact_icon()
        current_interactable.interact()
        #current_interactable = null
```

The likely reason is that a successful pickup `queue_free()`s itself, so clearing the
reference to a dying node feels wrong. But the consequence is that **one interactable
can now be triggered repeatedly** — press `E` twice on the shopkeeper and you get two
dialogue lines; press `E` on a pickup whose `add_item()` failed and it retries. It also
means the interact icon, hidden by `hide_interact_icon()`, never comes back while you
remain in range, because only `area_exited` or another `area_entered` restores it.

The correct shape is to clear the reference **and** let the pickup free itself:

```gdscript
func interact() -> void:
    if current_interactable == null:
        return
    var target := current_interactable
    current_interactable = null          # clear first — target may free itself
    game_ui.hide_interact_icon()
    target.interact()
```

**`Scenes/Components/interact_component.tscn`** — layers are now correct:

```
collision_layer = 16     # Interactable
collision_mask  = 0      # it never needs to detect anything
```

**`Scenes/Components/player_interact_component.tscn`**:

```
collision_layer = 0
collision_mask  = 16     # Interactable
```

**Verified:** `player sees layer16? true`. This is exactly the guide's recommended
Option A and it is correctly done.

**`Scripts/Utility/Generation/base_room.gd`** — both marker lookups are now null-guarded
and `item_spawners` is collected. `@export var room_data: RoomData` added. See
[I5](#i5--the-treasure-rooms-marker-is-named-itemspawnmarker-not-itemspawnmarkers),
[I6](#i6--room_data-is-assigned-but-never-read) and
[I7](#i7--item_spawners-is-collected-and-never-used).

**`Scripts/Managers/game_manager.gd`** — one line added, correct direction:

```gdscript
level_container.add_child(new_level)
new_level.room_data = data
```

**`Scripts/Resources/room_data.gd`** — `loot_table: Array[ItemData]` and
`loot_count: int` added. Unused so far.

**`Scenes/Levels/Rooms/base_room.tscn`** — gains `ItemSpawnMarkers` with one
`ItemSpawn1`. Correct name.

**`Scenes/Levels/Rooms/Treasure/01_treasure_room.tscn`** — gains `ItemSpawnMarker`
(**singular**) with one `ItemSpawn`. See
[I5](#i5--the-treasure-rooms-marker-is-named-itemspawnmarker-not-itemspawnmarkers).

**`Scenes/Characters/NPC/Shopkeeper.tscn`** — an `ItemPickup` node was added as a child
of the shopkeeper, complete with its own `Model`, `InteractComponent` and
`CollisionShape3D`. **`item` is not set**, so it is inert — but it *does* put a second
`InteractComponent` in range of the player standing at the counter, and
`PlayerInteractComponent._on_area_entered` overwrites `current_interactable`
unconditionally. Depending on entry order the player now tracks the **empty pickup**
instead of the shopkeeper and gets no dialogue. Either give it an item or remove it.

**`Scripts/UI/game_ui.gd`** — `inventory_full()` added. It only calls `DebugUI.print`,
and nothing calls it — `item_pickup.gd` prints directly. Fine as a stub.

**`project.godot`** — a new physics layer: `3d_physics/layer_8="Components"` (bit
128). Used by the hitbox and hurtbox.

### Deleted

**`Resources/Items/Weapons/sword.tres`** — replaced by `01Sword.tres`. Note the rename
also changed the `id` from `01sword` to `"1"` and `bonus_attack` from `10.0` to `0.5`.
The weaker value is presumably deliberate for testing; `"1"` is a poor id.

### New, untracked

**`Scripts/Items/Weapons/weapon_data.gd`** — the guide's 0.4, landed exactly as specified:

```gdscript
class_name WeaponData
extends EquipmentData

@export var weapon_scene: PackedScene
```

**`Resources/Items/Weapons/01Sword.tres`**:

```ini
[resource]
script = ExtResource("1_ju4sm")
weapon_scene = ExtResource("2_4w1rq")
equipment_slot_type = 1
bonus_attack = 0.5
id = "1"
item_name = "Sword"
description = "A wooden sword, as simple as they come."
```

Three notes: `weapon_scene` points at the **wrong scene** ([I8](#i8--01swordtres-points-at-the-old-script-less-01_swordtscn));
`equipment_slot_type = 1` is still the raw enum rather than
`EquipmentSlot.Type.HAND`; and `id = "1"` is too generic to be a useful registry key.

**`Scenes/Items/Weapons/01sword.tscn`** — the real weapon scene, and the shape is right:

```
01Sword (Node3D, base_weapon.gd)
├── Model (Node3D)
│   └── sword_A2 (instance of sword_A.gltf)
├── HitboxComponent (instance of Scenes/Components/hitbox_component.tscn)
│   └── CollisionShape3D (CapsuleShape3D, offset y = 0.826)
└── Handle (Marker3D)
```

`Handle` marks the grip and `HitboxComponent` sits above it — a proper weapon now, with
the model at the origin and the hitbox where the blade is. **Keep this shape.** It is
the scene `01Sword.tres` should point at.

**`Scenes/Items/Weapons/base_weapon.tscn`** — the earlier template, still present and
still a `BaseWeapon` with `Model` + `Handle`. Now a sibling of `01sword.tscn` rather
than its parent; one of the two is redundant.

**`Scripts/Components/item_pickup.gd`** and **`Scenes/Components/item_pickup.tscn`** —
the guide's Part 1, landed nearly as written:

```
ItemPickup (Node3D, item_pickup.gd)
├── Model (Node3D)
├── InteractComponent (instance of interact_component.tscn)
└── CollisionShape3D (BoxShape3D 0.5³)
```

Three deviations from the guide: the script and scene live under `Scripts/Components/`
and `Scenes/Components/` rather than `Scripts/Items/` and `Scenes/Items/Pickups/`; there
is no `groups=["pickup"]`; and the fallback to `WeaponData.weapon_scene` is there as
designed. **The critical deviation is that `_player_inventory()` is a stub** — see
[I1](#i1--_player_inventory-returns-null--nothing-can-be-picked-up).

Note that `ItemPickup._ready()` unconditionally calls `_instantiate_model()`, and
`$Model` is an `@onready`. Instantiating the script bare with `.new()` throws
`Node not found: "Model"` and then `Cannot call method 'add_child' on a null value`.
**Verified.** Not a problem while everything goes through the scene, but it means the
class is not independently constructible.

**`Scripts/Components/hitbox_component.gd`** and **`hurtbox_component.gd`**, plus their
scenes — a new damage path, both on physics layer 128 (`Components`):

```gdscript
class_name HitboxComponent
extends Area3D

@export var damage: float = 5

func _on_area_entered(area: Area2D) -> void:      # wrong type for a 3D signal
    if area is HurtboxComponent:
        var attack = Attack.new()
        attack.damage = damage
        area.take_damage(attack)
```

See [I2](#i2--hurtboxcomponent-is-an-area2d-script-on-an-area3d-node--it-cannot-be-instantiated),
[I3](#i3--hurtbox_componentgd-calls-a-method-that-does-not-exist) and
[I4](#i4--_on_area_enteredarea-area2d-in-a-3d-hitbox). **Nothing instances either
component except `01sword.tscn`'s hitbox, and no hurtbox exists anywhere in the
project**, so the path has never run.

---

## Hitbox / hurtbox

A second, parallel damage path, separate from the existing
`Weapon → Attack → HealthComponent` one. Worth understanding before building on it,
because the two do not currently meet.

**The existing path** (`[Combat](combat.md)`): `Weapon.attack()` instantiates an
`Attack` `Area3D`, adds it to the world, and it damages whatever `body_entered` reports
via `HealthComponent.find_on()`.

**The new path**: a `HitboxComponent` on the weapon reports `area_entered`, looks for a
`HurtboxComponent`, and passes an `Attack` to it.

The new path is the better shape — it is area-to-area rather than sweeping a sensor
through the world, and it puts the crit roll at the point of contact instead of in the
projectile. But the two designs disagree about who owns damage:

- `Attack.damage` is `@export var damage := 1` and the existing path never sets it.
- `HitboxComponent.damage` is a `float` defaulting to `5`.
- `HurtboxComponent.take_damage(attack: Attack)` wants the whole object.
- `HealthComponent.take_damage(amount: float)` wants a number.

**Three of those four disagree.** Pick one:

- **`Attack` as the payload (current intent).** Add
  `func take_damage(attack: Attack)` to `HealthComponent` and keep crit logic near the
  contact point. Then `Attack` stops being a moving sensor and becomes a damage
  descriptor, which is a much larger refactor of `[Combat](combat.md)`.
- **A number (minimal change).** `hurtbox_component.gd` becomes
  `func take_damage(damage: float): health_component.take_damage(damage)` and the
  hitbox stops allocating an `Attack`. The crit roll then has nowhere to live.

Whichever you pick, the two paths should converge on **one** function. Having both a
weapon-spawned `Attack` and a weapon-mounted `HitboxComponent` means two sources of
truth for what a hit is.

Two further notes: `Attack.new()` is called without adding the node to the tree, so
`_ready()` never runs and `hit_bodies` / the `body_entered` connection never exist —
harmless for a pure data carrier, but it means `Attack` is being used as a struct.
And `HitboxComponent`/`HurtboxComponent` is a **new name for the existing
`Attack`/`HealthComponent` responsibility split**, so `project.godot`'s new layer 8
(`Components`) overlaps layer 3 (`Enemy`) conceptually. Decide whether components get
their own layer or reuse the existing ones.

---

## The data model

| File | Class | Role |
| --- | --- | --- |
| `Scripts/Resources/item_data.gd` | `ItemData` | Identity, presentation, world model |
| `Scripts/Resources/equipment_data.gd` | `EquipmentData` | `ItemData` + slot type + ten stat bonuses |
| `Scripts/Resources/equipment_slot.gd` | `EquipmentSlot` | An enum of eight slot types. **Not** a `Resource` |
| `Scripts/Items/Weapons/weapon_data.gd` | `WeaponData` | `EquipmentData` + `weapon_scene`. **New** |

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

`id` exists **specifically for saving** and the sword sets one — but the rename from
`sword.tres` to `01Sword.tres` also changed it from `01sword` to `"1"`. That is too
generic for a registry key: `"1"` is exactly the kind of id two authors would collide
on, and a collision means a player's saved ring silently resolves to a saved sword. See
[Saving](#saving).

`id` is currently unused by any code — but it is the field the save format is being
built on, so it matters more than it looks.

`model` is now unused: the sword's reference moved to `WeaponData.weapon_scene`. The
field is still declared and still inherited by everything.

`name` is **`item_name`**, not `name` — renamed in `a38d196`, which is why the sword
resource reads `item_name = "Sword"`. `Resource` does not declare `name` (only `Node`
does), so the old version worked, but any code treating an `ItemData` as a node would
have been surprised. Do not revert the rename.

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

**All ten bonus names match `PlayerStats` exactly.** That is the only reason
`update_equipment_bonuses()` works at all. Keep it true: adding an eleventh stat takes
**three** edits — `PlayerStats` (the `base_`, `bonus_` and `total_` layers),
`EquipmentData` (one export), and `update_equipment_bonuses()` (one line) — and
**all three, or the accumulation throws.**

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

A bare `class_name` with an enum, so it implicitly `extends RefCounted`. A legitimate
Godot pattern for a type namespace, with two consequences: it cannot be edited as an
`Object`-typed export, and it will not serialise on its own — which is why `equipment`
has to be a `Dictionary` rather than an array of typed slots.

`NONE` (0) is the default for a plain item that is not equipment. **Verified:** an item
with `equipment_slot_type = NONE` cannot be equipped into any slot.

`RING_1` and `RING_2` are **interchangeable** — `_is_valid_slot_for_item()` accepts
either for a ring-type item. Any UI must not hard-code a ring to one finger.

---

## InventoryManager

A `Node`, instantiated as a plain child of the player in `skellington.tscn` — **not** an
autoload. So there is exactly one per player, and it dies with the player.
`Player` reaches it as `@onready var inventory_manager: InventoryManager = $InventoryManager`.

```gdscript
class_name InventoryManager
extends Node

signal stats_changed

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
method uses `storage.find(null)` to locate a free slot, and the padding is what makes
that work. A `null` entry is an empty slot.

### Public API

| Method | Returns | Notes |
| --- | --- | --- |
| `add_item(item: ItemData)` | `bool` | `false` if the bag is full. **Does not** emit `stats_changed` |
| `remove_item(item: ItemData)` | `bool` | Linear scan, nulls the first match |
| `equip_item(item: EquipmentData, slot)` | `bool` | Emits `stats_changed` |
| `unequip_slot(slot)` | `bool` | Emits `stats_changed`. `false` if the bag is full |
| `get_equipped_items()` | `Array[EquipmentData]` | Properly typed — see below |
| `apply_equipment_bonuses(stats)` | `void` | Takes stats as an argument, never reaches for them |
| `export_inventory()` | `Array[EquipmentData]` | **Equipped only** |
| `restore_inventory(items)` | `void` | Rebuilds `equipment` from a flat array |

There is **no** `has_item`, no count query, no `is_full()`, no `move`/`swap`, and no
failure signal. `unequip_slot()` returning `false` with no way to tell why is the gap a
UI will hit first.

### What works

**Verified** against the real manager:

| Call | Result |
| --- | --- |
| `add_item(x)` × 25 into a fresh 20-slot manager | 20 return `true`, 5 return `false`, `storage.size()` stays **20** |
| `equip_item(sword, HAND)` | `true`, `total_attack` 1.0 → **11.0** |
| `equip_item(ring, HAND)` where ring is `RING_1` | `false`, logs `"Incorrect slot for item."` |
| `equip_item(ring, RING_1)` | `true` |
| `equip_item(null, HAND)` | `false`, logs `"No item."` — no crash |
| `equip_item(x, HAND)` with a full bag and `HAND` occupied | `false`, logs `"Backpack full."`, **nothing mutated** |
| `unequip_slot(HAND)` with a full bag | `false`, item stays equipped |

### The two paths that emit and the one that does not

`equip_item()` and `unequip_slot()` emit `stats_changed`. **`add_item()` and
`remove_item()` do not.** That is defensible — they do not change bonuses — but it means
**a UI connected only to `stats_changed` will not refresh when the bag changes.** Either
emit from those two as well, or have the UI refresh on both. This is the single most
likely "why is my inventory screen stale" bug.

`stats_changed` also does **not** fire after a save load. `Player._on_inventory_changed()`
applies bonuses directly without emitting, so a panel wired only to the signal shows
pre-load equipment on the frame the player spawns.

### equip_item() — the ordering rule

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
        return false          # <- capacity checked BEFORE any mutation

    storage.erase(item)

    if previous != null and previous != item:
        add_item(previous)    # <- cannot fail now

    equipment[target_slot] = item
    stats_changed.emit()
    return true
```

The capacity check sits **above** the first mutation. That is the whole fix, and it is
the correct shape: **validate first, mutate last**, so every failure path is a plain
early return rather than a rollback. See
[Conventions → a capacity constant is not a capacity](conventions.md#renaming-or-removing-a-property-on-a-shared-node).

Note the interaction: `storage.erase(item)` frees the slot the item came from, which is
what lets the displaced item go back into a bag that was previously full. The two lines
work as a pair — do not reorder them.

### apply_equipment_bonuses() takes stats as an argument

```gdscript
func apply_equipment_bonuses(stats: PlayerStats) -> void:
    if stats:
        stats.update_equipment_bonuses(get_equipped_items())
```

The manager is ignorant of `PlayerStats`; the player pushes into it. That is the correct
ownership direction and it is why the old `@onready` back-references could simply be
deleted rather than fixed. **Keep this shape.** The manager must never reach for the
player — see
[Conventions → Ownership goes one way](conventions.md#ownership-goes-one-way).

### Dictionary.values() cannot be passed to update_equipment_bonuses()

The parameter is `Array[EquipmentData]`; `values()` returns an untyped `Array`, and
GDScript does not narrow it at a call boundary. It is a **hard runtime error**, not a
coercion:

```
SCRIPT ERROR: Invalid type in function 'update_equipment_bonuses' in base
'Resource (PlayerStats)'. The array of argument 1 (Array) does not have the same
element type as the expected typed array argument.
```

`get_equipped_items()` exists to build the typed array properly. Do not bypass it.

### `equipment` is a Dictionary and that is a latent save problem

Keyed by enum ints. It will not survive serialisation as itself — enum keys do not round-trip
through `ResourceSaver` in a usable way. This is invisible today because the dictionary
is never handed to a `ResourceSaver`. It matters as soon as it is, and is the reason
[the save design](#saving) stores ids rather than serialising `equipment` directly.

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

1. **`Dictionary.values()` cannot be passed to `update_equipment_bonuses()`.** See above.
2. **`duplicate()` wipes `bonus_*`.** They are plain script variables, not exported
   properties, so they are not part of stored state. **Verified:** a `PlayerStats` with
   `total_attack = 11.0` duplicates to `1.0`. That is why `_on_inventory_changed()` runs
   after `load_game` and not only on change.
3. **Never write to `total_*`.** Getter-only. Assignment is **silently ignored** —
   `total_attack = 999.0` leaves it at `1.0`, no error, no warning.

**Verified** — `update_equipment_bonuses()` runs clean against the real sword:

```
equip_item(sword, HAND) -> true
bonus_attack = 10.0   total_attack = 11.0   total_attack_speed = 11.0
```

---

## Weapons

### WeaponData — landed

The recommended subclass now exists as specified:

```gdscript
# Scripts/Items/Weapons/weapon_data.gd
class_name WeaponData
extends EquipmentData

@export var weapon_scene: PackedScene
```

A `WeaponData` **is** an `EquipmentData`, so `storage`, `equipment`,
`get_equipped_items()`, `update_equipment_bonuses()` and
`PlayerStats.inventory: Array[EquipmentData]` all work on it unchanged. The sword
resource now uses it. This closes prerequisite 0.4 of the guide.

### The sword resource

`Resources/Items/Weapons/01Sword.tres` — new, replacing the deleted `sword.tres`:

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

Four things to fix:

- **`weapon_scene` points at the wrong file** — [I8](#i8--01swordtres-points-at-the-old-script-less-01_swordtscn).
- **`id = "1"`** — renamed from `01sword` during the file rename. Too generic for a
  registry key. Restore something descriptive.
- **`equipment_slot_type = 1`** is still the raw enum rather than
  `EquipmentSlot.Type.HAND`. Use the named form.
- **No `icon`**, and there are **no item icon assets in the project**. An inventory UI
  has nothing to draw yet.

`bonus_attack` dropped from `10.0` to `0.5`. Plausible as a testing change — but note it
means the acceptance test in the old docs (`total_attack` reads `11.0` when the sword is
worn) now reads `1.5`.

### The weapon scenes

**Three** weapon scenes exist, which should be one:

| Scene | Script | Shape |
| --- | --- | --- |
| `01sword.tscn` | `base_weapon.gd` | `Model` → `sword_A2`, `Handle`, `HitboxComponent` |
| `01_sword.tscn` | **none** | bare `sword_A2` |
| `base_weapon.tscn` | `base_weapon.gd` | `Model` → `sword_A2`, `Handle` |

`01sword.tscn` is the real one — `Handle` marks the grip and `HitboxComponent` is
positioned above it, so the model authors at the origin and both the hand and the hitbox
have somewhere to go. That is the shape to keep.

`01_sword.tscn` is the old bare model, still referenced by `01Sword.tres`. **Delete it**
and repoint the resource. The two names differing only in case is a real hazard — see
[Conventions](conventions.md#case-sensitive-paths).

`base_weapon.tscn` is now a third copy of the same thing. Either delete it, or keep it as
a template and delete `01sword.tscn` in favour of per-weapon scenes made from it.

### `base_weapon.gd`

```gdscript
class_name BaseWeapon
extends Node3D

var is_on_ground: bool = false

func _ready() -> void:
    pass # Replace with function body.

func _process(delta: float) -> void:
    pass
```

Still a stub. `is_on_ground` is a good field name for the drop/hold duality — a weapon
that knows whether it is lying in the world or held should be what decides whether it
interacts or attacks. The generated `# Replace with function body.` comments should go;
they are editor scaffolding, not intent.

### Where a weapon is *not*

`Scripts/Components/weapon_component.gd` (`class_name Weapon`, `extends Node`) is the
**attack** component — it spawns `Attack` nodes on a cooldown. It is unrelated to
`WeaponData` and shares only a name. Do not confuse the two:

| | `Weapon` (component) | `WeaponData` (resource) |
| --- | --- | --- |
| Kind | `Node`, on the player | `Resource`, in `Resources/Items/` |
| Job | spawn `Attack`, aim it, cooldown | describe a weapon as data |
| Where | `WeaponComponent` in `skellington.tscn` | `Resources/Items/Weapons/*.tres` |

Three similar names now exist for related things — `Weapon` (component),
`WeaponData` (resource), `BaseWeapon` (scene root) — plus a `HitboxComponent` on the
weapon scene. Worth a short note in the file headers so the next reader can tell them
apart.

---

## Saving

### The chain that works

```
SaveGame (Resource, saved)
├── player_stats (PlayerStats, saved)
│   └── inventory (Array[EquipmentData], saved)
└── game_data (GameData, saved)
```

`InventoryManager` is a `Node` hanging off the player. It is never handed to a
`ResourceSaver`, so its `@export`ed `storage` and `equipment` are in no save file at
all. `@export` does not mean "saved" — it only affects serialisation if the object
itself reaches a `ResourceSaver`.

`PlayerStats.inventory` is the **only** container on the save path. It is now written:

```gdscript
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
`NONE` items are skipped — a non-equipment item has no slot to land in. Note the
consequence: **a `NONE` item that was somehow equipped is silently dropped on load.**

### What is decided

Two decisions are settled. Everything below is the plan, not a description.

**1. The save carries the backpack as well as what is worn.**
`export_inventory()` currently returns equipped items only. `storage` is a fixed-length
array with holes, so it needs its own container and its own slot-preserving encoding.

**2. Items are identified by `id`, resolved through a registry — not by resource path.**

This is the more robust option and the one to build. Items currently serialise as
`ext_resource` **path references**:

```ini
inventory = Array[ExtResource("2_871wd")]([ExtResource("3_knb58")])
```

Path references are correct behaviour — the sword `.tres` stays the single source of
truth and a rebalance propagates to every save. The consequence to plan around:
**moving or renaming an item `.tres` breaks every save that referenced it.** Ids remove
that coupling.

This is no longer hypothetical. The sword resource was **renamed** from `sword.tres` to
`01Sword.tres` in this pass, and its `id` changed from `01sword` to `"1"` at the same
time. Any save written before that rename already refers to the old path, and any save
written now will break if the file is renamed again.

`ItemData.id` already exists for exactly this. Fix the sword's id to something
descriptive before building the registry on top of it.

### The registry

There is **no registry in the project today.** One is needed. The shape:

```gdscript
# Scripts/Managers/item_registry.gd — autoload `ItemRegistry`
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

Points to decide:

- **How items get registered.** Scanning `Resources/Items/` recursively at boot is the
  zero-maintenance option: adding a `.tres` file is enough, nothing has to remember to
  register it. The alternative is an explicit `@export var items: Array[ItemData]` on an
  autoload, which is explicit and greppable but needs editing every time an item is
  added. Scanning is better here; items live in one folder tree and there are few.
- **When to scan.** The registry is an autoload, so it loads before the main scene.
  `DirAccess` on `res://` works at boot, including in an exported build — but resources
  are only included in a `.pck` if something references them, and an unreferenced
  `.tres` may be stripped. There is **no `export_presets.cfg` in the repo**, so this has
  never actually been tested against an export. Add an explicit list, or verify the
  scan survives a build before relying on it.
- **Naming.** Autoload scripts follow the project rule: the node name is the script's
  identity, and the script gets **no `class_name`** — `SaveManager` and
  `SettingsManager` are both bare names for this reason. So `item_registry.gd` →
  autoload `ItemRegistry`, and referring to the class by name will not work.

### The save shape

Two decisions in tension: ids are robust, but `storage` is a **sparse fixed-length
array** and slot position is meaningful to the UI. Two arrays, both id-based:

```gdscript
# PlayerStats
@export var equipped_ids: Array[String] = []   ## index == EquipmentSlot.Type value, "" = empty
@export var storage_ids: Array[String] = []   ## index == storage slot,           "" = empty
```

Indexed by position rather than appended, so a bag with holes survives the round trip
with its layout intact. `""` as the empty marker rather than `null`, because a typed
`Array[String]` cannot hold null.

This replaces the current `inventory: Array[EquipmentData]` on `PlayerStats`. The
`Player` bridge then becomes id → resolve → apply:

```gdscript
# write
target.equipped_ids = inventory_manager.export_equipped_ids()
target.storage_ids  = inventory_manager.export_storage_ids()

# read, in this order
inventory_manager.restore_from_ids(source.equipped_ids, source.storage_ids)
_on_inventory_changed()          # must be AFTER restore — duplicate() wiped bonus_*
```

`_on_inventory_changed()` must stay **last**. A loaded save that comes back wearing the
right equipment with none of its bonuses is the failure mode to watch for.

**Unknown ids must be skipped, not fatal.** If a save references an id the registry does
not have — an item deleted, or a registry that has not finished scanning — restore it as
empty and carry on. A hard error there would make one bad save permanently unbootable.

### Stacking: deferred

**Decided: skip stacking for now.** `is_stackable` and `max_stack_size` stay declared
and unused. One `ItemData` instance per occupied slot, no quantities. That keeps
`storage` a plain array of `ItemData` and makes the id save above trivial: one id per
slot, no quantity field.

The cost of deferring is small and worth stating so it is a decision rather than an
oversight: duplicating an identical sword puts five swords in five slots, so
`max_stack_size = 20` on a `+10 attack` sword means 20 slots for 200 attack, and the
save grows one entry per item. That is acceptable for a prototype and it is the cheapest
possible starting point. When stacking does arrive it is a `quantity` field beside the
id, and the id arrays above are where it goes.

---

## What is still missing

### Broken now — fix before building on it

| # | Problem | File |
| --- | --- | --- |
| [I1](#i1--_player_inventory-returns-null--nothing-can-be-picked-up) | `_player_inventory()` returns `null` — no pickup can be collected | `item_pickup.gd` |
| [I2](#i2--hurtboxcomponent-is-an-area2d-script-on-an-area3d-node--it-cannot-be-instantiated) | `extends Area2D` on an `Area3D` node — refuses to instantiate | `hurtbox_component.gd` |
| [I3](#i3--hurtbox_componentgd-calls-a-method-that-does-not-exist) | Calls `health_component.damage()`, which does not exist | `hurtbox_component.gd` |
| [I4](#i4--_on_area_enteredarea-area2d-in-a-3d-hitbox) | `Area2D` parameter on a 3D signal | `hitbox_component.gd` |
| [I5](#i5--the-treasure-rooms-marker-is-named-itemspawnmarker-not-itemspawnmarkers) | Marker misspelled — room silently collects zero markers | `01_treasure_room.tscn` |
| [I6](#i6--room_data-is-assigned-but-never-read) | `room_data` / `loot_table` assigned, never read | `base_room.gd`, `room_data.gd` |
| [I7](#i7--item_spawners-is-collected-and-never-used) | `item_spawners` collected, nothing spawns | `base_room.gd` |
| [I8](#i8--01swordtres-points-at-the-old-script-less-01_swordtscn) | `.tres` points at the script-less scene | `01Sword.tres` |
| [I9](#i9--debug-print-left-in-the-interact-hot-path) | Debug `print` in `area_exited` | `player_interact_component.gd` |
| — | `has_method` guard makes the interact contract **silent** | `interact_component.gd` |
| — | `current_interactable = null` commented out — repeat triggers | `player_interact_component.gd` |
| — | Empty `ItemPickup` child shadows the shopkeeper's prompt | `Shopkeeper.tscn` |

### Not built yet

| Gap | Where it should go |
| --- | --- |
| No `ItemRegistry` | New autoload, see [Saving](#saving) |
| `storage` is not on the save | `PlayerStats.storage_ids`, see [Saving](#saving) |
| `equipment` `Dictionary` keyed by enum ints | Avoided by the id design — do not serialise it directly |
| No drop action for a carried item | `remove_item()` exists; needs a caller |
| No item icons in the project | Slice `Assets/KayKit Weapons/gltf/weapons_bits_texture.png` (1024×1024) |
| No inventory UI | Host in `GameUI`. See [the guide](item-drops-and-inventory-ui.md#part-6--the-inventory-ui) |
| No hand socket | `BoneAttachment3D` on `hand.R`. See [the guide](item-drops-and-inventory-ui.md#part-8--a-weapon-in-the-players-hand) |
| `BaseWeapon.is_on_ground` unused | One scene for both dropped and held |
| `Scripts/Utility/state.gd` orphaned | Delete. [P43](known-problems.md#p43--scriptsutilitystategd-is-orphaned) |
| The `E` debug handler still corrupts the save | Delete the two `DebugUI.visible` lines in `Player._unhandled_input`. [P14](known-problems.md#p14--debug-stat-mutation-ships-in-the-interact-handler) |
| `base_weapon.tscn` and `01sword.tscn` are duplicates | Keep one |
| `ItemData.model`, `icon`, `is_stackable`, `max_stack_size` unused | `model` superseded by `WeaponData.weapon_scene`; the rest intentional — see [Stacking](#stacking-deferred) |
| `total_attack` has no consumer | Not inventory work. See [Combat](combat.md) |

### The interaction bugs that loot will expose

Both were latent while the shopkeeper was the only interactable, and both are now fixed:

- ~~**`PlayerInteractComponent._on_area_exited()` does not check which area left.**~~
  **Fixed** — the guard is in place. The `current_interactable = null` line was moved to
  the top of `interact()`… except it was commented out instead. See the table above.
- ~~**`Input.is_action_just_pressed()` inside `_unhandled_input`**~~ — **Fixed**,
  now `event.is_action_pressed("interact")`.

And the physics layers, which were the thing most likely to make the first pickup
invisible: **done correctly.** Both components are now on layer 16 (`Interactable`),
`PlayerInteractComponent.collision_mask = 16`, and detection is verified working. Full
detail in [the guide](item-drops-and-inventory-ui.md#part-2--making-the-pickup-reachable--done-correctly).

What remains is a consequence of the fix: **`_on_area_entered` still overwrites
`current_interactable` unconditionally**, so the last interactable to enter wins with no
stack. With an empty `ItemPickup` parented to the shopkeeper that is now a live bug
rather than a latent one.

### The stale doc claim

Several documents, including earlier versions of this one, describe the player's
inventory reference as `player.inventory`. **It is `player.inventory_manager`** — see
`player_script.gd`'s `@onready` and `hud.gd`. `docs/player.md` has been corrected; if you
find `player.inventory` anywhere else, it is wrong.

---

## Where to put new things

| Kind | Where | Notes |
| --- | --- | --- |
| Item resource | `Resources/Items/<Category>/<name>.tres` | |
| Weapon resource | `Resources/Items/Weapons/<name>.tres` | script = `WeaponData` |
| Weapon scene | `Scenes/Items/Weapons/<n><name>.tscn` | pick one casing and stick to it |
| `WeaponData` | `Scripts/Items/Weapons/weapon_data.gd` | ✅ exists |
| Pickup scene | `Scenes/Components/item_pickup.tscn` | **as built** — the guide said `Scenes/Items/Pickups/` |
| Pickup script | `Scripts/Components/item_pickup.gd` | **as built** — the guide said `Scripts/Items/` |
| Hitbox / hurtbox | `Scripts/Components/`, `Scenes/Components/` | **as built** |
| Item icons | `Assets/2D/Items/` | **does not exist** |
| Registry | `Scripts/Managers/item_registry.gd` → autoload `ItemRegistry` | |

**On the pickup location.** The implementation puts the pickup under `Components/`
rather than `Items/`. That is defensible — `interact_component.tscn` and
`health_component.tscn` both live there, and a pickup *is* an interactable wrapper — but
it splits item things across two trees: `Scripts/Items/Weapons/` holds the weapon
resource and scene script, while `Scripts/Components/` holds the pickup. Pick one
convention before the second item type arrives, or `grep Item` will keep missing half
the picture.

`01Sword.tres` is the template for the resource side. Use
`EquipmentSlot.Type.HAND` rather than `1`.

---

## Checklist

**Fix first — nothing works until these do:**

- [ ] [I1](#i1--_player_inventory-returns-null--nothing-can-be-picked-up) implement `_player_inventory()`
- [ ] [I2](#i2--hurtboxcomponent-is-an-area2d-script-on-an-area3d-node--it-cannot-be-instantiated) `hurtbox_component.gd` → `extends Area3D`
- [ ] [I3](#i3--hurtbox_componentgd-calls-a-method-that-does-not-exist) reconcile `damage(attack)` with `take_damage(float)`
- [ ] [I4](#i4--_on_area_enteredarea-area2d-in-a-3d-hitbox) `hitbox_component.gd` handler → `Area3D`
- [ ] [I5](#i5--the-treasure-rooms-marker-is-named-itemspawnmarker-not-itemspawnmarkers) rename the treasure room's marker to `ItemSpawnMarkers`
- [ ] [I6](#i6--room_data-is-assigned-but-never-read) read `room_data.loot_table`
- [ ] [I7](#i7--item_spawners-is-collected-and-never-used) actually spawn pickups from `item_spawners`
- [ ] [I8](#i8--01swordtres-points-at-the-old-script-less-01_swordtscn) repoint `01Sword.tres` at `01sword.tscn`, delete `01_sword.tscn`
- [ ] [I9](#i9--debug-print-left-in-the-interact-hot-path) remove the debug `print`
- [ ] Revert the `has_method` guard in `interact_component.gd`
- [ ] Restore `current_interactable = null` in `interact()` — clear **before** calling
- [ ] Remove or populate the `ItemPickup` child of `Shopkeeper.tscn`

Done:

- [x] Delete `InventoryManager.player` / `.player_stats` — resolves P45
- [x] Delete the commented-out `Player.inventory` line
- [x] `equip_item()`: capacity check before mutation — resolves P51
- [x] Add `remove_item()`
- [x] Add `export_inventory()` / `restore_inventory()`
- [x] Recompute bonuses **after** `restore_inventory`
- [x] `add_item()` / `remove_item()` emit `stats_changed`
- [x] `inventory_rejected` signal, emitted on all three `equip_item()` failures
- [x] `WeaponData : EquipmentData` with `weapon_scene`
- [x] `InteractComponent` on layer 16, `PlayerInteractComponent` masking 16
- [x] Fix `_on_area_exited` — resolves P34
- [x] Fix the `interact` input — resolves P24
- [x] Pickup scene and script exist
- [x] `ItemSpawnMarkers` on `base_room.tscn`, `loot_table` on `RoomData`
- [x] `room_data` plumbed from `GameManager`

Housekeeping:

- [ ] Delete `Scripts/Utility/state.gd` — [P43](known-problems.md#p43--scriptsutilitystategd-is-orphaned)
- [ ] Delete the `E` debug stat mutation in `Player._unhandled_input` — [P14](known-problems.md#p14--debug-stat-mutation-ships-in-the-interact-handler)
- [ ] Delete one of `base_weapon.tscn` / `01sword.tscn`
- [ ] Fix `id = "1"` on the sword
- [ ] Use `EquipmentSlot.Type.HAND` instead of `1`
- [ ] Strip the generated `# Replace with function body.` comments from `base_weapon.gd`
- [ ] Decide one home for item scripts: `Scripts/Items/` or `Scripts/Components/`

Saving:

- [ ] Add the `ItemRegistry` autoload
- [ ] Add `PlayerStats.equipped_ids` / `.storage_ids`, drop `inventory: Array[EquipmentData]`
- [ ] Add `export_equipped_ids()` / `export_storage_ids()` / `restore_from_ids()`
- [ ] Skip unknown ids on restore rather than erroring
- [ ] **Bump `SaveGame.CURRENT_VERSION`** — it destroys every existing save

Still unbuilt — all in [the guide](item-drops-and-inventory-ui.md):

- [ ] A drop action for a carried item
- [ ] A real enemy death path before enemy drops
- [ ] Icons, then the inventory panel
- [ ] `BoneAttachment3D` on `hand.R`, and the equipped weapon follows `stats_changed`
- [ ] Wire `Attack.damage` to `total_attack` — without it the sword is cosmetic