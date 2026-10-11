class_name InventoryItem
extends RefCounted


@export var data: ItemData

#Quantity in inventory
# Placeholder: goes away with stacking, once each item exists on its own in its owner's effect arrays
var quantity: int = 1

#Affixes
var bonus_stats: Dictionary = {}
var affixes: Array[String] = []

var cooldown_until_ms: int = 0

func _init(defenition: ItemData = null, amount: int = 1) -> void:
	data = defenition
	quantity = maxi(1, amount)

func is_valid() -> bool:
	return data != null and quantity > 0

func get_slot_type() -> EquipmentSlot.Type:
	return (data as EquipmentData).equipment_slot_type if data is EquipmentData\
		else EquipmentSlot.Type.NONE

func is_equippable() -> bool:
	return get_slot_type() != EquipmentSlot.Type.NONE

func get_effective_stats() -> Dictionary:
	var merged: Dictionary = {}
	if data is EquipmentData:
		merged = (data as EquipmentData).get_effective_stats()
	for key: StringName in bonus_stats:
		merged[key] = float(merged.get(key, 0.0) + float(bonus_stats[key]))
	return merged

func can_stack_with(other: InventoryItem) -> bool:
	return other != null and other.data == data \
		and affixes.is_empty() and other.affixes.is_empty()

func copy() -> InventoryItem:
	var clone := InventoryItem.new(data, quantity)
	clone.bonus_stats = bonus_stats.duplicate()
	clone.affixes = affixes.duplicate()
	return clone

func start_cooldown(seconds: float) -> void:
	cooldown_until_ms = (Time.get_ticks_msec() + int(seconds * 1000.0)) \
		if seconds > 0.0 else 0

func is_on_cooldown() -> bool:
	return cooldown_until_ms > 0 and Time.get_ticks_msec() < cooldown_until_ms
