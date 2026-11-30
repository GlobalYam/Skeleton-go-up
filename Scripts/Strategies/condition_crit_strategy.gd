class_name ConditionCritStrategy
extends AttackStrategy

## Hits on a target that has a condition are always critical hits, such as against bleeding enemies.
## The crit is decided before the hit applies anything, so a hit that causes the condition is not
## made a crit by it. Used by the Ghetto Bludgeon

@export var condition: ConditionData

func modify_crit_chance(_attack: Attack, target: Node3D, chance: float) -> float:
	var character := target as Character
	if condition != null and character != null and character.has_condition(condition):
		return 100.0
	return chance
