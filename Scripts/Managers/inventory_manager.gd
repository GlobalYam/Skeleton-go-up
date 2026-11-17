class_name InventoryManager
extends Node

enum SortMode { NONE, TYPE, NAME}

signal stats_changed
signal inventory_rejected(reason: String)

@export var max_storage_slots: int = 16
@export var backpack_enabled: bool = false

@export_range(1, 10, 1) var ring_capacity: int = 2

var storage: Array[InventoryItem] = []
var equipment: Dictionary[EquipmentSlot.Type, InventoryItem] = {
	EquipmentSlot.Type.HAND: null,
	EquipmentSlot.Type.HEAD: null,
	EquipmentSlot.Type.CHEST: null,
	EquipmentSlot.Type.LEGS: null,
	EquipmentSlot.Type.SHOES: null,
}
## No fixed cap: every hat remains a separate selection.
var hat_collection: Array[InventoryItem] = []
## Ring ownership is its own collection, hardcapped at 10 distinct items.
var ring_collection: Array[InventoryItem] = []
## One equipped item per active ring position, sized to ring_capacity.
var equipped_rings: Array[InventoryItem] = []

var _unknown_ids: PackedStringArray = []

func _ready() -> void:
	ring_capacity = clampi(ring_capacity, 1, 10)
	equipped_rings.resize(ring_capacity)
	storage.resize(max_storage_slots)

func get_equipped_items() -> Array[InventoryItem]:
	var result: Array[InventoryItem] = []
	for item: InventoryItem in equipment.values():
		if item != null:
			result.append(item)
	for ring: InventoryItem in equipped_rings:
		if ring != null:
			result.append(ring)
	return result

func get_equipped_item(slot: EquipmentSlot.Type) -> InventoryItem:
	return equipment.get(slot, null) as InventoryItem

func equip_item(item: InventoryItem, target_slot: EquipmentSlot.Type) -> bool:
	if item == null:
		inventory_rejected.emit("No item!")
		DebugUI.print("No item.")
		return false
	if not _is_valid_slot_for_item(item.data, target_slot):
		inventory_rejected.emit("Incorrect slot for %s!" % [item.data.item_name])
		DebugUI.print("Incorrect slot for item.")
		return false
	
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
	if equipment.get(slot) == null:
		return false
	if _unequip_to_storage(slot):
		stats_changed.emit()
		return true
	inventory_rejected.emit("Backpack full!")
	return false

func _is_valid_slot_for_item(item: EquipmentData, slot: EquipmentSlot.Type) -> bool:
	match item.equipment_slot_type:
		EquipmentSlot.Type.RING_1, EquipmentSlot.Type.RING_2:
			return slot == EquipmentSlot.Type.RING_1 or slot == EquipmentSlot.Type.RING_2
		_:
			return item.equipment_slot_type == slot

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
	if not item.data.is_stackable:
		return false
	for stack: InventoryItem in equipment.values() + storage:
		if stack != null and stack != item and stack.can_stack_with(item) \
				and stack.quantity + item.quantity <= stack.data.max_stack_size:
			stack.quantity += item.quantity
			return true
	return false

## Equips an item from storage if a slot of its type is empty
func equip_to_free_slot(item: InventoryItem) -> bool:
	if item == null or not item.is_equippable():
		return false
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

func remove_equipped(slot: EquipmentSlot.Type) -> InventoryItem:
	var item := equipment.get(slot, null) as InventoryItem
	if item == null:
		return null
	equipment[slot] = null
	stats_changed.emit()
	return item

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
	
	if data.equipment_slot_type == EquipmentSlot.Type.HEAD:
		result["ok"] = acquire_hat(item)
		if not result["ok"]:
			result["reason"] = "Could not add hat"
		return result
	
	if data.equipment_slot_type in [EquipmentSlot.Type.RING_1, EquipmentSlot.Type.RING_2]:
		result["ok"] = acquire_ring(item)
		if not result["ok"]:
			result["reason"] = "Ring collection is full (maximum 10)"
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

func acquire_hat(item: InventoryItem) -> bool:
	if item == null or not item.is_valid():
		return false
	var data := item.data as EquipmentData
	if data == null or data.equipment_slot_type != EquipmentSlot.Type.HEAD:
		return false
	hat_collection.append(item)
	if equipment[EquipmentSlot.Type.HEAD] == null:
		equipment[EquipmentSlot.Type.HEAD] = item
	stats_changed.emit()
	return true

func equip_hat(item: InventoryItem) -> bool:
	if item == null or not hat_collection.has(item):
		return false
	equipment[EquipmentSlot.Type.HEAD] = item
	stats_changed.emit()
	return true

func unequip_hat() -> bool:
	if equipment[EquipmentSlot.Type.HEAD] == null:
		return false
	equipment[EquipmentSlot.Type.HEAD] = null
	stats_changed.emit()
	return true

func remove_hat(item: InventoryItem) -> bool:
	if not hat_collection.has(item):
		return false
	hat_collection.erase(item)
	if equipment[EquipmentSlot.Type.HEAD] == item:
		equipment[EquipmentSlot.Type.HEAD] = null
	stats_changed.emit()
	return true


