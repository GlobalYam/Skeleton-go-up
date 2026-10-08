extends EnemyState
class_name EnemyDeath

## Seconds the body stays in the level before it is removed
@export var despawn_time := 1.5
## Tips the body over while dead. Turn off for enemies that have a death animation
@export var tip_over := true

var enemy: Enemy
var stun: float

func enter():
	enemy = get_parent().get_parent()
	# Dead bodies can't be hit or block anyone, but still rest on the floor
	enemy.collision_layer = 0
	# Tells the room this enemy is gone, see BaseRoom.on_enemy_killed
	enemy.killed.emit()
	var player: Player = get_tree().get_first_node_in_group("player")
	if player:
		player.add_cash(enemy.cash_reward)
	get_tree().create_timer(despawn_time).timeout.connect(enemy.queue_free)

func physics_update(_delta: float):
	if tip_over:
		enemy.transform.basis = enemy.transform.basis.rotated(Vector3.RIGHT, 1*_delta)
	if enemy.is_on_floor():
		enemy.velocity = Vector3.ZERO
