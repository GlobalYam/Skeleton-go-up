extends EnemyState
class_name EnemyAttack

var player = Player
var enemy: Node
var attack_timer

func enter():
	enemy = get_parent().get_parent()
	player = get_tree().get_first_node_in_group("player")
	attack_timer = 3


func physics_update(_delta: float):
	if !enemy.is_on_floor():
		state_transitioned.emit(self, "enemyidle")
	elif attack_timer <= 0:
		state_transitioned.emit(self, "enemycombat")
	else:
		enemy.attack(player.global_position - enemy.global_position)
		attack_timer -= _delta
		enemy.velocity = Vector3.ZERO
		
		enemy.nav_agent.set_target_position(player.global_position)
		enemy.look_at(Vector3(player.global_position.x, enemy.global_position.y, player.global_position.z), Vector3.UP)


func _on_health_component_damage_taken() -> void:
	state_transitioned.emit(self, "enemyhurt")