func acquire_ring(item: InventoryItem) -> bool:
	if item == null or not item.is_valid():
		return false
	var data := item.data as EquipmentData
	if data == null:
		return false
	if data.equipment_slot_type != EquipmentSlot.Type.RING_1 and data.equipment_slot_type != EquipmentSlot.Type.RING_2:
		return false
	if ring_collection.size() >= 10:
		return false
	
	ring_collection.append(item)
	var empty_slot := equipped_rings.find(null)
	if empty_slot != -1:
		equipped_rings[empty_slot] = item
	stats_changed.emit()
	return true

func equip_ring(item: InventoryItem, ring_index: int) -> bool:
	if item == null or not ring_collection.has(item):
		return false
	if ring_index < 0 or ring_index >= ring_capacity:
		return false
	
	var old_index := equipped_rings.find(item)
	var displaced := equipped_rings[ring_index]
	equipped_rings[ring_index] = item
	if old_index != -1 and old_index != ring_index:
		equipped_rings[old_index] = displaced
	stats_changed.emit()
	return true

func unequip_ring(ring_index: int) -> bool:
	if ring_index < 0 or ring_index >= ring_capacity:
		return false
	if equipped_rings[ring_index] == null:
		return false
	equipped_rings[ring_index] = null
	stats_changed.emit()
	return true

func remove_ring(item: InventoryItem) -> bool:
	if not ring_collection.has(item):
		return false
	ring_collection.erase(item)
	for index in equipped_rings.size():
		if equipped_rings[index] == item:
			equipped_rings[index] = null
	stats_changed.emit()
	return true

func preview_delta(candidate: InventoryItem, target_slot: EquipmentSlot.Type, stats: StatsComponent) -> Dictionary:
	if stats == null or stats.base == null or candidate == null \
			or not candidate.is_equippable() \
			or target_slot == EquipmentSlot.Type.NONE:
		return {}

	var current := equipment.get(target_slot, null) as InventoryItem
	if current == candidate:
		return {}

	# Everything the player holds now, minus the item that would come off.
	# The preview sheet is a CharacterStats of its own, so the player is untouched.
	var held: Array[StatStrategy] = stats.get_stat_strategies(current)
	if not stats.has_source(candidate):
		held.append_array(StatsComponent.stat_strategies_in(candidate.data.strategies))

	var preview := CharacterStats.new()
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
		EquipmentSlot.Type.CHEST,
		EquipmentSlot.Type.LEGS,
		EquipmentSlot.Type.SHOES,
	] :
		var item := equipment.get(slot) as InventoryItem
		if item != null and item.data != null:
			out[_slot_key(slot)] = item.data.id
	return out

func _slot_key(slot):
	pass

## REMOVE
func export_equipped_ids() -> Array[String]:
	var out: Array[String] = []
	out.resize(int(EquipmentSlot.Type.RING_2) + 1)
	for slot: EquipmentSlot.Type in equipment:
		var item := equipment[slot] as InventoryItem
		out[int(slot)] = "" if item == null or item.data == null else item.data.id 
	return out

func export_storage_ids() -> Array[String]:
	var out: Array[String] = []
	out.resize(storage.size())
	for i in storage.size():
		var item := storage[i]
		out[i] = "" if item == null or item.data == null else item.data.id
	return out

func restore_from_ids(equipped: Array[String], stored: Array[String]) -> void:
	for slot in equipment:
		equipment[slot] = null
	storage.resize(maxi(max_storage_slots, stored.size()))
	for i in storage.size():
		storage[i] = null
	
	var last_slot: int = int(EquipmentSlot.Type.RING_2)
	for i in mini(equipped.size(), last_slot + 1):
		var id: String = equipped[i]
		if id.is_empty():
			continue
		var data := ItemRegistery.get_item(id)
		if data == null:
			_unknown(id)
			continue
		if not data is EquipmentData:
			push_warning("ItemRegistry: %s is not equipment, not equipping" % id)
			continue
		var equipment_data := data as EquipmentData
		var slot: EquipmentSlot.Type = i
		if not _is_valid_slot_for_item(equipment_data, slot):
			push_warning("Item '%s' is not valid for slot %d, skipping" % [id, i])
			continue
		equipment[slot] = InventoryItem.new(equipment_data)
	for i in stored.size():
		var id: String = stored[i]
		if id.is_empty():
			continue
		var data := ItemRegistery.get_item(id)
		if data == null:
			_unknown(id)
			continue
		var item := InventoryItem.new(data)
		if i < storage.size():
			storage[i] = item
		elif not add_item(item):
			push_warning("Bag full while restoring '%s'" % id)

func _unknown(id: String) -> void:
	push_warning("Save references unknown item id: " + id)
	_unknown_ids.append(id)


func _get_empty_storage_slot() -> int:
	var index = storage.find(null)
	return index

func _is_storage_full() -> bool:
	return storage.find(null) == -1
