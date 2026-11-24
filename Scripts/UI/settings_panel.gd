class_name SettingsPanel
extends Control

signal closed

@onready var master_scroll: HScrollBar = %MasterScroll
@onready var sfx_scroll: HScrollBar = %SFXScroll
@onready var music_scroll: HScrollBar = %MusicScroll
@onready var fullscreen_check: CheckBox = %FullscreenCheck
@onready var vsync_check: CheckBox = %VsyncCheck
@onready var pixel_check: CheckBox = %PixelCheck
@onready var render_scroll: HScrollBar = %RenderScroll
@onready var reset_button: Button = %ResetButton

var _syncing := false

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	# The scene connects value_changed in the .tscn, so changing min/max here
	# would otherwise feed a raw 25-100 value into set_render_scale() before
	# _sync_from_manager() can load the saved value.
	_syncing = true
	render_scroll.min_value = SettingsManager.MIN_RENDER_SCALE * 100
	render_scroll.max_value = SettingsManager.MAX_RENDER_SCALE * 100
	_syncing = false

	_sync_from_manager()
	hide()

func open() -> void:
	if visible:
		return
	_sync_from_manager()
	show()
	master_scroll.grab_focus()

func close() -> void:
	if not visible:
		return
	SettingsManager.save_settings()
	master_scroll.release_focus()
	hide()
	closed.emit()

func is_open() -> bool:
	return visible

func _sync_from_manager() -> void:
	_syncing = true
	master_scroll.value = SettingsManager.master_volume * 100.0
	sfx_scroll.value = SettingsManager.sfx_volume * 100.0
	music_scroll.value = SettingsManager.music_volume * 100.0
	fullscreen_check.button_pressed = SettingsManager.fullscreen
	vsync_check.button_pressed = SettingsManager.vsync
	pixel_check.button_pressed = SettingsManager.pixel_filter
	render_scroll.value = SettingsManager.render_scale * 100.0
	_syncing = false

func _on_master_scroll_value_changed(value: float) -> void:
	if _syncing:
		return
	SettingsManager.set_master_volume(value / 100.0)
	SettingsManager.request_save()

func _on_sfx_scroll_value_changed(value: float) -> void:
	if _syncing:
		return
	SettingsManager.set_sfx_volume(value / 100.0)
	SettingsManager.request_save()


func _on_music_scroll_value_changed(value: float) -> void:
	if _syncing:
		return
	SettingsManager.set_music_volume(value / 100.0)
	SettingsManager.request_save()


func _on_fullscreen_check_toggled(toggled_on: bool) -> void:
	if _syncing:
		return
	SettingsManager.set_fullscreen(toggled_on)
	SettingsManager.request_save()


func _on_vsync_check_toggled(toggled_on: bool) -> void:
	if _syncing:
		return
	SettingsManager.set_vsync(toggled_on)
	SettingsManager.request_save()


func _on_pixel_check_toggled(toggled_on: bool) -> void:
	if _syncing:
		return
	SettingsManager.set_pixel_filter(toggled_on)
	SettingsManager.request_save()


func _on_render_scroll_value_changed(value: float) -> void:
	if _syncing:
		return
	SettingsManager.set_render_scale(value / 100.0)
	SettingsManager.request_save()


func _on_reset_button_pressed() -> void:
	SettingsManager.reset_to_defaults()
	_sync_from_manager()
	SettingsManager.save_settings()

func _on_close_button_pressed() -> void:
	closed.emit()

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()
