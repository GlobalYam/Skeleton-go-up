class_name DamageHolderEffect
extends ConditionEffect

## Damages the character that has the condition, such as a bleed

@export var damage: float = 1.0
## How much it counts towards staggering the holder. 0 never adds up to a stagger
@export var stance_multiplier: float = 0.0

func run(holder: Character, condition: Condition) -> void:
	# No condition when an item's trigger runs it (the camo Jacket): then nobody dealt it
	holder.health.take_damage(damage, stance_multiplier, condition.get_applier() if condition != null else null)
