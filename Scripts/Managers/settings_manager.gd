extends Node

## The outline round characters and props was switched on or off (CharacterOutline follows it)
signal outlines_changed(enabled: bool)
#TODO: Temporary formatting, settings have not been made

const SETTINGS_PATH := "user://settings.cfg"

const AUDIO_SECTION := "audio"
const GRAPHICS_SECTION := "graphics"

const MASTER_VOLUME_KEY := "master_volume"
const SFX_VOLUME_KEY := "sfx_volume"
const MUSIC_VOLUME_KEY := "music_volume"
const FULLSCREEN_KEY := "fullscreen"
const VSYNC_KEY := "vsync"
const PIXEL_FILTER_KEY := "pixel_filter"
const RENDER_SCALE_KEY := "render_scale"
const OUTLINES_KEY := "outlines"
const LOW_EFFECTS_KEY := "low_effects"

const DEFAULT_MASTER_VOLUME := 0.8
const DEFAULT_MUSIC_VOLUME := 0.8
const DEFAULT_SFX_VOLUME := 0.8
const DEFAULT_FULLSCREEN := true
const DEFAULT_VSYNC := true
const DEFAULT_PIXEL_FILTER := true
const DEFAULT_RENDER_SCALE := 1.0
const DEFAULT_OUTLINES := true
const DEFAULT_LOW_EFFECTS := false

## Caps on live effects, High (default) and Low. See docs/effects.md
const MAX_EMITTERS_HIGH := 200
const MAX_EMITTERS_LOW := 60
const MAX_TEXTS_HIGH := 64
const MAX_TEXTS_LOW := 24
## Low effects: the share of each particle effect's particles that is made
const LOW_PARTICLE_RATIO := 0.5

const MIN_RENDER_SCALE := 0.25
const MAX_RENDER_SCALE := 1.0

const BUS_MASTER := &"Master"
const BUS_MUSIC := &"Music"
const BUS_SFX := &"SFX"
## Sound effect groups, each a bus sending to SFX with its own slider (see docs/audio.md). Saved
## as <bus name in lower case>_volume in the audio section
const GROUP_BUSES: Array[StringName] = [&"Player", &"Enemies", &"UI", &"Ambient"]
const DEFAULT_GROUP_VOLUME := 1.0

const SAVE_DELAY := 0.25

var config := ConfigFile.new()

var master_volume: float = DEFAULT_MASTER_VOLUME
var music_volume: float = DEFAULT_MUSIC_VOLUME
var sfx_volume: float = DEFAULT_SFX_VOLUME
## Per GROUP_BUSES bus: its volume, 0 to 1
var group_volumes: Dictionary = {}
var fullscreen: bool = DEFAULT_FULLSCREEN
var vsync: bool = DEFAULT_VSYNC
var pixel_filter: bool = DEFAULT_PIXEL_FILTER
var render_scale: float = DEFAULT_RENDER_SCALE
var outlines: bool = DEFAULT_OUTLINES
## Reduced effects for low-end PCs: fewer live particle effects and floating texts, thinner particles
var low_effects: bool = DEFAULT_LOW_EFFECTS

var _save_timer: Timer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.wait_time = SAVE_DELAY
	_save_timer.timeout.connect(_on_save_timer_timeout)
	add_child(_save_timer)
	
	load_settings()

func request_save() -> void:
	if _save_timer != null:
		_save_timer.start()

func load_settings() -> void:
	var err = config.load(SETTINGS_PATH)
	if err != OK:
		_set_defaults()
		save_settings()
		apply_all()
		return
		
	master_volume = _read_volume(AUDIO_SECTION, MASTER_VOLUME_KEY, DEFAULT_MASTER_VOLUME)
	music_volume = _read_volume(AUDIO_SECTION, MUSIC_VOLUME_KEY, DEFAULT_MUSIC_VOLUME)
	sfx_volume = _read_volume(AUDIO_SECTION, SFX_VOLUME_KEY, DEFAULT_SFX_VOLUME)
	for bus in GROUP_BUSES:
		group_volumes[bus] = _read_volume(AUDIO_SECTION, _group_key(bus), DEFAULT_GROUP_VOLUME)
	fullscreen = bool(config.get_value(GRAPHICS_SECTION, FULLSCREEN_KEY, DEFAULT_FULLSCREEN))
	vsync = bool(config.get_value(GRAPHICS_SECTION, VSYNC_KEY, DEFAULT_VSYNC))
	pixel_filter = bool(config.get_value(GRAPHICS_SECTION, PIXEL_FILTER_KEY, DEFAULT_PIXEL_FILTER))
	render_scale = clampf(float(config.get_value(GRAPHICS_SECTION, RENDER_SCALE_KEY, DEFAULT_RENDER_SCALE)), MIN_RENDER_SCALE, MAX_RENDER_SCALE)
	outlines = bool(config.get_value(GRAPHICS_SECTION, OUTLINES_KEY, DEFAULT_OUTLINES))
	low_effects = bool(config.get_value(GRAPHICS_SECTION, LOW_EFFECTS_KEY, DEFAULT_LOW_EFFECTS))
	apply_all()

