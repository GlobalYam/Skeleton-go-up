extends EnemyState
class_name EnemyDeath

var enemy: Enemy
var stun: float

func enter():
	enemy = get_parent().get_parent()

func physics_update(_delta: float):
	enemy.transform.basis = enemy.transform.basis.rotated(Vector3.RIGHT, 1*_delta)
	if enemy.is_on_floor():
		enemy.velocity = Vector3.ZERO
