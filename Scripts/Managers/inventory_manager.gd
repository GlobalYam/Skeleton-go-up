class_name InventoryManager
extends Node

enum SortMode { NONE, TYPE, NAME}

signal stats_changed
signal inventory_rejected(reason: String)

@export var max_storage_slots: int = 16
@export var backpack_enabled: bool = false

var storage: Array[InventoryItem] = []
## One item per slot. Hats are not here: see hats
var equipment: Dictionary[EquipmentSlot.Type, InventoryItem] = {
	EquipmentSlot.Type.HAND: null,
	EquipmentSlot.Type.CHEST: null,
	EquipmentSlot.Type.LEGS: null,
	EquipmentSlot.Type.SHOES: null,
	EquipmentSlot.Type.OFF_HAND: null,
}

## The worn hats, bottom to top, in the order they were picked up. A new hat goes on top and
## nothing comes off. Any hat can be dropped (remove_hat). No limit. Only the bottom hat is saved
var hats: Array[InventoryItem] = []

var _unknown_ids: PackedStringArray = []

func _ready() -> void:
	storage.resize(max_storage_slots)

func get_equipped_items() -> Array[InventoryItem]:
	var result: Array[InventoryItem] = []
	for item: InventoryItem in equipment.values():
		if item != null:
			result.append(item)
	result.append_array(hats)
	return result

## The item in a slot. For the head, the top hat
func get_equipped_item(slot: EquipmentSlot.Type) -> InventoryItem:
	if slot == EquipmentSlot.Type.HEAD:
		return get_top_hat()
	return equipment.get(slot, null) as InventoryItem

func get_top_hat() -> InventoryItem:
	return hats.back() if not hats.is_empty() else null

## Takes the top hat off and returns it, null when no hat is worn
func remove_top_hat() -> InventoryItem:
	if hats.is_empty():
		return null
	var hat: InventoryItem = hats.pop_back()
	stats_changed.emit()
	return hat

## Takes one worn hat off, wherever it is in the stack. The hats above it move down. False if it
## is not worn
func remove_hat(item: InventoryItem) -> bool:
	var index := hats.find(item)
	if index < 0:
		return false
	hats.remove_at(index)
	stats_changed.emit()
	return true

## Puts a hat on top of the stack, taking it out of storage if it is there
func _put_on_hat(item: InventoryItem) -> void:
	for i in storage.size():
		if storage[i] == item:
			storage[i] = null
	if not hats.has(item):
		hats.append(item)

func equip_item(item: InventoryItem, target_slot: EquipmentSlot.Type) -> bool:
	if item == null:
		inventory_rejected.emit("No item!")
		DebugUI.print("No item.")
		return false
	if not _is_valid_slot_for_item(item.data, target_slot):
		inventory_rejected.emit("Incorrect slot for %s!" % [item.data.item_name])
		DebugUI.print("Incorrect slot for item.")
		return false
	
	if target_slot == EquipmentSlot.Type.HEAD:
		_put_on_hat(item)
		stats_changed.emit()
		return true
	
	var previous := equipment[target_slot] as InventoryItem
	
	if previous != null and previous != item and _is_storage_full():
		inventory_rejected.emit("Backpack full!")
		DebugUI.print("Backpack full.")
		return false
	
	for i in storage.size():
		if storage[i] == item:
			storage[i] = null
			break
		
	for slot: EquipmentSlot.Type in equipment:
		if slot != target_slot and equipment[slot] == item:
			equipment[slot] = null
	
	if previous != null and previous != item:
		add_item(previous)
	
	equipment[target_slot] = item
	stats_changed.emit()
	return true

func unequip_slot(slot: EquipmentSlot.Type) -> bool:
	if get_equipped_item(slot) == null:
		return false
	if _unequip_to_storage(slot):
		stats_changed.emit()
		return true
	inventory_rejected.emit("Backpack full!")
	return false

