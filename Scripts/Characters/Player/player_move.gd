extends PlayerState
class_name PlayerMove

var player: Player
@onready var player_model: Node3D = %PlayerModel

func enter():
	player = get_parent().player
	player.set_collision_layer_value(2, true)


func physics_update(_delta: float):
	player.move()
	if Input.is_action_just_pressed("attack"):
		player.attack()
	if player.velocity == Vector3.ZERO:
		player_state_transitioned.emit(self, "playeridle")
	if Input.is_action_just_pressed("dash"):
		player_state_transitioned.emit(self, "playerdash")


func _on_health_component_damage_taken() -> void:
	player_state_transitioned.emit(self, "playerhurt")
