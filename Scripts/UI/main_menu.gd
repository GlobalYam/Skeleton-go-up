extends Control

@export var game: PackedScene
## Played while the menu is open, on the Music bus so the settings' Music and Master sliders change it
@export var menu_song: AudioStream = preload("res://Assets/Audio/Music/hubsong.wav")
## The hub's own volume for the same song
@export var menu_song_volume_db := -10.0
@export var menu_song_fade_in := 1.0
## Seconds the song fades out after Play is pressed
@export var menu_song_fade_out := 0.4

var _song: AudioStreamPlayer

@onready var skeleton: Node3D = $Background/skeleton
@onready var settings_panel: SettingsPanel = %SettingsPanel
@onready var main_menu_container: HBoxContainer = %MainMenuContainer
@onready var play_button: Button = $MainMenuContainer/VBoxContainer/PlayButton
@onready var settings_button: Button = $MainMenuContainer/VBoxContainer/SettingsButton

## Set while the loading screen owns the transition, so a second Play press does nothing
var _starting := false

func _ready() -> void:
	var tween := create_tween().set_loops()
	tween.tween_property(skeleton, "rotation:y", TAU, 4.0).as_relative()
	settings_panel.connect("closed", _on_settings_closed)
	_start_song()
	InputManager.device_changed.connect(_on_device_changed)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	# Focus the first button when a pad is present, so the very first A press
	# already activates Play instead of being swallowed before detection runs.
	if InputManager.using_controller or not Input.get_connected_joypads().is_empty():
		play_button.grab_focus.call_deferred()
	print("Save file location for kasper: /home/kasper/.local/share/godot/app_userdata/NumbersGoUp/ ")

func _input(event: InputEvent) -> void:
	InputManager.observe_event(event)
	if InputManager.using_controller and main_menu_container.visible \
			and not settings_panel.is_open() \
			and get_viewport().gui_get_focus_owner() == null:
		play_button.grab_focus()
	if settings_panel.is_open() and event.is_action_pressed("ui_cancel"):
		settings_panel.close()
		get_viewport().set_input_as_handled()

func _on_device_changed(_device: int) -> void:
	if not InputManager.using_controller:
		return
	if settings_panel.is_open():
		return
	if main_menu_container.visible and get_viewport().gui_get_focus_owner() == null:
		play_button.grab_focus.call_deferred()

func _on_joy_connection_changed(_device: int, connected: bool) -> void:
	if connected and main_menu_container.visible and not settings_panel.is_open():
		play_button.grab_focus.call_deferred()

func _on_play_button_pressed() -> void:
	if _starting:
		return
	_starting = true
	play_button.disabled = true
	_fade_out_song()
	# Kept visible: the loading screen fades to black over it
	set_process_input(false)
	var started: bool = await LoadingScreen.load_game(game)
	if not is_instance_valid(self):
		return
	if not started:
		_starting = false
		play_button.disabled = false
		main_menu_container.show()
		set_process_input(true)

func _start_song() -> void:
	if menu_song == null:
		return
	_song = AudioStreamPlayer.new()
	_song.stream = menu_song
	_song.bus = &"Music"
	# The loading screen pauses the tree while the song fades out
	_song.process_mode = Node.PROCESS_MODE_ALWAYS
	_song.volume_db = -80.0
	add_child(_song)
	_song.play()
	create_tween().tween_property(_song, "volume_db", menu_song_volume_db, menu_song_fade_in) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _fade_out_song() -> void:
	if _song == null:
		return
	var fade := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade.tween_property(_song, "volume_db", -80.0, menu_song_fade_out) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	fade.tween_callback(_song.stop)

func _on_settings_button_pressed() -> void:
	settings_panel.open()
	main_menu_container.hide()

func _on_settings_closed() -> void:
	settings_panel.close()
	main_menu_container.show()
	if InputManager.using_controller:
		settings_button.grab_focus.call_deferred()

func _on_quit_button_pressed() -> void:
	get_tree().quit()
