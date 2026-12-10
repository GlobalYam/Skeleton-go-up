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
@onready var warning_return_button: Button = %WarningReturnButton
@onready var warning_quit_button: Button = %WarningQuitButton
func _ready() -> void:
	hide()
	settings_panel.connect("closed", _on_settings_closed)
	quit_warning.hide()
	settings_panel.hide()
	button_container.show()
	_configure_warning_focus()
	InputManager.device_changed.connect(_on_device_changed)
	# Do not cancel the game-start loading screen's pause. It unpauses when it is done.
	if not LoadingScreen.is_loading():
		get_tree().paused = false

## The hidden pause buttons are still spaced around the warning, so automatic focus search can
## pick one and drop the focus. Give every direction an explicit target inside the warning.
func _configure_warning_focus() -> void:
	var to_quit := warning_return_button.get_path_to(warning_quit_button)
	var to_return := warning_quit_button.get_path_to(warning_return_button)
	var self_path := NodePath(".")
	warning_return_button.focus_neighbor_left = self_path
	warning_return_button.focus_neighbor_top = self_path
	warning_return_button.focus_neighbor_right = to_quit
	warning_return_button.focus_neighbor_bottom = to_quit
	warning_quit_button.focus_neighbor_right = self_path
	warning_quit_button.focus_neighbor_bottom = self_path
	warning_quit_button.focus_neighbor_left = to_return
	warning_quit_button.focus_neighbor_top = to_return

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
	if not visible or settings_panel.is_open() or not InputManager.using_controller:
		return
	# A warning replaces the normal buttons, so focus must move into it even when the
	# warning was opened with the mouse and the controller was picked up afterwards
	if quit_warning.visible:
		_focus_quit_warning.call_deferred()
	elif get_viewport().gui_get_focus_owner() == null:
		resume_button.grab_focus.call_deferred()

## Puts controller focus on the warning's safe first button. Also runs when the warning opens
## without a controller in hand, so switching to one later still works.
func _focus_quit_warning() -> void:
	if not visible or not quit_warning.visible:
		return
	if warning_return_button.disabled:
		warning_quit_button.grab_focus()
	else:
		warning_return_button.grab_focus()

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
	if InputManager.using_controller:
		quit_button.grab_focus.call_deferred()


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
		button.focus_mode = Control.FOCUS_NONE
	quit_warning.show()
	quit_warning.global_position = button_container.global_position + (button_container.size - quit_warning.size) / 2.0
	_focus_quit_warning.call_deferred()

func _hide_quit_warning() -> void:
	for button: Button in [resume_button, settings_button, abandon_button, quit_button]:
		button.self_modulate.a = 1.0
		button.disabled = false
		button.focus_mode = Control.FOCUS_ALL
	quit_warning.hide()
