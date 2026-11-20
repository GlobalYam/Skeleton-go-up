extends State
class_name EnemyCombatPursue

## Picks a point near the player it can attack from and moves to it. 
## Attacks the player when within reach
## Return to cobat idle when at goalpoint

## The angle of the goal relative to enemy and player in degrees. 
## See Enemy.choose_point_in_range
@export var flank_angle := 90.0

## Propability that the enemy chooses a completely random point in the level
@export var random_move_propability := 0.3

## Stuck timer: how long the enemy can stay stuck (not moving) until it gives up
@export var stuck_time_max = 0.2 
@onready var stuck_time_current = stuck_time_max

var player: Player
var enemy: Enemy

func enter():
	enemy = get_parent().character
	player = get_tree().get_first_node_in_group("player")
	stuck_time_current = stuck_time_max
	if player == null:
		return
	# 
	if randf() < random_move_propability:
		enemy.nav_agent.set_target_position(enemy.choose_random_point())
	else:
		enemy.nav_agent.set_target_position(
			enemy.choose_point_in_range(player, enemy.get_attack_reach(), flank_angle))

func physics_update(_delta: float):
	if !enemy.is_on_floor():
		state_transitioned.emit(self, "enemyidle")
		return
	enemy.velocity = Vector3.ZERO
	
	# Without player, wait in idle until one is found
	if player == null:
		state_transitioned.emit(self, "enemycombatidle")
		return

	# Given a combat token: chase straight on instead
	if enemy.has_token:
		state_transitioned.emit(self, "enemycombat")
		return

	# If the player comes within attack reach, stop and attack
	if enemy.target_in_reach(player):
		state_transitioned.emit(self, "enemywindup")
		return

	# Too far from the player, likely off-screen: walk back first
	if enemy.outside_outer_range(player):
		state_transitioned.emit(self, "enemycombatposition")
		return

	# When done, go to idle
	if enemy.nav_agent.is_navigation_finished():
		state_transitioned.emit(self, "enemycombatidle")
		return
	var next_nav_point: Vector3 = enemy.nav_agent.get_next_path_position()
	# Flat, so a path point a little above the enemy's origin never lifts it off the floor
	var direction := next_nav_point - enemy.global_position
	direction.y = 0.0
	direction = direction.normalized()

	# Stuck: barely getting closer to the next path point, for example pushing into or sliding
	# along another enemy. Counts the real movement since last frame along the way it wants to go,
	# so sliding sideways or jittering in place counts as stuck too
	var real_velocity := enemy.get_real_velocity()
	var progress := Vector3(real_velocity.x, 0.0, real_velocity.z).dot(direction)
	if progress < enemy.stats.total.move_speed * 0.2:
		stuck_time_current -= _delta
		if stuck_time_current <= 0:
			state_transitioned.emit(self, "enemycombatidle")
			return
	else:
		# reset when movement is back to regular
		stuck_time_current = stuck_time_max

	enemy.face_point(next_nav_point)
	enemy.velocity = direction * enemy.stats.total.move_speed
