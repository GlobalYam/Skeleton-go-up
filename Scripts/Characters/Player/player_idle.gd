extends PlayerState
class_name PlayerIdle

var player: Player

func enter():
	player = get_parent().player
	player.velocity = Vector3.ZERO

func physics_update(_delta: float):
	player.get_input()
	if player.velocity != Vector3.ZERO:
		player_state_transitioned.emit(self, "playermove")
