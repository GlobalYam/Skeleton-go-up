class_name RandomEffect
extends ConditionEffect

## Runs one of its effects, picked at random each time: the camo Sleeveless gives one of Frost, Rush
## or Heat

@export var effects: Array[ConditionEffect] = []

func run(holder: Character, condition: Condition) -> void:
	var usable := effects.filter(func(effect: ConditionEffect) -> bool: return effect != null)
	if not usable.is_empty():
		(usable.pick_random() as ConditionEffect).run(holder, condition)
