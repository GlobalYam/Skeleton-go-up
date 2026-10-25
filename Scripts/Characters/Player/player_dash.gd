extends PlayerState
class_name PlayerDash

@onready var skeleton: Node3D = $"../../skeleton"

## Speed added on top of the player's move speed while dashing
@export var dash_bonus: float = 20
@export var dash_time: float = 2

var dash_timer: float
var dash_direction: Vector3
var dash_speed: float
var player: Player

func enter():
	player = get_parent().player
	dash_timer = 0
	# The direction and speed are locked for the whole dash
	dash_direction = player.get_input()
	if dash_direction.is_zero_approx():
		# The skeleton model's front is +Z
		dash_direction = Vector3(skeleton.global_basis.z.x, 0, skeleton.global_basis.z.z).normalized()
	dash_speed = player.stats.total_move_speed + dash_bonus
	player.dash(dash_direction, dash_speed)
	player.set_collision_layer_value(2, false)

func physics_update(_delta: float):
	dash_timer += 10 * _delta
	skeleton.rotate_object_local(Vector3.UP, 20*_delta)
	if dash_timer >= dash_time:
		player.move()
		if player.velocity == Vector3.ZERO:
			player_state_transitioned.emit(self, "playeridle")
		else:
			player_state_transitioned.emit(self, "playermove")
	else:
		player.dash(dash_direction, dash_speed)


## TODO: i-frames and passing through enemies
func _on_health_component_damage_taken() -> void:
	player_state_transitioned.emit(self, "playerhurt")
