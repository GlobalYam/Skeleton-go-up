extends PlayerState
class_name PlayerDeath

var player: Player
var stun: float

func enter():
	player = get_parent().get_parent()
	print("augh")
	player.transform.basis = player.transform.basis.rotated(Vector3.RIGHT, 1.5)

func physics_update(_delta: float):
	if player.is_on_floor():
		player.velocity = Vector3.ZERO