## Whether an item may go in a slot: its own slot, either ring slot for a ring, and the main hand
## only for a weapon item. Used when equipping and when loading a save
func _is_valid_slot_for_item(item: EquipmentData, slot: EquipmentSlot.Type) -> bool:
	if item.equipment_slot_type == EquipmentSlot.Type.HAND and not item is WeaponItemData:
		return false
	match item.equipment_slot_type:
		EquipmentSlot.Type.RING_1, EquipmentSlot.Type.RING_2:
			return slot == EquipmentSlot.Type.RING_1 or slot == EquipmentSlot.Type.RING_2
		_:
			return item.equipment_slot_type == slot

func _unequip_to_storage(slot: EquipmentSlot.Type) -> bool:
	var item = get_equipped_item(slot)
	if item == null:
		return true
	var empty_index = storage.find(null)
	if empty_index != -1:
		storage[empty_index] = item
		if slot == EquipmentSlot.Type.HEAD:
			hats.pop_back()
		else:
			equipment[slot] = null
		return true
	return false

func add_item(item: InventoryItem) -> bool:
	if item == null:
		return false
	if _add_to_existing_stack(item):
		stats_changed.emit()
		return true
	if _is_storage_full():
		return false
	var empty_index := _get_empty_storage_slot()
	storage[empty_index] = item
	stats_changed.emit()
	return true

## Merges a stackable item into a stack the player already has, equipped or in storage.
## Placeholder: stacking stands in until items carry effects. Each item will then exist on its own,
## as its own entry in the arrays of effects its owner runs, see docs/stats-plan.md
func _add_to_existing_stack(item: InventoryItem) -> bool:
	if item == null or item.data == null or not item.data.is_stackable:
		return false
	if not item.rolled_stats.is_empty():
		return false
	for stack: InventoryItem in equipment.values() + storage + hats:
		if stack != null and stack != item and stack.can_stack_with(item) \
				and stack.quantity + item.quantity <= stack.data.max_stack_size:
			stack.quantity += item.quantity
			return true
	return false

## Equips an item from storage if a slot of its type is empty
func equip_to_free_slot(item: InventoryItem) -> bool:
	if item == null or not item.is_equippable():
		return false
	if item.get_slot_type() == EquipmentSlot.Type.HEAD:
		return equip_item(item, EquipmentSlot.Type.HEAD)
	for slot: EquipmentSlot.Type in equipment:
		if equipment[slot] == null and _is_valid_slot_for_item(item.data, slot):
			return equip_item(item, slot)
	return false

func remove_item(item: InventoryItem) -> bool:
	for i in storage.size():
		if storage[i] == item:
			storage[i] = null
			stats_changed.emit()
			return true
	return false

## Takes the item out of a slot. For the head, the top hat
func remove_equipped(slot: EquipmentSlot.Type) -> InventoryItem:
	if slot == EquipmentSlot.Type.HEAD:
		return remove_top_hat()
	var item := equipment.get(slot, null) as InventoryItem
	if item == null:
		return null
	equipment[slot] = null
	stats_changed.emit()
	return item

## Drops every run item on death: the backpack and all equipped items, except a weapon from the hub
## weapon rack held in the main hand. Every hat goes. Rings are not here (RingComponent), so they stay
func clear_run_items() -> void:
	for i in storage.size():
		storage[i] = null
	hats.clear()
	for slot: EquipmentSlot.Type in equipment:
		var item := equipment[slot]
		if slot == EquipmentSlot.Type.HAND and item != null and item.data is WeaponItemData:
			continue
		equipment[slot] = null
	stats_changed.emit()

func find_free_slot(item: InventoryItem) -> EquipmentSlot.Type:
	if item == null or not item.is_equippable():
		return EquipmentSlot.Type.NONE
	
	var item_slot := item.get_slot_type()
	if item_slot != EquipmentSlot.Type.RING_1:
		return item_slot if equipment.get(item_slot) == null \
			else EquipmentSlot.Type.NONE
	
	for ring_slot in [EquipmentSlot.Type.RING_1, EquipmentSlot.Type.RING_2]:
		if equipment.get(ring_slot) == null:
			return ring_slot
	return EquipmentSlot.Type.NONE

