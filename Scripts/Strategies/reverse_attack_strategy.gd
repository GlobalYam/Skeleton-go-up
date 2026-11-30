class_name ReverseAttackStrategy
extends AttackStrategy

## Attacks come out behind the wielder, flying the opposite way from where they aimed: the
## spawn point is mirrored through the wielder, the attack turned round and its velocity reversed
## (the wielder's own movement included). The player has to aim backwards. Used by the Fedora

func on_spawn(attack: Attack) -> void:
	var source := attack.get_source()
	if source == null:
		return
	var offset := attack.global_position - source.global_position
	offset.y = 0.0
	attack.global_position -= offset * 2.0
	attack.rotate_y(PI)
	attack.velocity = -attack.velocity
