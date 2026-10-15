class_name InventoryManager
extends Node

signal stats_changed
signal inventory_rejected(reason: String)

enum SortMode { NONE, TYPE, NAME}

@export var max_storage_slots: int = 16
var storage: Array[InventoryItem] = []
var equipment: Dictionary[EquipmentSlot.Type, InventoryItem] = {
	EquipmentSlot.Type.HAND: null,
	EquipmentSlot.Type.HEAD: null,
	EquipmentSlot.Type.CHEST: null,
	EquipmentSlot.Type.LEGS: null,
	EquipmentSlot.Type.SHOES: null,
	EquipmentSlot.Type.RING_1: null,
	EquipmentSlot.Type.RING_2: null,
}
var _unknown_ids: PackedStringArray = []

func _ready() -> void:
	storage.resize(max_storage_slots)

func get_equipped_items() -> Array[InventoryItem]:
	var equipped: Array[InventoryItem] = []
	for slot in equipment:
		var item := equipment[slot] as InventoryItem
		if item:
			equipped.append(item)
	return equipped

func apply_equipment_bonuses(stats: PlayerStats) -> void:
	if stats:
		stats.update_equipment_bonuses(get_equipped_items())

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
