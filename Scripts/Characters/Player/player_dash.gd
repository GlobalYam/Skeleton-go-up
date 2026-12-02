extends State
class_name PlayerDash

@onready var skeleton: Node3D = %PlayerModel

## The dash speed is the player's move speed times this
@export var dash_multiplier: float = 3
## Metres every dash covers, whatever the move speed
@export var dash_distance: float = 6
## Seconds from the start of a dash until the next one, at base move speed.
## A higher move speed shortens it, a lower one lengthens it
@export var dash_cooldown: float = 0.5

## How far the dash has gone by its own count, not measured, so dashing into a wall still ends it
var dash_traveled: float
## Distance for this dash, after any DashLengthStrategy on the player
var dash_length: float
var dash_direction: Vector3
var dash_speed: float
var player: Player

## Attacks and enemies do not touch the player while dashing: collision layer 2 and mask 3 are off.
## A longer dash therefore keeps the player invulnerable for longer too
func enter():
	player = get_parent().character
	dash_traveled = 0
	dash_length = _get_dash_length()
	# Never 0 or less, which would make the dash endless
	var move_speed := maxf(player.stats.total.move_speed, 1.0)
	dash_speed = move_speed * dash_multiplier
	var speed_up_ratio := move_speed / player.stats.base.move_speed
	player.dash_cooldown = dash_cooldown / speed_up_ratio
	
	# The direction and speed are locked for the whole dash
	dash_direction = player.get_input()
	if dash_direction.is_zero_approx():
		# The skeleton model's front is +Z
		dash_direction = Vector3(skeleton.global_basis.z.x, 0, skeleton.global_basis.z.z).normalized()
	player.face_direction(dash_direction)
	player.animation.set_dashing(true)
	_step(get_physics_process_delta_time())
	player.set_collision_layer_value(2, false)
	player.set_collision_mask_value(3, false)

## Also runs when the dash is cut short, for example by dying
func exit():
	player.animation.set_dashing(false)

func physics_update(_delta: float):
	if dash_traveled >= dash_length:
		player.move()
		if player.velocity == Vector3.ZERO:
			state_transitioned.emit(self, "playeridle")
		else:
			state_transitioned.emit(self, "playermove")
	else:
		_step(_delta)

## The exported distance with every DashLengthStrategy on the player applied in order
func _get_dash_length() -> float:
	var length := dash_distance
	for strategy in player.stats.get_strategies():
		if strategy is DashLengthStrategy:
			length = strategy.apply_to_distance(length)
	return maxf(length, 0.1)

## Moves the player one frame's worth of the dash. The last step is shortened to end exactly at dash_length
func _step(delta: float) -> void:
	# Hit stop: no time passes, so nothing moves
	if delta <= 0:
		return
	var step_distance := delta * dash_speed
	if dash_traveled + step_distance >= dash_length:
		step_distance = dash_length - dash_traveled
		dash_traveled = dash_length
	else:
		dash_traveled += step_distance
	player.dash(dash_direction, step_distance / delta)
