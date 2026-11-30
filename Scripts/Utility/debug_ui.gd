#This shit is Gemini, but unrelated to the actual game so its fine
extends CanvasLayer

const DEBUG_CASH := 9999

@export var log_duration: float = 5.0 # How long a message stays on screen

# Array to hold our log entries: [{ "text": "Hello", "expires_at": 12450 }, ...]
var _log_queue: Array[Dictionary] = []
var _timer_active: bool = false

@onready var debug_print_label: RichTextLabel = $DebugPrintLabel

func _ready() -> void:
	visible = false

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_console"):
		toggle_visibility()
	# P while the debug menu is open: wipe the save and start fresh, for playtesting
	elif visible and event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_P:
		reset_save()
	# C while the debug menu is open: free cash
	elif visible and event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_C:
		give_cash()

## Gives the player DEBUG_CASH, as if it was picked up. It is the player's real cash, so it is saved
func give_cash() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("add_cash"):
		player.call("add_cash", DEBUG_CASH)

## Deletes save slot 1 and restarts from the hub as a new player. Clears the run without saving it,
## unlike RunManager.end_run(), so the old progress still in memory is not written back
func reset_save() -> void:
	var path := SaveManager.SAVE_PATH_FORMAT % 1
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	SaveManager.current_save = SaveGame.new()
	RunManager.is_run_active = false
	RunManager.current_depth = 1
	RunManager.current_floor = 1
	RunManager.current_room = null
	RunManager.previous_room = null
	RunManager._reset_transition_state()
	print("Save reset")
	get_tree().reload_current_scene()


func toggle_visibility() -> void:
	visible = !visible


func print(text: String) -> void:
	# 1. Calculate when this specific line should disappear
	var expiry_time = Time.get_ticks_msec() + (log_duration * 1000.0)

	if _log_queue.size() > 30: # Or whatever max lines you prefer
		_log_queue.remove_at(0)
	# 2. Add it to our queue
	_log_queue.append({ "text": text, "expires_at": expiry_time })

	# 3. Refresh the visible text
	_update_log_display()

	# 4. Start the cleanup loop if it isn't already running
	if not _timer_active:
		_start_cleanup_loop()


func _update_log_display() -> void:
	# Clear the label and rebuild it only from active logs
	debug_print_label.clear()
	for entry in _log_queue:
		debug_print_label.append_text(entry["text"] + "\n")


func _start_cleanup_loop() -> void:
	_timer_active = true

	# Loop as long as there are items in the queue
	while _log_queue.size() > 0:
		var current_time = Time.get_ticks_msec()

		# Check if the oldest item has expired
		if current_time >= _log_queue[0]["expires_at"]:
			_log_queue.remove_at(0) # Remove the oldest item
			_update_log_display() # Update the screen
		else:
			# If the oldest item hasn't expired yet, wait until it does
			var time_left_sec = (_log_queue[0]["expires_at"] - current_time) / 1000.0
			# Ensure we don't accidentally pass a negative or 0 time to the timer
			await get_tree().create_timer(max(0.01, time_left_sec)).timeout

	_timer_active = false