func resolve_target_slot(item: InventoryItem, preferred_slot: EquipmentSlot.Type = EquipmentSlot.Type.NONE) -> EquipmentSlot.Type:
	if item == null or not item.is_equippable():
		return EquipmentSlot.Type.NONE
	if preferred_slot != EquipmentSlot.Type.NONE and _is_valid_slot_for_item(item.data, preferred_slot):
		return preferred_slot
	var item_slot := item.get_slot_type()
	if item_slot != EquipmentSlot.Type.RING_1:
		return item_slot
	
	for slot in [EquipmentSlot.Type.RING_1, EquipmentSlot.Type.RING_2]:
		var worn := equipment.get(slot, null) as InventoryItem
		if worn != null and worn != item and worn.can_stack_with(item) and worn.quantity + item.quantity <= worn.data.max_stack_size:
			return slot
	
	if equipment.get(EquipmentSlot.Type.RING_1) == null:
		return EquipmentSlot.Type.RING_1
	if equipment.get(EquipmentSlot.Type.RING_2) == null:
		return EquipmentSlot.Type.RING_2
	return EquipmentSlot.Type.RING_1

func acquire_item(item: InventoryItem, preferred_slot: EquipmentSlot.Type = EquipmentSlot.Type.NONE) -> Dictionary:
	var result: Dictionary = {
		"ok": false,
		"reason": "",
		"target_slot": EquipmentSlot.Type.NONE,
		"old_item": null,
		"merged": false,
		"went_to_bag": false,
	}
	if item == null or not item.is_valid():
		result["reason"] = "Invalid Item"
		return result
	
	if backpack_enabled:
		if _add_to_existing_stack(item):
			result["ok"] = true
			result["merged"] = true
			stats_changed.emit()
			return result
		
		var free_slot := find_free_slot(item)
		if free_slot != EquipmentSlot.Type.NONE and equip_item(item, free_slot):
			result["ok"] = true
			result["target_slot"] = free_slot
			return result
		
		if add_item(item):
			result["ok"] = true
			result["went_to_bag"] = true
			return result
		
		result["reason"] = "Backpack full"
		return result
	
	if not item.is_equippable():
		result["reason"] = "No equipment slot for this item. A backpack is required."
		return result
	
	var target_slot := resolve_target_slot(item, preferred_slot)
	if target_slot == EquipmentSlot.Type.NONE:
		result["reason"] = "This item cannot be equipped"
		return result
	
	var data := item.data as EquipmentData
	if data == null:
		result["reason"] = "Item is not equipment"
		return result
	
	if data.equipment_slot_type in [EquipmentSlot.Type.RING_1, EquipmentSlot.Type.RING_2]:
		result["reason"] = "Rings are handled by the ring shop."
		return result

	# A hat goes on top of the ones worn, even the same hat again; nothing comes off
	if target_slot == EquipmentSlot.Type.HEAD:
		for slot in equipment:
			if equipment[slot] == item:
				equipment[slot] = null
		_put_on_hat(item)
		result["ok"] = true
		result["target_slot"] = target_slot
		stats_changed.emit()
		return result

	var previous := equipment.get(target_slot, null) as InventoryItem
	if previous != null and previous != item and previous.can_stack_with(item) and previous.quantity + item.quantity <= previous.data.max_stack_size:
		previous.quantity += item.quantity
		result["ok"] = true
		result["merged"] = true
		result["target_slot"] = target_slot
		stats_changed.emit()
		return result
	
	for i in storage.size():
		if storage[i] == item:
			storage[i] = null
	for slot in equipment:
		if slot != target_slot and equipment[slot] == item:
			equipment[slot] = null
	
	if previous != null and previous != item:
		equipment[target_slot] = null
		result["old_item"] = previous
	
	equipment[target_slot] = item
	result["ok"] = true
	result["target_slot"] = target_slot
	stats_changed.emit()
	return result

