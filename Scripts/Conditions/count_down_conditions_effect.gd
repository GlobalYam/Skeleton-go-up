class_name CountDownConditionsEffect
extends ConditionEffect

## Counts every condition on the holder down, this one included: their time passes sooner.
## Waits for the next physics frame, see ConditionComponent.count_down()

@export var seconds: float = 0.5

func run(holder: Character, _condition: Condition) -> void:
	holder.count_down_conditions(seconds)
