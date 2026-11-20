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

var rolled_stats: Dictionary = {}
var roll_seed: int = 0
var _instance_strategies: Array[Strategy] = []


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
	for strategy in get_strategies():
		if strategy is StatBonusStrategy:
			var bonuses := (strategy as StatBonusStrategy).get_bonuses()
			for key: StringName in bonuses:
				merged[key] = float(merged.get(key, 0.0) + float(bonuses[key]))
	for key: StringName in bonus_stats:
		merged[key] = float(merged.get(key, 0.0) + float(bonus_stats[key]))
	return merged

func can_stack_with(other: InventoryItem) -> bool:
	return other != null and other.data == data \
		and rolled_stats.is_empty() and other.rolled_stats.is_empty() \
		and affixes.is_empty() and other.affixes.is_empty()

func start_cooldown(seconds: float) -> void:
	cooldown_until_ms = (Time.get_ticks_msec() + int(seconds * 1000.0)) \
		if seconds > 0.0 else 0

func is_on_cooldown() -> bool:
	return cooldown_until_ms > 0 and Time.get_ticks_msec() < cooldown_until_ms

func get_strategies() -> Array[Strategy]:
	if data == null:
		return []
	if rolled_stats.is_empty():
		return data.strategies
	if _instance_strategies.is_empty():
		_instance_strategies = build_instance_strategies()
	return _instance_strategies

func get_roll_data() -> Dictionary:
	if rolled_stats.is_empty():
		return {}
	return {"stats": _string_keys(rolled_stats), "seed": roll_seed}

func apply_roll_data(saved: Dictionary) -> void:
	rolled_stats.clear()
	var saved_stats: Dictionary = saved.get("stats", {})
	for key in saved_stats:
		rolled_stats[StringName(key)] = float(saved_stats[key])
	roll_seed = int(saved.get("seed", 0))
	clear_roll_cache()

static func _string_keys(source: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for key in source:
		out[String(key)] = source[key]
	return out

func build_instance_strategies() -> Array[Strategy]:
	var out: Array[Strategy] = []
	var has_stat_bonus := false
	
	for strategy in data.strategies:
		if strategy == null:
			continue
		var copy := strategy.duplicate() as Strategy
		if copy == null:
			continue
		if copy is StatBonusStrategy:
			has_stat_bonus = true
			var bonus := copy as StatBonusStrategy
			for key in rolled_stats:
				var stat_key := StringName(key)
				bonus.set(stat_key, float(rolled_stats[key]))
		out.append(copy)
	
	if not has_stat_bonus:
		var bonus := StatBonusStrategy.new()
		for key in rolled_stats:
			bonus.set(StringName(key), float(rolled_stats[key]))
		out.append(bonus)
	
	return out

func clear_roll_cache() -> void:
	_instance_strategies.clear()
