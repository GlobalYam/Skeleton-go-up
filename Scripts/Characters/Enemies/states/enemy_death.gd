extends State
class_name EnemyDeath

## Seconds the body stays in the level before it is removed
@export var despawn_time := 1.5

var enemy: Enemy
var stun: float

func enter():
	enemy = get_parent().character
	# Dead bodies can't be hit or block anyone, but still rest on the floor
	enemy.collision_layer = 0
	# Tells the room this enemy is gone, see BaseRoom.on_enemy_killed
	enemy.killed.emit()
	# Cash and the death effect, shared by every character
	enemy.die(enemy.global_position, enemy)
	get_tree().create_timer(despawn_time).timeout.connect(enemy.queue_free)

func physics_update(_delta: float):
	if enemy.is_on_floor():
		enemy.velocity = Vector3.ZERO
