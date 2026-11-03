extends State
class_name PlayerIdle

var player: Player
@onready var player_model: Node3D = %PlayerModel

func enter():
	player = get_parent().character
	player.velocity = Vector3.ZERO
	player.set_collision_layer_value(2, true)
	player.set_collision_mask_value(3, true)

func physics_update(_delta: float):
	player.face_aim()
	if Input.is_action_just_pressed("attack"):
		player.attack()
	if not player.get_input().is_zero_approx():
		state_transitioned.emit(self, "playermove")
