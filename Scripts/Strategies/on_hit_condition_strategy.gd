class_name OnHitConditionStrategy
extends AttackStrategy

## Applies a condition every time an attack hits something: to the attacker, such as the Skirt's
## short attack speed boost, or with apply_to_target to the one hit, such as the Boots' slow.
## One attack that hits three enemies applies it three times. Does not change the hit's damage

@export var condition: ConditionData
## How likely each hit is to apply it, 1 for every hit
@export_range(0.0, 1.0, 0.01) var chance := 1.0
## Gives the condition to the character hit instead of the attacker
@export var apply_to_target := false

func modify_hit_damage(attack: Attack, target: Node3D, damage: float) -> float:
	if condition == null or randf() > chance:
		return damage
	var source := attack.get_source()
	var receiver := target as Character if apply_to_target else source
	if receiver != null:
		receiver.apply_condition(condition, source)
	return damage
