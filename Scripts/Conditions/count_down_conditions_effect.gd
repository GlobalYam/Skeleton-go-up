class_name CountDownConditionsEffect
extends ConditionEffect

## Counts every condition on the holder down, this one included: their time passes sooner.
## Waits for the next physics frame, see ConditionComponent.count_down()

@export var seconds: float = 0.5
## Only conditions of this one's name, such as the Shorts' "Speedy". Empty counts down every one
@export var only: ConditionData

func run(holder: Character, _condition: Condition) -> void:
	holder.count_down_conditions(seconds, only)
