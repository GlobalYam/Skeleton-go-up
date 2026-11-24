extends Node3D


var interacted: bool = false
@onready var green: CSGBox3D = $Green
@onready var interact_component: InteractComponent = $InteractComponent

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	interacted = false


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

func on_interact():
	var player = get_tree().get_first_node_in_group("player") as Player
	if player != null and not interacted:
		player.health.fill()
		green.queue_free()
		interact_component.queue_free()
		interacted = true