func save_settings() -> Error:
	if _save_timer != null:
		_save_timer.stop()
	config.set_value(AUDIO_SECTION, MASTER_VOLUME_KEY, master_volume)
	config.set_value(AUDIO_SECTION, MUSIC_VOLUME_KEY, music_volume)
	config.set_value(AUDIO_SECTION, SFX_VOLUME_KEY, sfx_volume)
	for bus in GROUP_BUSES:
		config.set_value(AUDIO_SECTION, _group_key(bus), get_group_volume(bus))
	config.set_value(GRAPHICS_SECTION, FULLSCREEN_KEY, fullscreen)
	config.set_value(GRAPHICS_SECTION, VSYNC_KEY, vsync)
	config.set_value(GRAPHICS_SECTION, PIXEL_FILTER_KEY, pixel_filter)
	config.set_value(GRAPHICS_SECTION, RENDER_SCALE_KEY, render_scale)
	config.set_value(GRAPHICS_SECTION, OUTLINES_KEY, outlines)
	config.set_value(GRAPHICS_SECTION, LOW_EFFECTS_KEY, low_effects)
	var err := config.save(SETTINGS_PATH)
	if err != OK:
		push_warning("SettingsManager: could not save %s (error %d)" % [SETTINGS_PATH, err])
	return err

func apply_all() -> void:
	_apply_bus_volume(BUS_MASTER, master_volume)
	_apply_bus_volume(BUS_MUSIC, music_volume)
	_apply_bus_volume(BUS_SFX, sfx_volume)
	for bus in GROUP_BUSES:
		_apply_bus_volume(bus, get_group_volume(bus))
	_apply_fullscreen()
	_apply_vsync()
	_apply_pixel_filter()
	_apply_render_scale()
	outlines_changed.emit(outlines)

func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	_apply_bus_volume(BUS_MASTER, master_volume)

func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_apply_bus_volume(BUS_MUSIC, music_volume)

func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	_apply_bus_volume(BUS_SFX, sfx_volume)

## One of GROUP_BUSES
func set_group_volume(bus: StringName, value: float) -> void:
	group_volumes[bus] = clampf(value, 0.0, 1.0)
	_apply_bus_volume(bus, group_volumes[bus])

func get_group_volume(bus: StringName) -> float:
	return float(group_volumes.get(bus, DEFAULT_GROUP_VOLUME))

func set_fullscreen(value: bool) -> void:
	fullscreen = value
	_apply_fullscreen()

func set_vsync(value: bool) -> void:
	vsync = value
	_apply_vsync()

func set_pixel_filter(value: bool) -> void:
	pixel_filter = value
	_apply_pixel_filter()

func set_render_scale(value: float) -> void:
	render_scale = clampf(value, MIN_RENDER_SCALE, MAX_RENDER_SCALE)
	_apply_render_scale()

func set_outlines(value: bool) -> void:
	outlines = value
	outlines_changed.emit(outlines)

func set_low_effects(value: bool) -> void:
	low_effects = value

## The most particle effects alive at once (ParticleEmitter.spawn skips new ones past it)
func max_emitters() -> int:
	return MAX_EMITTERS_LOW if low_effects else MAX_EMITTERS_HIGH

## The most floating texts on screen at once
func max_texts() -> int:
	return MAX_TEXTS_LOW if low_effects else MAX_TEXTS_HIGH

func reset_to_defaults() -> void:
	_set_defaults()
	apply_all()

func _set_defaults():
	master_volume = DEFAULT_MASTER_VOLUME
	music_volume = DEFAULT_MUSIC_VOLUME
	sfx_volume = DEFAULT_SFX_VOLUME
	for bus in GROUP_BUSES:
		group_volumes[bus] = DEFAULT_GROUP_VOLUME
	fullscreen = DEFAULT_FULLSCREEN
	vsync = DEFAULT_VSYNC
	pixel_filter = DEFAULT_PIXEL_FILTER
	render_scale = DEFAULT_RENDER_SCALE
	outlines = DEFAULT_OUTLINES
	low_effects = DEFAULT_LOW_EFFECTS

func _group_key(bus: StringName) -> String:
	return String(bus).to_lower() + "_volume"

func _read_volume(section: String, key: String, fallback: float) -> float:
	return clampf(float(config.get_value(section, key, fallback)), 0.0, 1.0)


func _apply_bus_volume(bus_name: StringName, linear: float) -> void:
	var bus_index := AudioServer.get_bus_index(bus_name)
	if bus_index < 0:
		push_warning("SettingsManager: audio bus %s does not exist." % str(bus_name))
		return

	var clamped := clampf(linear, 0.0, 1.0)
	AudioServer.set_bus_mute(bus_index, clamped <= 0.0)
	AudioServer.set_bus_volume_db(bus_index, linear_to_db(maxf(clamped, 0.001)))


func _apply_fullscreen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN \
		if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)


func _apply_vsync() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)

func _apply_pixel_filter() -> void:
	var viewport := get_viewport()
	if viewport == null:
		return
	# Leaved stump for later implementation if there is a proper pixelation filter made

func _apply_render_scale() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var viewport := get_viewport()
	if viewport == null:
		return
	viewport.scaling_3d_scale = clampf(
		render_scale, MIN_RENDER_SCALE, MAX_RENDER_SCALE)


func _on_save_timer_timeout() -> void:
	save_settings()
