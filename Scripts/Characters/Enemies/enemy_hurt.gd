extends EnemyState
class_name EnemyHurt

var enemy: Enemy
var stun: float

func enter():
	enemy = get_parent().get_parent()
	enemy.velocity = Vector3.ZERO
	stun = 1

func physics_update(_delta: float):
	if enemy.stats.current_health <= 0:
		state_transitioned.emit(self, "enemydeath")
	if stun >= 0:
		stun -= _delta
	else:
		state_transitioned.emit(self, "enemycombat")
