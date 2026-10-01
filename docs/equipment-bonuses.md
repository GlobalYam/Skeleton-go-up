# Wiring `PlayerStats.update_equipment_bonuses()` to `InventoryManager`

**The specific missing link.** `PlayerStats` can compute equipment bonuses and
`InventoryManager` can hold equipped items, and the two are never connected.
Equipping the sword changes nothing:

```
equip_item(sword, HAND)  ->  true
stats_changed            ->  emitted
PlayerStats.total_attack ->  unchanged (1.0 + 0.0)
```

Nothing in the project calls `update_equipment_bonuses()`. `equip_item()` and
`unequip_slot()` emit `stats_changed` and return; nobody is listening and nothing
recomputes. This guide is the wiring, in order, with the traps that will bite.

Everything marked **verified** was confirmed by running Godot 4.7.2 headlessly.

---

## The two halves already exist and both work

Before writing anything, be clear that the *pieces* are fine. The problem is
purely the connection.

| Piece | State |
| --- | --- |
| `EquipmentData` declares all nine `bonus_*` fields, names matching `PlayerStats` exactly | ✅ works |
| `PlayerStats.update_equipment_bonuses()` zeroes then accumulates | ✅ works, and is idempotent |
| `InventoryManager.equipment` — seven equipped slots | ✅ populated by `equip_item()` |
| `InventoryManager.equip_item()` / `unequip_slot()` | ✅ work, validate slots correctly |
| **The call from one to the other** | ❌ **does not exist** |

**Verified** with the real `Resources/Items/Weapons/sword.tres`:

```
sword slot_type=1 atk=10.0 atk_spd=1.0
bonus_attack=10.0  bonus_attack_speed=1.0
total_attack=11.0   total_attack_speed=11.0
```

and idempotency — three calls with one item still gives `total_attack = 11.0`,
not `31.0`.

So this is a wiring task, not a rewrite. Good.

---

## Trap 1 — `Dictionary.values()` is a hard type error

The obvious first attempt fails. This is the single thing most likely to cost
you an hour.

```gdscript
# DOES NOT WORK
stats.update_equipment_bonuses(inventory.equipment.values())
```

**Verified** output:

```
SCRIPT ERROR: Invalid type in function 'update_equipment_bonuses' in base
'Resource (PlayerStats)'. The array of argument 1 (Array) does not have the same
element type as the expected typed array argument.
```

The parameter is declared `Array[EquipmentData]`. `Dictionary.values()` returns
an **untyped** `Array`. GDScript 4 does **not** implicitly narrow an untyped array
to a typed one at a call boundary, even when every element is the right type — it
throws before the function body runs.

Three ways around it. Use the first.

### Option A — build the typed array (recommended)

```gdscript
func get_equipped_items() -> Array[EquipmentData]:
    var equipped: Array[EquipmentData] = []
    for slot in equipment:
        var item := equipment[slot] as EquipmentData
        if item:
            equipped.append(item)
    return equipped
```

**Verified** this produces the right result:

```
list.size()=1 ids=["01sword"]
bonus_attack=10.0 total_attack=11.0
```

### Option B — `duplicate()` with a typed target

```gdscript
var equipped: Array[EquipmentData] = []
equipped.assign(equipment.values())     # Array.assign() narrows element-wise
stats.update_equipment_bonuses(equipped)
```

`Array.assign()` does check element types, but `null` entries (every empty slot)
are allowed through, and `update_equipment_bonuses()` already guards with
`if item:`. So this is safe — but it is less obvious to read than Option A.

### Option C — change the parameter type

```gdscript
func update_equipment_bonuses(equipped_items: Array) -> void:
```

