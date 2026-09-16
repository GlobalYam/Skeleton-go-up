extends PlayerState
class_name PlayerDash

@onready var player: CharacterBody3D = $"../.."

@export var dash_speed: float = 8000

var dash_time: float
var normal_speed: float

func enter():
	print("dash")
	dash_time = 1.0
	normal_speed = player.speed
	player.speed = dash_speed

func physics_update(_delta: float):
	if dash_time == 1.0:
		player.get_input()
	dash_time -= 10 * _delta
	if dash_time <= 0:
		player.speed = normal_speed
		player.get_input()
		if player.velocity == Vector3.ZERO:
			player_state_transitioned.emit(self, "playeridle")
		else:
			player_state_transitioned.emit(self, "playermove")
