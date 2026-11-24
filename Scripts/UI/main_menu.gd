extends Control

@export var game: PackedScene

@onready var skeleton: Node3D = $Background/skeleton
@onready var settings_panel: SettingsPanel = %SettingsPanel
@onready var main_menu_container: HBoxContainer = %MainMenuContainer

func _ready() -> void:
	var tween := create_tween().set_loops()
	tween.tween_property(skeleton, "rotation:y", TAU, 4.0).as_relative()
	settings_panel.connect("closed", _on_settings_closed)
	print("Save file location for kasper: /home/kasper/.local/share/godot/app_userdata/NumbersGoUp/ ")

func _on_play_button_pressed() -> void:
	get_tree().change_scene_to_packed(game)
	

func _on_settings_button_pressed() -> void:
	settings_panel.open()
	main_menu_container.hide()

func _on_settings_closed() -> void:
	settings_panel.close()
	main_menu_container.show()

func _on_quit_button_pressed() -> void:
	get_tree().quit()
