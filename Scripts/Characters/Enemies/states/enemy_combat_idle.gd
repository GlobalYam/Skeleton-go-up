extends State
class_name EnemyCombatIdle

## Stands between attacks, facing the player. Attacks as soon as the player is within reach,
## otherwise goes to EnemyCombatPursue once the timer runs out

## Shortest and longest wait, in seconds, before pursuing
@export var min_wait_time := 0.05
@export var max_wait_time := 0.3

var player: Player
var enemy: Enemy
## Seconds left before pursuing
var timer: float

func enter():
	enemy = get_parent().character
	player = get_tree().get_first_node_in_group("player")
	timer = randf_range(min_wait_time, max_wait_time)

func physics_update(_delta: float):
	if !enemy.is_on_floor():
		state_transitioned.emit(self, "enemyidle")
		return
	enemy.velocity = Vector3.ZERO
	# If no player, wait and look
	if player == null:
		player = get_tree().get_first_node_in_group("player")
	if player == null:
		return

	# Given a combat token: chase straight on instead
	if enemy.has_token:
		state_transitioned.emit(self, "enemycombat")
		return

	# If the player is within attack reach, choose violence
	if enemy.target_in_reach(player):
		state_transitioned.emit(self, "enemywindup")
		return

	# Too far from the player, likely off-screen: walk back first
	if enemy.outside_outer_range(player):
		state_transitioned.emit(self, "enemycombatposition")
		return

	enemy.face_point(player.global_position)

	# When time runs out. Pursue
	timer -= _delta
	if timer <= 0.0:
		state_transitioned.emit(self, "enemycombatpursue")
