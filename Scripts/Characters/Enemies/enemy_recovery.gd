extends EnemyState
class_name EnemyRecovery

var enemy: Enemy
var recovery_timer: float

# The one place an enemy strikes. This state is only entered from a finished windup,
# so an enemy that is staggered or killed while winding up never attacks
func enter():
	enemy = get_parent().get_parent()
	enemy.velocity = Vector3.ZERO
	recovery_timer = 0.0
	var player: Player = get_tree().get_first_node_in_group("player")
	# Without a player the weapon falls back to the enemy's forward
	var direction := Vector3.ZERO
	if player:
		direction = player.global_position - enemy.global_position
	enemy.attack(direction)


func physics_update(_delta: float):
	if enemy.is_on_floor():
		enemy.velocity = Vector3.ZERO
	recovery_timer += _delta
	if recovery_timer >= enemy.stats.total.recovery_time:
		state_transitioned.emit(self, "enemycombat")


func _on_health_component_damage_taken() -> void:
	state_transitioned.emit(self, "enemyhurt")
