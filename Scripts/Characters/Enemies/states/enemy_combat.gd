extends State
class_name EnemyCombat

## Chases the player straight on and attacks as soon as they are within reach. Used by enemies that
## hold a combat token (see BaseRoom.combat_tokens); the others circle in EnemyCombatIdle/Pursue

var player: Player
var enemy: Enemy

func enter():
	enemy = get_parent().character
	player = get_tree().get_first_node_in_group("player")

func physics_update(_delta: float):
	if !enemy.is_on_floor():
		state_transitioned.emit(self, "enemyidle")
		return
	enemy.velocity = Vector3.ZERO
	# The player can enter the level after the enemy does, so it is looked for until found
	if player == null:
		player = get_tree().get_first_node_in_group("player")
	if player == null:
		return

	# Without a token, back to the normal loop
	if not enemy.has_token:
		state_transitioned.emit(self, "enemycombatidle")
		return

	# If the player is within attack reach, choose violence
	if enemy.target_in_reach(player):
		state_transitioned.emit(self, "enemywindup")
		return

	enemy.nav_agent.set_target_position(player.global_position)
	var next_nav_point: Vector3 = enemy.nav_agent.get_next_path_position()
	# Flat, so a path point a little above the enemy's origin never lifts it off the floor
	var direction := next_nav_point - enemy.global_position
	direction.y = 0.0
	enemy.face_point(next_nav_point)
	enemy.velocity = direction.normalized() * enemy.stats.total.move_speed
