extends State
class_name EnemyCombatPosition

## Enemies try to get close enough to be visible.
## Enemy.position_outer_range. Walks toward a point within Enemy.position_inner_range on its own
## side of the player and goes back to EnemyCombatIdle once it is inside the inner range.
## Never attacks: every enemy's reach is shorter than the inner range

## How far round the player the point may be, in degrees. See Enemy.choose_point_in_range
@export var flank_angle := 30.0

## Stuck timer: how long the enemy can stay stuck (not moving) until it picks a new point
@export var stuck_time_max := 0.2
var stuck_time_current: float

var player: Player
var enemy: Enemy
## Where the player stood when the current point was picked
var picked_around: Vector3

func enter():
	enemy = get_parent().character
	player = get_tree().get_first_node_in_group("player")
	if player:
		_pick_point()

func physics_update(_delta: float):
	if !enemy.is_on_floor():
		state_transitioned.emit(self, "enemyidle")
		return
	enemy.velocity = Vector3.ZERO

	# Without player, wait in idle until one is found
	if player == null:
		state_transitioned.emit(self, "enemycombatidle")
		return

	# Close enough again: back to the normal combat loop
	if enemy.inside_inner_range(player):
		state_transitioned.emit(self, "enemycombatidle")
		return

	# Arrived, or the player has moved well away from where the point was picked: head for a new
	# point, so the enemy follows the player instead of walking to where they used to be
	var player_moved := Vector2(player.global_position.x - picked_around.x,
			player.global_position.z - picked_around.z).length()
	if enemy.nav_agent.is_navigation_finished() or player_moved > enemy.position_inner_range / 2.0:
		_pick_point()
		return
	var next_nav_point: Vector3 = enemy.nav_agent.get_next_path_position()
	# Flat, so a path point a little above the enemy's origin never lifts it off the floor
	var direction := next_nav_point - enemy.global_position
	direction.y = 0.0
	direction = direction.normalized()

	# Stuck: barely getting closer to the next path point. Picks a new point instead of giving up,
	# since going back to idle would send it straight here again
	var real_velocity := enemy.get_real_velocity()
	var progress := Vector3(real_velocity.x, 0.0, real_velocity.z).dot(direction)
	if progress < enemy.stats.total.move_speed * 0.2:
		stuck_time_current -= _delta
		if stuck_time_current <= 0:
			_pick_point()
			return
	else:
		stuck_time_current = stuck_time_max

	enemy.face_point(next_nav_point)
	enemy.velocity = direction * enemy.stats.total.move_speed

## A point on the ground within the inner range, on the enemy's side of the player
func _pick_point() -> void:
	stuck_time_current = stuck_time_max
	picked_around = player.global_position
	enemy.nav_agent.set_target_position(
		enemy.choose_point_in_range(player, enemy.position_inner_range, flank_angle))
