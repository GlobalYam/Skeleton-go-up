class_name SettingsPanel
extends Control

signal closed

@onready var master_scroll: HScrollBar = %MasterScroll
@onready var sfx_scroll: HScrollBar = %SFXScroll
@onready var music_scroll: HScrollBar = %MusicScroll
## One slider per sound effect group (SettingsManager.GROUP_BUSES), found by name: <Bus>VolumeScroll
@onready var group_scrolls: Dictionary = _find_group_scrolls()
@onready var fullscreen_check: CheckBox = %FullscreenCheck
@onready var vsync_check: CheckBox = %VsyncCheck
@onready var pixel_check: CheckBox = %PixelCheck
@onready var render_scroll: HScrollBar = %RenderScroll
@onready var outline_check: CheckBox = %OutlineCheck
@onready var low_effects_check: CheckBox = %LowEffectsCheck
@onready var reset_button: Button = %ResetButton
@onready var close_button: Button = %CloseButton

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

	# Sliders in this scene default to no focus, which would leave the controller
	# stuck on the first row. Make every interactive control reachable.
	for control in [master_scroll, sfx_scroll, music_scroll, render_scroll,
			fullscreen_check, vsync_check, pixel_check, low_effects_check, reset_button, close_button]:
		control.focus_mode = Control.FOCUS_ALL
	for bus in group_scrolls:
		var scroll: HScrollBar = group_scrolls[bus]
		scroll.focus_mode = Control.FOCUS_ALL
		scroll.value_changed.connect(_on_group_scroll_value_changed.bind(bus))

	_sync_from_manager()
	hide()

func open() -> void:
	if visible:
		return
	_sync_from_manager()
	show()
	if InputManager.using_controller:
		master_scroll.grab_focus.call_deferred()

func close() -> void:
	if not visible:
		return
	SettingsManager.save_settings()
	master_scroll.release_focus()
	hide()
	closed.emit()

func is_open() -> bool:
	return visible

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _focused_slider() == null:
		return
	# HScrollBar does not consume horizontal actions itself, so focus would
	# otherwise leave the slider before _process can adjust it.
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not visible:
		return
	var slider := _focused_slider()
	if slider == null:
		return
	var direction := Input.get_axis("ui_left", "ui_right")
	if absf(direction) <= 0.15:
		return
	var span := slider.max_value - slider.min_value
	var speed := maxf(span * 0.75, slider.step if slider.step > 0.0 else 1.0)
	slider.value = clampf(slider.value + direction * speed * delta,
		slider.min_value, slider.max_value)

func _focused_slider() -> HScrollBar:
	var focus := get_viewport().gui_get_focus_owner()
	for slider in [master_scroll, sfx_scroll, music_scroll, render_scroll] + group_scrolls.values():
		if focus == slider:
			return slider
	return null

func _sync_from_manager() -> void:
	_syncing = true
	master_scroll.value = SettingsManager.master_volume * 100.0
	sfx_scroll.value = SettingsManager.sfx_volume * 100.0
	music_scroll.value = SettingsManager.music_volume * 100.0
	for bus in group_scrolls:
		group_scrolls[bus].value = SettingsManager.get_group_volume(bus) * 100.0
	fullscreen_check.button_pressed = SettingsManager.fullscreen
	vsync_check.button_pressed = SettingsManager.vsync
	pixel_check.button_pressed = SettingsManager.pixel_filter
	render_scroll.value = SettingsManager.render_scale * 100.0
	outline_check.button_pressed = SettingsManager.outlines
	low_effects_check.button_pressed = SettingsManager.low_effects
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


func _on_group_scroll_value_changed(value: float, bus: StringName) -> void:
	if _syncing:
		return
	SettingsManager.set_group_volume(bus, value / 100.0)
	SettingsManager.request_save()

func _find_group_scrolls() -> Dictionary:
	var found := {}
	for bus in SettingsManager.GROUP_BUSES:
		var scroll := find_child(String(bus) + "VolumeScroll", true, false) as HScrollBar
		if scroll != null:
			found[bus] = scroll
	return found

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


func _on_outline_check_toggled(toggled_on: bool) -> void:
	if _syncing:
		return
	SettingsManager.set_outlines(toggled_on)
	SettingsManager.request_save()


func _on_low_effects_check_toggled(toggled_on: bool) -> void:
	if _syncing:
		return
	SettingsManager.set_low_effects(toggled_on)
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
