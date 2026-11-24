extends Node
#TODO: Temporary formatting, settings have not been made

const SETTINGS_PATH := "user://settings.cfg"

const AUDIO_SECTION := "audio"
const GRAPHICS_SECTION := "graphics"

const MASTER_VOLUME_KEY := "master_volume"
const MUSIC_VOLUME_KEY := "music_volume"
const SFX_VOLUME_KEY := "sfx_volume"
const FULLSCREEN_KEY := "fullscreen"
const VSYNC_KEY := "vsync"

const DEFAULT_MASTER_VOLUME := 0.8
const DEFAULT_MUSIC_VOLUME := 0.8
const DEFAULT_SFX_VOLUME := 0.8
const DEFAULT_FULLSCREEN := true
const DEFAULT_VSYNC := true

const BUS_MASTER := &"Master"
const BUS_MUSIC := &"Music"
const BUS_SFX := &"SFX"

var config := ConfigFile.new()

var master_volume: float = DEFAULT_MASTER_VOLUME
var music_volume: float = DEFAULT_MUSIC_VOLUME
var sfx_volume: float = DEFAULT_SFX_VOLUME
var fullscreen: bool = DEFAULT_FULLSCREEN
var vsync: bool = DEFAULT_VSYNC

func _ready() -> void:
	load_settings()

func load_settings() -> void:
	var err = config.load(SETTINGS_PATH)
	if err != OK:
		# Set defaults if file doesn't exist
		_set_defaults()
		save_settings()
		apply_all()
		return
		
	master_volume = _read_volume(AUDIO_SECTION, MASTER_VOLUME_KEY, DEFAULT_MASTER_VOLUME)
	music_volume = _read_volume(AUDIO_SECTION, MUSIC_VOLUME_KEY, DEFAULT_MUSIC_VOLUME)
	sfx_volume = _read_volume(AUDIO_SECTION, SFX_VOLUME_KEY, DEFAULT_SFX_VOLUME)
	fullscreen = bool(config.get_value(GRAPHICS_SECTION, FULLSCREEN_KEY, DEFAULT_FULLSCREEN))
	vsync = bool(config.get_value(GRAPHICS_SECTION, VSYNC_KEY, DEFAULT_VSYNC))
	apply_all()

func save_settings() -> Error:
	config.set_value(AUDIO_SECTION, MASTER_VOLUME_KEY, master_volume)
	config.set_value(AUDIO_SECTION, MUSIC_VOLUME_KEY, music_volume)
	config.set_value(AUDIO_SECTION, SFX_VOLUME_KEY, sfx_volume)
	config.set_value(GRAPHICS_SECTION, FULLSCREEN_KEY, fullscreen)
	config.set_value(GRAPHICS_SECTION, VSYNC_KEY, vsync)
	var err := config.save(SETTINGS_PATH)
	if err != OK:
		push_warning("SettingsManager: could not save %s (error %d)" % [SETTINGS_PATH, err])
	return err

func apply_all() -> void:
	_apply_bus_volume(BUS_MASTER, master_volume)
	_apply_bus_volume(BUS_MUSIC, music_volume)
	_apply_bus_volume(BUS_SFX, sfx_volume)
	_apply_fullscreen()
	_apply_vsync()

func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	_apply_bus_volume(BUS_MASTER, master_volume)

func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_apply_bus_volume(BUS_MUSIC, music_volume)

func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	_apply_bus_volume(BUS_SFX, sfx_volume)

func set_fullscreen(value: bool) -> void:
	fullscreen = value
	_apply_fullscreen()

func set_vsync(value: bool) -> void:
	vsync = value
	_apply_vsync()

func reset_to_defaults() -> void:
	_set_defaults()
	apply_all()

func get_snapshot() -> Dictionary:
	return {
		"master_volume": master_volume,
		"music_volume": music_volume,
		"sfx_volume": sfx_volume,
		"fullscreen": fullscreen,
		"vsync": vsync,
	}

func restore_snapshot(snapshot: Dictionary) -> void:
	master_volume = clampf(float(snapshot.get(
		"master_volume", DEFAULT_MASTER_VOLUME)), 0.0, 1.0)
	music_volume = clampf(float(snapshot.get(
		"music_volume", DEFAULT_MUSIC_VOLUME)), 0.0, 1.0)
	sfx_volume = clampf(float(snapshot.get(
		"sfx_volume", DEFAULT_SFX_VOLUME)), 0.0, 1.0)
	fullscreen = bool(snapshot.get("fullscreen", DEFAULT_FULLSCREEN))
	vsync = bool(snapshot.get("vsync", DEFAULT_VSYNC))
	apply_all()

func _set_defaults():
	master_volume = DEFAULT_MASTER_VOLUME
	music_volume = DEFAULT_MUSIC_VOLUME
	sfx_volume = DEFAULT_SFX_VOLUME
	fullscreen = DEFAULT_FULLSCREEN
	vsync = DEFAULT_VSYNC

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
