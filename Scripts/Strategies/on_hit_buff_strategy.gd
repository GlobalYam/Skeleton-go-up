class_name OnHitBuffStrategy
extends AttackStrategy

## Gives a new stack of a buff every time an attack hits something: to the attacker, such as the
## Skirt's short attack speed boost, or with apply_to_target to the one hit, such as the Boots' slow.
## Stacks have no limit, see BuffData. One attack that hits three enemies gives three stacks.
## Does not change the hit's damage

@export var buff: BuffData
## Gives the buff to the character hit instead of the attacker
@export var apply_to_target := false

func modify_hit_damage(attack: Attack, target: Node3D, damage: float) -> float:
	if buff == null:
		return damage
	var receiver: Node = target if apply_to_target else attack.source
	if receiver is Character and is_instance_valid(receiver):
		(receiver as Character).apply_buff(buff)
	return damage
