class_name PauseMenu
extends Control

## Loaded by path instead of being an @exported PackedScene on purpose.
## A static reference would create a dependency cycle:
## pause_menu -> main_menu -> game_manager -> player -> game_ui -> pause_menu
## Godot cannot resolve cyclic resource dependencies and fails with "Parse Error: Busy".
const MAIN_MENU_SCENE := "res://Scenes/UI/main_menu.tscn"

@onready var pause_menu: Control = $"."

func _ready() -> void:
	pause_menu.hide()
	get_tree().paused = false

func resume() -> void:
	pause_menu.hide()
	get_tree().paused = false

func pause() -> void:
	pause_menu.show()
	get_tree().paused = true

func show_warning() -> void:
	pass
func _on_play_button_pressed() -> void:
	resume()

func _on_settings_button_pressed() -> void:
	DebugUI.print("No Settings Yet")


func _on_quit_button_pressed() -> void:
	if RunManager.is_run_active:
		show_warning()
	SaveManager.save_game(1)
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
