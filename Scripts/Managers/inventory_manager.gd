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
	
	storage.erase(item)
	
	if previous != null and previous != item:
		if not add_item(previous):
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

func add_item(item: ItemData) -> bool:
	if item == null:
		return false
	if _is_storage_full():
		return false
	var empty_index := _get_empty_storage_slot()
	storage[empty_index] = item
	return true

func _get_empty_storage_slot() -> int:
	var index = storage.find(null)
	return index

func _is_storage_full() -> bool:
	return storage.find(null) == -1
