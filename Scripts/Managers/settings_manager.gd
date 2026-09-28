extends Node
#TODO: Temporary formatting, settings have not been made

const SETTINGS_PATH := "user://settings.cfg"
var config := ConfigFile.new()

func _ready() -> void:
	load_settings()

func save_settings() -> void:
	config.set_value("audio", "master_volume", 0.8)
	config.set_value("graphics", "fullscreen", true)
	config.save(SETTINGS_PATH)

func load_settings() -> void:
	var err = config.load(SETTINGS_PATH)
	if err != OK:
		# Set defaults if file doesn't exist
		save_settings()
		return
		
	var volume = config.get_value("audio", "master_volume", 1.0)
	var fullscreen = config.get_value("graphics", "fullscreen", false)
	
	# Apply loaded values to AudioServer / DisplayServer here
