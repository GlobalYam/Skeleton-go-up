extends PlayerState
class_name PlayerMove

@onready var player: CharacterBody3D = $"../.."

func enter():
	print("move")

func physics_update(_delta: float):
	player.get_input()
	if player.velocity == Vector3.ZERO:
		player_state_transitioned.emit(self, "playeridle")
	if Input.is_action_just_pressed("dash"):
		player_state_transitioned.emit(self, "playerdash")
