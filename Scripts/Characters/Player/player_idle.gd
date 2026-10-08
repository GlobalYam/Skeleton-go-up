extends PlayerState
class_name PlayerIdle

var player: Player

func enter():
	player = get_parent().player
	player.velocity = Vector3.ZERO

func physics_update(_delta: float):
	player.get_input()
	if Input.is_action_just_pressed("attack"):
		player.attack()
	if player.velocity != Vector3.ZERO:
		player_state_transitioned.emit(self, "playermove")


func _on_health_component_damage_taken() -> void:
	player_state_transitioned.emit(self, "playerhurt")
