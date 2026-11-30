extends State
class_name EnemyCombatRetreat

## Backs away from a player who came too close, to a point it can still attack from. Never attacks on
## the way. Entered from EnemyIdle only, see Enemy.combat_state_name(), so it is decided once per
## attack or stagger

## How far round the player the point may be, in degrees. See Enemy.choose_point_in_range
@export var flank_angle := 90.0
## The point is between these shares of the enemy's reach away from the player
@export var min_reach_share := 0.6
@export var max_reach_share := 0.9
## Seconds before it stops wherever it is
@export var max_time := 2.0
## Stuck timer: how long the enemy can stay stuck (not moving) until it gives up
@export var stuck_time_max := 0.2

var enemy: Enemy
var time_left: float
var stuck_time_current: float

func enter():
	enemy = get_parent().character
	stuck_time_current = stuck_time_max
	time_left = 0.0
	var player: Player = get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var point := enemy.choose_point_in_range(player, enemy.get_attack_reach(), flank_angle,
			min_reach_share, max_reach_share)
	# Cornered: with no free point behind it the choice falls back to the player. Stays and fights
	if enemy.flat_distance(point, player.global_position) \
			<= enemy.flat_distance(enemy.global_position, player.global_position):
		return
	enemy.nav_agent.set_target_position(point)
	time_left = max_time

func physics_update(_delta: float):
	if !enemy.is_on_floor():
		state_transitioned.emit(self, "enemyidle")
		return
	enemy.velocity = Vector3.ZERO

	time_left -= _delta
	if time_left <= 0.0 or enemy.nav_agent.is_navigation_finished():
		state_transitioned.emit(self, "enemycombatidle")
		return
	var next_nav_point: Vector3 = enemy.nav_agent.get_next_path_position()
	# Flat, so a path point a little above the enemy's origin never lifts it off the floor
	var direction := next_nav_point - enemy.global_position
	direction.y = 0.0
	direction = direction.normalized()

	# Stuck: barely getting closer to the next path point, see EnemyCombatPursue
	var real_velocity := enemy.get_real_velocity()
	var progress := Vector3(real_velocity.x, 0.0, real_velocity.z).dot(direction)
	if progress < enemy.stats.total.move_speed * 0.2:
		stuck_time_current -= _delta
		if stuck_time_current <= 0.0:
			state_transitioned.emit(self, "enemycombatidle")
			return
	else:
		stuck_time_current = stuck_time_max

	enemy.face_point(next_nav_point)
	enemy.velocity = direction * enemy.stats.total.move_speed
