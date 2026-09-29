extends EnemyState
class_name EnemyFight

@onready var enemy: Enemy = $"../.."

var player = Player

func enter():
	player = get_tree().get_first_node_in_group("player")
	enemy.velocity = Vector3.ZERO


func physics_update(_delta: float):
	if player:
		enemy.look_at(player.position)
		var direction := (enemy.transform.basis * Vector3(player.position.x, -9.81, player.position.z))
		enemy.velocity = Vector3(direction) * enemy.speed
