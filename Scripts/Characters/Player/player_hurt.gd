extends PlayerState
class_name PlayerHurt

var player: Player
var stun: float

## TODO: i-frames on exit

func enter():
	player = get_parent().get_parent()
	player.velocity = Vector3.ZERO
	#stun = 0.12
	print("player hp: " + str(player.stats.current_health))
	player.set_collision_layer_value(2, false)

func physics_update(_delta: float):
	if player.stats.current_health <= 0:
		player_state_transitioned.emit(self, "playerdeath")
	if stun >= 0:
		stun -= _delta
	else:
		player_state_transitioned.emit(self, "playeridle")
