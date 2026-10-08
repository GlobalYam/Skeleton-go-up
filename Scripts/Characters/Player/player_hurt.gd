extends PlayerState
class_name PlayerHurt

var player: Player
var stun: float

func enter():
	player = get_parent().get_parent()
	player.velocity = Vector3.ZERO
	stun = 1
	print("ugh")

func physics_update(_delta: float):
	if player.player_stats.current_health <= 0:
		player_state_transitioned.emit(self, "playerdeath")
	if stun >= 0:
		stun -= _delta
	else:
		player_state_transitioned.emit(self, "playeridle")
