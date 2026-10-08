extends PlayerState
class_name PlayerDash

@onready var skeleton: Node3D = $"../../skeleton"

@export var dash_bonus: float = 20
@export var dash_time: float = 2

var dash_timer: float
var stats: PlayerStats
var player: Player

func enter():
	player = get_parent().player
	stats = player.player_stats
	if player and stats:
		stats.bonus_move_speed += dash_bonus
		dash_timer = 0
		player.get_input()

func physics_update(_delta: float):
	dash_timer += 10 * _delta
	skeleton.rotate_object_local(Vector3.UP, 20*_delta)
	stats = player.player_stats
	if player and stats:
		if dash_timer >= dash_time:
			stats.bonus_move_speed -= dash_bonus
			player.get_input()
			if player.velocity == Vector3.ZERO:
				player_state_transitioned.emit(self, "playeridle")
			else:
				player_state_transitioned.emit(self, "playermove")


func _on_health_component_damage_taken() -> void:
	player_state_transitioned.emit(self, "playerhurt")
