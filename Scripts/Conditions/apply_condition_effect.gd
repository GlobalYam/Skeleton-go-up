class_name ApplyConditionEffect
extends ConditionEffect

## Applies another condition to the same character

@export var condition: ConditionData
## Seconds it lasts, 0 for the condition's own duration
@export var duration := 0.0

func run(holder: Character, from: Condition) -> void:
	holder.apply_condition(condition, from.get_applier() if from != null else holder,
		duration if duration > 0.0 else -1.0)
