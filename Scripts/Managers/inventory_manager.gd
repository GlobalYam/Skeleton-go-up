class_name InventoryManager
extends Node

signal stats_changed

@export var max_inventory_slots: int = 20
var inventory: Array[ItemData] = []

var equipment: Dictionary = {
	EquipmentSlot.Type.HAND: null,
	EquipmentSlot.Type.HEAD: null,
	EquipmentSlot.Type.CHEST: null,
	EquipmentSlot.Type.LEGS: null,
	EquipmentSlot.Type.SHOES: null,
	EquipmentSlot.Type.RING_1: null,
	EquipmentSlot.Type.RING_2: null,
}

func _ready() -> void:
	inventory.resize(max_inventory_slots)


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
	var empty_index = inventory.find(null)
	if empty_index != -1:
		inventory[empty_index] = item
		equipment[slot] = null
		return true
	return false

func get_total_stat_bonuses():
	var totals = {
		"health": 0.0,
		"bonus_health": 0.0,
		"stamina": 0.0,
		"move_speed": 0.0,
		"attack": 0.0,
		"defence": 0.0,
		"crit_chance": 0.0,
		"crit_multi": 0.0,
	}
