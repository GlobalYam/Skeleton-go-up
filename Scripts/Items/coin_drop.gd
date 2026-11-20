extends CharacterBody3D
class_name Coin

var player = Player

var speed = 20
var idle_time: float = 1.0


func _ready():
	player = get_tree().get_first_node_in_group("player")


func _physics_process(delta: float) -> void:
	move_and_slide()
	if idle_time > 0 and velocity == Vector3.ZERO:
		idle_time -= delta
	elif idle_time <= 0:
		fly_to_player()


func fly_to_player():
	if player == null:
		player = get_tree().get_first_node_in_group("player")
	velocity = Vector3.ZERO
	var player_pos = player.global_position
	look_at(Vector3(player_pos.x, global_position.y, player_pos.z))
	velocity = (player_pos - global_position).normalized() * speed
