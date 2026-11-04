class_name PauseMenu
extends Control

## Loaded by path instead of being an @exported PackedScene on purpose.
## A static reference would create a dependency cycle:
## pause_menu -> main_menu -> game_manager -> player -> game_ui -> pause_menu
## Godot cannot resolve cyclic resource dependencies and fails with "Parse Error: Busy".
const MAIN_MENU_SCENE := "res://Scenes/UI/main_menu.tscn"

@onready var quit_warning: Panel = %QuitWarning
@onready var button_container: VBoxContainer = %ButtonContainer
var hud: HUD

func _ready() -> void:
	hide()
	quit_warning.hide()
	button_container.show()
	hud = get_parent().get_node_or_null("HUD")
	get_tree().paused = false

func toggle_pause():
	visible = !visible
	get_tree().paused = !get_tree().paused

func _on_resume_button_pressed() -> void:
	toggle_pause()
	hud.toggle_hud()

func _on_settings_button_pressed() -> void:
	DebugUI.print("No Settings Yet")


func _on_quit_button_pressed() -> void:
	#if RunManager.is_run_active:
		#quit_warning.show()
		#button_container.hide()
		#return
	SaveManager.save_game(1)
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _on_warning_return_button_pressed() -> void:
	button_container.show()
	quit_warning.hide()


func _on_warning_quit_button_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
