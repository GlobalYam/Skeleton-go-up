extends Node3D


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	AudioManager.get_managed_player("hub_song").play()
