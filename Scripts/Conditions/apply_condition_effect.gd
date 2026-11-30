class_name ApplyConditionEffect
extends ConditionEffect

## Applies another condition to the same character

@export var condition: ConditionData

func run(holder: Character, from: Condition) -> void:
	holder.apply_condition(condition, from.get_applier())
