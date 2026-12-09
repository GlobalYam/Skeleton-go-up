class_name HealEffect
extends ConditionEffect
## Heals the holder, never past its max health. Shows the heal like every heal, see HealthComponent.heal()

@export var amount: float = 1.0

func run(holder: Character, _condition: Condition) -> void:
	if holder.health != null:
		holder.health.heal(amount)
