extends Control

@export var game: PackedScene
@onready var skeleton: Node3D = $Background/skeleton

func _ready() -> void:
	var tween := create_tween().set_loops()
	tween.tween_property(skeleton, "rotation:y", TAU, 4.0).as_relative()
	print("Save file location for kasper: /home/kasper/.local/share/godot/app_userdata/NumbersGoUp/ ")

func _on_play_button_pressed() -> void:
	get_tree().change_scene_to_packed(game)
	

func _on_settings_button_pressed() -> void:
	#TODO: Make settings
	DebugUI.print("No Settings Yet")

func _on_quit_button_pressed() -> void:
	get_tree().quit()
