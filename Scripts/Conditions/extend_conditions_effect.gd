class_name ExtendConditionsEffect
extends ConditionEffect

## Extends every condition on the holder, this one included

@export var seconds: float = 0.5

func run(holder: Character, _condition: Condition) -> void:
	holder.extend_conditions(seconds)
