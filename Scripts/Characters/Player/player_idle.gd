extends PlayerState
class_name PlayerIdle

@onready var player: CharacterBody3D = $"../.."

func enter():
	print("idle")
	player.velocity = Vector3.ZERO

func physics_update(_delta: float):
	player.get_input()
	if player.velocity != Vector3.ZERO:
		player_state_transitioned.emit(self, "playermove")
