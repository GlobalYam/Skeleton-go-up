extends Area3D
class_name Coin


@onready var animation_player = $AnimationPlayer

@export var speed: float = 20.0
@export var steer: float = 5.0

var player = Player

var idle_time: float = 1.0

var direction := Vector3.ZERO


func _ready():
	player = get_tree().get_first_node_in_group("player")
	animation_player.animation_finished.connect(_on_animation_finished)
	animation_player.play("rotate_coin")
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if idle_time > 0 and direction == Vector3.ZERO:
		idle_time -= delta
	elif idle_time <= 0:
		fly_to_player(delta)


func fly_to_player(delta):
	if player == null:
		player = get_tree().get_first_node_in_group("player")
	direction = Vector3.ZERO
	direction = player.global_position
	global_position += (direction - global_position).normalized() * speed * delta

func _on_animation_finished(anime):
	animation_player.play(anime)

func _on_body_entered(body):
	if body.is_in_group("player"):
		player.add_cash(1)
		self.queue_free()
