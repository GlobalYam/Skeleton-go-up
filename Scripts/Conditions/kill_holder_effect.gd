class_name KillHolderEffect
extends ConditionEffect

## Kills the character that has it the normal way (HealthComponent.kill(): death state, died signal),
## such as when a boss skull's time is up (on_expire). See docs/conditions.md

func run(holder: Character, _condition: Condition) -> void:
	if holder.health != null and not holder.health.is_dead():
		holder.health.kill()
