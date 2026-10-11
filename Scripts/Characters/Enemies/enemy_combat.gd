extends EnemyState
class_name EnemyCombat

var player: Player
var enemy: Node

func enter():
	enemy = get_parent().get_parent()
	player = get_tree().get_first_node_in_group("player")


func physics_update(_delta: float):
	if !enemy.is_on_floor():
		state_transitioned.emit(self, "enemyidle")
	else:
		enemy.velocity = Vector3.ZERO
		# The player can enter the level after the enemy does, so it is looked for until found
		if player == null:
			player = get_tree().get_first_node_in_group("player")
		if player == null:
			return
		
		enemy.nav_agent.set_target_position(player.global_position)
		var next_nav_point = enemy.nav_agent.get_next_path_position()
		enemy.look_at(Vector3(next_nav_point.x, enemy.global_position.y, next_nav_point.z), Vector3.UP)
		enemy.velocity = (next_nav_point - enemy.global_position).normalized() * enemy.stats.total_move_speed


func _on_navigation_agent_3d_target_reached() -> void:
	state_transitioned.emit(self, "enemywindup")


func _on_health_component_damage_taken() -> void:
	state_transitioned.emit(self, "enemyhurt")
