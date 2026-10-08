extends EnemyState
class_name EnemyAttack

## Seconds the enemy stands still before it strikes, the player's chance to get out of the way
@export var windup_time := 0.6
## Seconds the enemy stands still after striking, before it starts chasing again
@export var recovery_time := 1.2

var player = Player
var enemy: Node
var attack_timer: float
var has_attacked: bool

func enter():
	enemy = get_parent().get_parent()
	player = get_tree().get_first_node_in_group("player")
	attack_timer = 0.0
	has_attacked = false


# One strike per visit to this state: wind up, strike, recover, then back to chasing
func physics_update(_delta: float):
	if !enemy.is_on_floor():
		state_transitioned.emit(self, "enemyidle")
		return
	attack_timer += _delta
	enemy.velocity = Vector3.ZERO
	if not has_attacked:
		# Keeps turning toward the player until the strike, after that the direction is locked
		enemy.nav_agent.set_target_position(player.global_position)
		enemy.look_at(Vector3(player.global_position.x, enemy.global_position.y, player.global_position.z), Vector3.UP)
		if attack_timer >= windup_time:
			enemy.attack(player.global_position - enemy.global_position)
			has_attacked = true
	elif attack_timer >= windup_time + recovery_time:
		state_transitioned.emit(self, "enemycombat")


func _on_health_component_damage_taken() -> void:
	state_transitioned.emit(self, "enemyhurt")
