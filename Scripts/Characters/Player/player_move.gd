extends PlayerState
class_name PlayerMove

var player: Player

func enter():
	player = get_parent().player

func physics_update(_delta: float):
	player.get_input()
	if player.velocity == Vector3.ZERO:
		player_state_transitioned.emit(self, "playeridle")
	if Input.is_action_just_pressed("dash"):
		player_state_transitioned.emit(self, "playerdash")