func preview_delta(candidate: InventoryItem, target_slot: EquipmentSlot.Type, stats: StatsComponent) -> Dictionary:
	if stats == null or stats.base == null or candidate == null \
			or not candidate.is_equippable() \
			or target_slot == EquipmentSlot.Type.NONE:
		return {}

	# A hat is added on top, so nothing comes off for it
	var current := equipment.get(target_slot, null) as InventoryItem
	if current == candidate or hats.has(candidate):
		return {}

	# Everything the player holds now, minus the item that would come off.
	# The preview sheet is a CharacterStats of its own, so the player is untouched.
	var held: Array[StatStrategy] = stats.get_stat_strategies(current)
	if not stats.has_source(candidate):
		held.append_array(StatsComponent.stat_strategies_in(candidate.get_strategies()))

	var preview := CharacterStats.new()
	# The items worn after the swap, for PerItemWornStrategy
	var worn := stats.count_items() - (1 if current != null else 0) + (0 if stats.has_source(candidate) else 1)
	preview.set_meta(PerItemWornStrategy.ITEMS_META, worn)
	StatsComponent.apply_strategies(preview, stats.base, held)

	var delta: Dictionary = {}
	for key: StringName in CharacterStats.stat_names():
		var change := float(preview.get(key)) - float(stats.total.get(key))
		if not is_zero_approx(change):
			delta[key] = change
	return delta

static func exchange(container: Array, a: int, b: int) -> InventoryItem:
	if container == null or a < 0 or b < 0:
		return null
	if a >= container.size() or b >= container.size() or a == b:
		return null
	
	var moving: InventoryItem = container[a]
	if moving == null or not moving.is_valid():
		return null
	
	var destination: InventoryItem = container[b]
	# Placeholder, like _add_to_existing_stack: stacks go away once every item exists on its own
	if destination != null and destination != moving and moving.can_stack_with(destination):
		var moved: int = mini(
			destination.data.max_stack_size - destination.quantity,
			moving.quantity)
		if moved > 0:
			destination.quantity += moved
			moving.quantity -= moved
			if moving.quantity <= 0:
				container[a] = null
			return null if moving.quantity <= 0 else moving
	
	container[a] = destination
	container[b] = moving
	return null

func move(from: int, to: int) -> int:
	if from < 0 or from >= storage.size() or to < 0 or to >= storage.size():
		return -1
	if storage[from] == null:
		return -1
	if to == from:
		return to
	storage[to] = storage[from]
	storage[from] = null
	stats_changed.emit()
	return to

func sort_in_place(mode: SortMode = SortMode.TYPE) -> void:
	var present: Array[InventoryItem] = []
	var slots: Array[int] = []
	for i in storage.size():
		if storage[i] != null:
			present.append(storage[i])
			slots.append(i)
	if present.size() < 2:
		return
	
	present.sort_custom(_sort_comparator.bind(mode))
	for n in present.size():
		storage[slots[n]] = present[n]
	stats_changed.emit()

func _sort_comparator(a: InventoryItem, b: InventoryItem, mode: SortMode) -> bool:
	if a == null or b == null:
		return false
	var primary := 0
	match mode:
		SortMode.TYPE:
			primary = a.data.get_slot_type_ord() - b.data.get_slot_type_ord()
		SortMode.NAME:
			primary = a.data.item_name.naturalcasecmp_to(b.data.item_name)
		_:
			primary = 0
	if not is_zero_approx(primary):
		return primary < 0
	return String(a.data.id) < String(b.data.id)

func export_single_equipment_ids() -> Dictionary:
	var out: Dictionary = {}
	for slot: EquipmentSlot.Type in [
		EquipmentSlot.Type.HAND,
		EquipmentSlot.Type.HEAD,
		EquipmentSlot.Type.CHEST,
		EquipmentSlot.Type.LEGS,
		EquipmentSlot.Type.SHOES,
		EquipmentSlot.Type.OFF_HAND,
	] :
		var item := _saved_item(slot)
		if item != null and item.data != null:
			out[_slot_key(slot)] = item.data.id
	return out

