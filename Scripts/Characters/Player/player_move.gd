extends State
class_name PlayerMove

var player: Player
@onready var player_model: Node3D = %PlayerModel

func enter():
	player = get_parent().character
	player.set_collision_layer_value(2, true)
	player.set_collision_mask_value(3, true)


func physics_update(_delta: float):
	player.face_aim()
	player.move()
	if Input.is_action_just_pressed("attack"):
		player.attack()
	if player.velocity == Vector3.ZERO:
		state_transitioned.emit(self, "playeridle")
	if Input.is_action_just_pressed("dash") and player.dash_cooldown <= 0:
		state_transitioned.emit(self, "playerdash")