This makes the call site trivial and the function tolerant of anything. It also
gives up compile-time checking on the *inside* of the loop, which is where a
mistyped `item.bonus_…` would otherwise be caught. **Only do this if you also
unify the nine stat names behind a single constant or dictionary** — see
[Making the connection durable](#making-the-connection-durable).

---

## Trap 2 — never write to `total_*`

`total_*` is a getter with no setter. Assigning to it is **silently ignored** —
no error, no warning. This is not a theoretical trap: it is why the dash does
nothing today.

```gdscript
stats.total_attack = 999.0     # no error...
print(stats.total_attack)      # ...and still 1.0
```

**Verified** with both `stats.total_attack = 999.0` and
`stats.set("total_attack", 999.0)` — identical silent no-op.

Do not try to "fix up" the total afterwards. Call
`update_equipment_bonuses()` and read the getter.

---

## Trap 3 — `duplicate()` wipes the bonus layer

`bonus_*` are plain script variables, not exported properties. They are not part
of a resource's stored state, so they do not survive `duplicate()` or a load.

**Verified:**

```
before dup: total_attack=11.0  bonus_attack=10.0  inventory=1
after  dup: total_attack=1.0   bonus_attack=0.0   inventory=1
after recompute on dup: total_attack=11.0
```

So the rule is: **after any `duplicate()` or `load_game()`, recompute before
reading.** This is the rule that makes the connection below correct rather than
merely working in the happy path.

---

## Step 1 — put the connection point on `InventoryManager`

`InventoryManager` already knows the equipped items and already announces
changes. Give it one method that owns the recompute, so there is exactly one place
in the codebase that turns equipment into stats.

```gdscript
# Scripts/Managers/inventory_manager.gd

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

`apply_equipment_bonuses` is the seam. Call it whenever the equipment set
changes, and from anywhere that replaces the `PlayerStats` object.

---

## Step 2 — call it from the two mutation points

`equip_item()` and `unequip_slot()` already have a `stats_changed.emit()` on every
successful path. Those are the natural call sites — but note they do not have a
reference to the player, and should not acquire one (see step 4).

```gdscript
func equip_item(item: EquipmentData, target_slot: EquipmentSlot.Type) -> bool:
    if not _is_valid_slot_for_item(item, target_slot):
        return false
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
```

Rather than teaching `InventoryManager` about the player, let the **player**
subscribe to `stats_changed`. The manager stays ignorant of stats; the player
stays the owner of its own `PlayerStats`.

---

## Step 3 — subscribe on the player

`InventoryManager` is already a child of the player in `skellington.tscn`, so the
wiring is local and there is no autoload, group lookup or signal-forwarding to get
wrong.

```gdscript
# Scripts/Characters/Player/player_script.gd

@onready var inventory: InventoryManager = $InventoryManager

func _ready() -> void:
    pause_menu = get_tree().get_first_node_in_group("pause_menu")
    inventory.stats_changed.connect(_on_inventory_changed)
    _on_inventory_changed()          # apply whatever is already equipped
    SaveManager.load_game(1)

func _on_inventory_changed() -> void:
    inventory.apply_equipment_bonuses(player_stats)
```

Two details that matter:

- **Connect before the initial apply**, then call the handler once by hand.
  `stats_changed` only fires on *changes*, so without the manual call a player who
  spawns already wearing a saved item starts with `bonus_* = 0`.
- **Call `_on_inventory_changed()` after `load_game(1)` too**, because
  `load_game` replaces `player_stats` with a fresh object whose bonuses are zero.
  See step 5.

Note that this replaces the dead `var inventory: Array[EquipmentData] = []` on
`player_script.gd`. That field is a third, never-read copy of the same concept —
see [Inventory](inventory.md#the-four-container-problem).

### Where this goes in `_ready()`

`load_game(1)` repoints `player_stats`. Order matters:

```gdscript
func _ready() -> void:
    pause_menu = get_tree().get_first_node_in_group("pause_menu")
    inventory.stats_changed.connect(_on_inventory_changed)
    SaveManager.load_game(1)        # may REPLACE player_stats
    _on_inventory_changed()         # recompute against whichever object we ended up with
```

Recomputing last is the robust order — it does not care whether the load
succeeded.

---

## Step 4 — verify it end to end

The full loop, in one place, with the actual sword:

```gdscript
var im := get_tree().get_first_node_in_group("player").get_node("InventoryManager")
var sword := load("res://Resources/Items/Weapons/sword.tres") as EquipmentData

print(im.get_equipped_items().size())          # 0
print(player_stats.total_attack)               # 1.0

im.equip_item(sword, EquipmentSlot.Type.HAND)  # -> true

print(player_stats.bonus_attack)               # 10.0
print(player_stats.total_attack)               # 11.0
print(player_stats.total_attack_speed)         # 11.0

im.unequip_slot(EquipmentSlot.Type.HAND)       # -> true
print(player_stats.total_attack)               # 1.0   (bonuses zeroed, not decayed)
```

That last line is the real test that the reset-then-accumulate pattern works, and
the reason equipping is safe to repeat.

You can also confirm the manager side in isolation, which is useful when the
player is not in the scene:

```gdscript
var im := InventoryManager.new()
im.storage.resize(im.max_storage_slots)        # _ready() does this; skip if not in the tree
im.equip_item(sword, EquipmentSlot.Type.HAND)
var stats := PlayerStats.new()
stats.update_equipment_bonuses(im.get_equipped_items())
print(stats.total_attack)                      # 11.0
```

`InventoryManager.new()` without `add_child()` never runs `_ready()`, so
`storage` stays empty. That does not affect `equip_item`, but it does make
`unequip_slot` always fail — `_unequip_to_storage` does `storage.find(null)`,
which returns `-1` on an empty array. **Verified.**

---

## Making the connection durable

Once it works, three things keep it working.

### Emit `stats_changed` from `PlayerStats` too, and from `update_equipment_bonuses`

`PlayerStats` declares its own `stats_changed` signal that is **never emitted by
anything**. Connect the two signals so there is one event, not two names:

```gdscript
# player_stats.gd, at the end of update_equipment_bonuses()
stats_changed.emit()
```

Then decide which signal the UI listens to. Listening to `PlayerStats.stats_changed`
is strictly better, because it also covers upgrades that change `base_*` without
touching equipment — which is where a HUD will need it. See
[P22](known-problems.md#p22--playerstatscurrent_health-and-stats_changed-are-orphaned).

### Do not let `InventoryManager` reach for the player

It is tempting to give `InventoryManager` a `@export var player: Player` and call
`apply_equipment_bonuses` internally. Resist it:

- `InventoryManager` is a **child of the player**, so a back-reference creates a
  cycle in the object graph and makes the manager untestable in isolation.
- It inverts ownership. The player owns its `PlayerStats`; the manager owns
  items. The manager should not know what a `PlayerStats` is for.

The signal subscription in step 3 gives you the same result with none of that.

### Keep the nine names identical across both classes

`update_equipment_bonuses` reads nine `bonus_*` fields off each item by name. The
names currently match exactly, which is the only reason the function works at
all. **Verified table:**

| Read by `PlayerStats` | On `EquipmentData`? |
| --- | --- |
| `bonus_max_health`, `bonus_move_speed`, `bonus_attack`, `bonus_attack_speed`, `bonus_attack_size`, `bonus_defence`, `bonus_crit_chance`, `bonus_crit_multi`, `bonus_iframes` | all nine present and matching |

Two of the nine are `int` (`bonus_iframes` on both sides) and the rest `float`.
That is consistent, but a `PlayerStats.total_iframes` is typed `float` while
`base_iframes` and `bonus_iframes` are `int` — a latent mismatch that will bite
when i-frames are implemented. See
[Save & stats → Three type traps](save-and-stats.md#three-type-traps).

When you add a tenth stat, add it to `PlayerStats` (three layers),
`EquipmentData` (one export), and `update_equipment_bonuses()` (one line). All
three, or the accumulation throws.

---

## What this does not solve

Wiring the bonuses up is one of several problems in the equipment area. The rest:

- **`InventoryManager.get_total_stat_bonuses()` is still an empty stub** that
  builds a dictionary and returns `null`. **Verified.** Now that the real path
  runs through `PlayerStats.update_equipment_bonuses()`, this method is redundant
  — **delete it** rather than finishing it. See
  [P16](known-problems.md#p16--get_total_stat_bonuses-is-a-redundant-dead-stub).
- **`equip_item()` silently destroys the item it displaces.** It overwrites the
  target slot without returning the outgoing item to storage. **Verified:** equip
  ring `a`, then ring `b` over it — both return `true` and `a` is gone.
- **Nothing can put an item into storage.** `InventoryManager` has no `add_item`,
  no pickup path, and `storage` can only be filled by `unequip_slot()`. The
  backpack is unreachable, so there is no gameplay source for equipment. That is
  the bulk of the remaining work — see
  [Finishing the inventory system](inventory.md#finishing-the-inventory-system).
- **Equipment is not saved.** `InventoryManager.storage` and `.equipment` are
  plain variables, not `@export`ed, so they never reach the save file. See
  [Inventory → Persistence](inventory.md#6-persistence).
- **No stat has any consumer but movement.** Even with the bonuses correctly
  applied, `total_attack`, `total_defence`, `total_max_health` and the rest are
  read by nothing — there is no health, damage or crit system to read them. The
  only stat gameplay touches is `total_move_speed`.
