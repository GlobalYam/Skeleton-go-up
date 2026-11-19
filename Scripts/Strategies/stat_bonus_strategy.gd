@tool
class_name StatBonusStrategy
extends StatStrategy

## Adds fixed amounts to the holder's stats. One per item: the Inspector lists every stat in
## CharacterStats.stat_names(), 0 for the stats this item leaves alone. A new stat in CharacterStats
## shows up here by itself.
## @tool only so the editor can list the stats

# Stat name to amount. Only stats that are not 0 are kept
var _amounts: Dictionary = {}

func apply(stats: CharacterStats) -> void:
	for key: StringName in _amounts:
		stats.set(key, stats.get(key) + _amounts[key])

## How much this adds to one stat, 0 if nothing
func get_amount(key: StringName) -> float:
	return float(_amounts.get(key, 0.0))

## Every stat this changes, as stat name to amount. Stats at 0 are left out. Used by tooltips and
## the ring text
func get_bonuses() -> Dictionary:
	return _amounts.duplicate()

# One Inspector field per stat, saved in the .tres under the stat's own name
func _get_property_list() -> Array[Dictionary]:
	var props: Array[Dictionary] = []
	for key in CharacterStats.stat_names():
		props.append({"name": String(key), "type": TYPE_FLOAT, "usage": PROPERTY_USAGE_DEFAULT})
	return props

func _get(property: StringName) -> Variant:
	if property in CharacterStats.stat_names():
		return get_amount(property)
	return null

func _set(property: StringName, value: Variant) -> bool:
	if not property in CharacterStats.stat_names():
		return false
	if is_zero_approx(float(value)):
		_amounts.erase(property)
	else:
		_amounts[property] = float(value)
	return true

# Lets the Inspector reset a stat to 0 with the revert arrow
func _property_can_revert(property: StringName) -> bool:
	return property in CharacterStats.stat_names()

func _property_get_revert(property: StringName) -> Variant:
	return 0.0 if property in CharacterStats.stat_names() else null
