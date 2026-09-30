extends PlayerState
class_name PlayerDash

@onready var player: Player = $"../.."
@onready var skeleton: Node3D = $"../../skeleton"

@export var dash_speed: float = 30
@export var dash_time: float = 2

var normal_speed: float
var dash_timer: float
var stats: PlayerStats

func enter():
	stats = player.player_stats
	if player and stats:
		normal_speed = stats.total_move_speed
		stats.total_move_speed = dash_speed
		dash_timer = 0
		player.get_input()

func physics_update(_delta: float):
	#if dash_time == 1.0:
		#player.get_input()
	dash_timer += 10 * _delta
	skeleton.rotate_object_local(Vector3.UP, 20*_delta)
	stats = player.player_stats
	if player and stats:
		if dash_timer >= dash_time:
			stats.total_move_speed = normal_speed
			player.get_input()
			if player.velocity == Vector3.ZERO:
				player_state_transitioned.emit(self, "playeridle")
			else:
				player_state_transitioned.emit(self, "playermove")
