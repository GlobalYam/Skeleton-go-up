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

const BONUS_KEYS: Array[StringName] = [
	&"max_health", &"move_speed", &"attack", &"attack_speed", &"attack_size",
	&"defence", &"crit_chance", &"crit_multi", &"iframes", &"life_steal",
]

func get_effective_stats() -> Dictionary:
	var out: Dictionary = {}
	for key in BONUS_KEYS:
		var value: float = float(get("bonus_" + key))
		if not is_zero_approx(value):
			out[key] = value
	return out

func get_slot_type_ord() -> int:
	return int(equipment_slot_type)
