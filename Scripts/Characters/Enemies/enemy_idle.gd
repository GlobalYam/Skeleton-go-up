extends EnemyState
class_name  EnemyIdle

## Starting point for an enemy's behaviour after spawning or taking damage.
## Falls until it has landed, then goes on to chasing

var enemy: Node
var player = Player

func enter():
	enemy = get_parent().enemy
	player = get_tree().get_first_node_in_group("player")


func physics_update(_delta: float):
	if not enemy.is_on_floor():
		enemy.velocity += enemy.get_gravity() * _delta
	else:
		enemy.velocity = Vector3.ZERO
		state_transitioned.emit(self, "enemycombat")


func _on_health_component_damage_taken() -> void:
	state_transitioned.emit(self, "enemyhurt")
