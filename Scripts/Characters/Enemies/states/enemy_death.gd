extends State
class_name EnemyDeath

## Seconds from death until the body is gone. It dissolves (see Dissolve) during the last
## dissolve_time of them
@export var despawn_time := 1.25
## Seconds the body takes to dissolve, at the end of despawn_time
@export var dissolve_time := 1.0
## The colour of the glowing edge as the body dissolves
@export var dissolve_color := Dissolve.DEFAULT_EDGE_COLOR

var enemy: Enemy
var stun: float

func enter():
	enemy = get_parent().character
	# Dead bodies can't be hit or block anyone, but still rest on the floor
	enemy.collision_layer = 0
	# Tells the room this enemy is gone, see BaseRoom.on_enemy_killed
	enemy.killed.emit()
	# Cash and the death effect, shared by every character
	enemy.play_death_sound()
	enemy.die()
	var delay := maxf(despawn_time - dissolve_time, 0.0)
	var tween := Dissolve.run(enemy, minf(dissolve_time, despawn_time), dissolve_color, delay)
	tween.tween_callback(enemy.queue_free)

func physics_update(_delta: float):
	if enemy.is_on_floor():
		enemy.velocity = Vector3.ZERO