## The item saved for a slot. For the head only the bottom hat: a stack is never saved
func _saved_item(slot: EquipmentSlot.Type) -> InventoryItem:
	if slot == EquipmentSlot.Type.HEAD:
		return hats.front() if not hats.is_empty() else null
	return equipment.get(slot, null) as InventoryItem

func export_ids(items: Array[InventoryItem]) -> Array[String]:
	var out: Array[String] = []
	for item in items:
		out.append(item.data.id if item != null and item.data != null else "")
	return out

func export_equipped_rolls() -> Dictionary:
	var out: Dictionary = {}
	for slot: EquipmentSlot.Type in equipment.keys() + [EquipmentSlot.Type.HEAD]:
		var item := _saved_item(slot)
		if item == null:
			continue
		var roll := item.get_roll_data()
		if not roll.is_empty():
			out[_slot_key(slot)] = roll
	return out

func restore_from_save(stats: PlayerStats) -> void:
	if stats == null:
		return
	for slot: EquipmentSlot.Type in equipment:
		equipment[slot] = null
	hats.clear()

	for key in stats.single_equipment_ids:
		var slot := _slot_from_key(String(key))
		if slot == EquipmentSlot.Type.NONE:
			continue
		var roll_data: Dictionary = stats.item_rolls.get(String(key), {})
		var item := _item_from_id(String(stats.single_equipment_ids[key]), roll_data)
		if item == null:
			continue
		# The same rule as equipping, so a save can never put an item in a slot it does not belong in
		if not _is_valid_slot_for_item(item.data, slot):
			push_warning("Save puts %s in the %s slot, where it does not belong; not restoring" % [item.data.item_name, key])
			continue
		if slot == EquipmentSlot.Type.HEAD:
			hats = [item]
		else:
			equipment[slot] = item

	# Legacy v7 saves used a hat collection. Load exactly one Head item from it;
	# the rest of the collection is intentionally dropped now that Head is a
	# normal single-item slot.
	if hats.is_empty() and not stats.hat_ids.is_empty():
		var index := clampi(stats.equipped_hat_index, 0, stats.hat_ids.size() - 1)
		var legacy_hat := _item_from_id(stats.hat_ids[index])
		if legacy_hat != null:
			hats = [legacy_hat]

func _item_from_id(id: String, roll_data: Dictionary = {}) -> InventoryItem:
	if id.is_empty():
		return null
	var data := ItemRegistery.get_item(id)
	if data == null:
		_unknown(id)
		return null
	if not data is EquipmentData:
		push_warning("ItemRegistry: %s is not equipment, not restoring" % id)
		return null
	var item := InventoryItem.new(data)
	if not roll_data.is_empty():
		item.apply_roll_data(roll_data)
	return item

## The key a slot is saved under: the enum name, such as HAND or OFF_HAND. Not the display name
static func _slot_key(slot: EquipmentSlot.Type) -> String:
	return EquipmentSlot.Type.keys()[int(slot)]

static func _slot_from_key(key: String) -> EquipmentSlot.Type:
	match key.to_upper():
		"HAND":
			return EquipmentSlot.Type.HAND
		"HEAD":
			return EquipmentSlot.Type.HEAD
		"CHEST":
			return EquipmentSlot.Type.CHEST
		"LEGS":
			return EquipmentSlot.Type.LEGS
		"SHOES":
			return EquipmentSlot.Type.SHOES
		"OFF_HAND":
			return EquipmentSlot.Type.OFF_HAND
		_:
			return EquipmentSlot.Type.NONE

func _unknown(id: String) -> void:
	push_warning("Save references unknown item id: " + id)
	_unknown_ids.append(id)


func _get_empty_storage_slot() -> int:
	var index = storage.find(null)
	return index

func _is_storage_full() -> bool:
	return storage.find(null) == -1
