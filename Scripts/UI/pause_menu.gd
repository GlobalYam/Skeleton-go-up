class_name PauseMenu
extends Control

## Loaded by path instead of being an @exported PackedScene on purpose.
## A static reference would create a dependency cycle:
## pause_menu -> main_menu -> game_manager -> player -> game_ui -> pause_menu
## Godot cannot resolve cyclic resource dependencies and fails with "Parse Error: Busy".
const MAIN_MENU_SCENE := "res://Scenes/UI/main_menu.tscn"

## The Resume button. GameUI closes the menu, so pause and HUD stay in one place (GameUI._apply)
signal resume_requested

@onready var settings_panel: SettingsPanel = %SettingsPanel
@onready var pause_menu_container: MarginContainer = %PauseMenuContainer
@onready var quit_warning: Panel = %QuitWarning
@onready var button_container: VBoxContainer = %ButtonContainer
@onready var resume_button: Button = $PauseMenuContainer/HBoxContainer/VBoxContainer/ButtonContainer/ResumeButton
@onready var settings_button: Button = $PauseMenuContainer/HBoxContainer/VBoxContainer/ButtonContainer/SettingsButton
@onready var quit_button: Button = $PauseMenuContainer/HBoxContainer/VBoxContainer/ButtonContainer/QuitButton
## Only shown during a run
@onready var abandon_button: Button = $PauseMenuContainer/HBoxContainer/VBoxContainer/ButtonContainer/AbandonButton
func _ready() -> void:
	hide()
	settings_panel.connect("closed", _on_settings_closed)
	quit_warning.hide()
	settings_panel.hide()
	button_container.show()
	InputManager.device_changed.connect(_on_device_changed)
	# Do not cancel the game-start loading screen's pause. It unpauses when it is done.
	if not LoadingScreen.is_loading():
		get_tree().paused = false

## Shows the menu. Only GameUI calls this; it also sets the tree's pause and the HUD
func open() -> void:
	if visible:
		return
	abandon_button.visible = RunManager.is_run_active
	show()
	# Deferred: the controller press that opened the menu is processed by
	# InputManager in the same event, so the device is known next frame.
	_focus_resume_if_controller.call_deferred()

## Hides the menu with its settings and quit warning. Only GameUI calls this
func close() -> void:
	if not visible:
		return
	settings_panel.close()
	_hide_quit_warning()
	hide()
	if is_inside_tree():
		get_viewport().gui_release_focus()

## Esc / B / Start inside the menu: closes the open sub-screen (settings or the quit warning) and
## returns true. False when the menu itself is the top screen, so GameUI closes the menu
func back() -> bool:
	if settings_panel.is_open():
		settings_panel.close()
		return true
	if quit_warning.visible:
		_on_warning_return_button_pressed()
		return true
	return false

func _focus_resume_if_controller() -> void:
	if visible and InputManager.using_controller and not settings_panel.is_open() \
			and get_viewport().gui_get_focus_owner() == null:
		resume_button.grab_focus()

func _on_device_changed(_device: int) -> void:
	if visible and InputManager.using_controller and not settings_panel.is_open() \
			and get_viewport().gui_get_focus_owner() == null:
		resume_button.grab_focus.call_deferred()

func _on_resume_button_pressed() -> void:
	resume_requested.emit()

func _on_settings_button_pressed() -> void:
	settings_panel.open()
	pause_menu_container.hide()

func _on_settings_closed() -> void:
	settings_panel.close()
	pause_menu_container.show()
	if InputManager.using_controller:
		settings_button.grab_focus.call_deferred()

## Ends the run as dying does: coins in the room are kept, the run's items are lost, and the player
## falls into the hub (RunManager.end_run(), which saves). A boss killed this run still gives the hub chest
func _on_abandon_button_pressed() -> void:
	if not RunManager.is_run_active:
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	if player != null:
		Coin.collect_all(player)
		player.inventory_manager.clear_run_items()
	get_tree().paused = false
	RunManager.end_run()

func _on_quit_button_pressed() -> void:
	# Workaround (2026-12-02): the game is not saved during a run, so Quit warns first. The old check
	# below is kept as it was
	if RunManager.is_run_active:
		_show_quit_warning()
		return
	#if RunManager.is_run_active:
		#quit_warning.show()
		#button_container.hide()
		#return
	SaveManager.save_game(1)
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
	AudioManager.stop_all_audio()


func _on_warning_return_button_pressed() -> void:
	button_container.show()
	quit_warning.hide()
	_hide_quit_warning()


func _on_warning_quit_button_pressed() -> void:
	# Ends the run without saving
	RunManager.abandon_run()
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
	AudioManager.stop_all_audio()


## The warning is a child of QuitButton inside ButtonContainer, so it cannot hide the buttons (that hid the
## warning too). Instead their own drawing is hidden and they are disabled, and the warning goes where they were
func _show_quit_warning() -> void:
	for button: Button in [resume_button, settings_button, abandon_button, quit_button]:
		button.self_modulate.a = 0.0
		button.disabled = true
	quit_warning.show()
	quit_warning.global_position = button_container.global_position + (button_container.size - quit_warning.size) / 2.0
	if InputManager.using_controller:
		var go_back := quit_warning.find_child("WarningReturnButton") as Button
		if go_back != null:
			go_back.grab_focus.call_deferred()

func _hide_quit_warning() -> void:
	for button: Button in [resume_button, settings_button, abandon_button, quit_button]:
		button.self_modulate.a = 1.0
		button.disabled = false
	quit_warning.hide()
