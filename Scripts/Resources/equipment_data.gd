class_name EquipmentData
extends ItemData

@export var equipment_slot_type: EquipmentSlot.Type = EquipmentSlot.Type.NONE
@export var visual_profile: EquipmentVisualProfile
## The item's plain stat bonuses as stat name to amount, added up from its StatBonusStrategy entries.
## Used by the tooltip
func get_effective_stats() -> Dictionary:
	var out: Dictionary = {}
	for strategy in strategies:
		var bonus := strategy as StatBonusStrategy
		if bonus and not is_zero_approx(bonus.amount):
			var key := StringName(bonus.stat)
			out[key] = float(out.get(key, 0.0)) + bonus.amount
	return out

func get_slot_type_ord() -> int:
	return int(equipment_slot_type)
