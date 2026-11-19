class_name EquipmentData
extends ItemData

@export var equipment_slot_type: EquipmentSlot.Type = EquipmentSlot.Type.NONE
@export var visual_profile: EquipmentVisualProfile
## The item's plain stat bonuses as stat name to amount, from its StatBonusStrategy (stats at 0 left out).
## Used by the tooltip
func get_effective_stats() -> Dictionary:
	var out: Dictionary = {}
	for strategy in strategies:
		var bonus := strategy as StatBonusStrategy
		if bonus == null:
			continue
		var bonuses := bonus.get_bonuses()
		for key: StringName in bonuses:
			out[key] = float(out.get(key, 0.0)) + float(bonuses[key])
	return out

func get_slot_type_ord() -> int:
	return int(equipment_slot_type)
