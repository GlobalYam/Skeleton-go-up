@tool
class_name StatBonusStrategy
extends StatStrategy

## Adds a fixed amount to one stat. Every plain item bonus is one of these
## @tool only so the editor can list the stats in the dropdown below

## One of CharacterStats.stat_names(), picked from a dropdown in the inspector
@export var stat: String = "max_health"
@export var amount: float = 0.0

func apply(stats: CharacterStats) -> void:
	stats.set(stat, stats.get(stat) + amount)

func _validate_property(property: Dictionary) -> void:
	if property.name == "stat":
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = ",".join(CharacterStats.stat_names())
