extends EnemyState
class_name EnemyHurt

## Seconds the enemy is stunned after a hit before it goes back to chasing
@export var stun_time := 1.0

var enemy: Enemy
var stun: float

func enter():
	enemy = get_parent().get_parent()
	enemy.velocity = Vector3.ZERO
	stun = stun_time

func physics_update(_delta: float):
	if enemy.stats.current_health <= 0:
		state_transitioned.emit(self, "enemydeath")
	if stun >= 0:
		stun -= _delta
	else:
		state_transitioned.emit(self, "enemycombat")
