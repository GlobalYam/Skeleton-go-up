#This shit is Gemini, but unrelated to the actual game so its fine
extends CanvasLayer

const DEBUG_CASH := 9999
## Each + or - press moves the camera this much closer or further
const ZOOM_STEP := 1.1
## Closest and furthest the camera may be from the player, in metres
const ZOOM_RANGE := Vector2(5.0, 120.0)

@onready var debug_print_label: RichTextLabel = $DebugPrintLabel

@export var log_duration: float = 5.0 # How long a message stays on screen

# Array to hold our log entries: [{ "text": "Hello", "expires_at": 12450 }, ...]
var _log_queue: Array[Dictionary] = []
var _timer_active: bool = false
var _room_picker: DebugRoomPicker

## On in exported builds too: the menu is opened by holding 0 (OPEN_HOLD_TIME). It needs to be
## reachable in order to fix issues like getting stuck etc. Set false to strip it from a build
var enabled := true

func _ready() -> void:
	if not enabled:
		visible = false
		process_mode = Node.PROCESS_MODE_DISABLED
		return
	# The console has to work while the tree is paused too, such as over the chest reward panel, so
	# its toggle and cheats can be used without closing the modal first
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

func _input(event: InputEvent) -> void:
	if not enabled:
		return
	# Opening takes a hold (_process), closing one press
	if event.is_action_pressed("toggle_console"):
		if visible:
			toggle_visibility()
			_wait_for_release = true
	# P while the debug menu is open: wipe the save and start fresh, for playtesting
	elif visible and event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_P:
		reset_save()
	# C while the debug menu is open: free cash
	elif visible and event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_C:
		give_cash()
	# L while the debug menu is open: pick a room to load as the next room, depth staying as it is
	elif visible and event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_L:
		open_room_picker()
	# + and - while the debug menu is open: zoom the camera in and out (holding repeats). The key's
	# character counts, not its place, so it works on any keyboard layout and the number pad
	elif visible and event is InputEventKey and event.pressed:
		match (event as InputEventKey).keycode:
			KEY_PLUS, KEY_EQUAL, KEY_KP_ADD:
				zoom_camera(-1)
			KEY_MINUS, KEY_KP_SUBTRACT:
				zoom_camera(1)
			# , and . : finer and coarser pixelation
			KEY_COMMA:
				change_pixel_size(-1)
			KEY_PERIOD:
				change_pixel_size(1)

## Opens the room picker (DebugRoomPicker), made the first time it is needed so it finds the game's
## environment for its pictures
func open_room_picker() -> void:
	if not enabled:
		return
	if _room_picker == null:
		_room_picker = DebugRoomPicker.new()
		add_child(_room_picker)
	_room_picker.open()

## Changes the pixelation's block size (PixelateEffect.pixel_size, 1 is no pixelation at 1080p) by
## step. The effect reads it every frame, and the character outline follows it. Not saved: the
## size it prints can be copied into Resources/Rendering/pixelate_compositor.tres
func change_pixel_size(step: int) -> void:
	var effect := _pixelate_effect()
	if effect == null:
		print("No pixelation effect found")
		return
	effect.pixel_size = clampi(effect.pixel_size + step, 1, 32)
	# Real window pixels, as the effect uses: get_visible_rect() is the stretched UI canvas
	var height := float(get_window().size.y)
	print("Pixel size %d (blocks of %d screen pixels)" % [effect.pixel_size,
		maxi(1, roundi(effect.pixel_size * height / 1080.0))])

## The pixelation effect on the camera's or the WorldEnvironment's compositor
func _pixelate_effect() -> PixelateEffect:
	var compositors: Array[Compositor] = []
	var camera := get_viewport().get_camera_3d()
	if camera != null and camera.compositor != null:
		compositors.append(camera.compositor)
	for node in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		if (node as WorldEnvironment).compositor != null:
			compositors.append((node as WorldEnvironment).compositor)
	for compositor in compositors:
		for effect in compositor.compositor_effects:
			if effect is PixelateEffect:
				return effect
	return null

## Moves the player's camera closer (step -1) or further (step 1) along the line it looks along, so
## the angle stays. Not saved: the distance it prints can be copied into the PhantomCamera3D's
## follow_offset in skellington.tscn
func zoom_camera(step: int) -> void:
	var player := get_tree().get_first_node_in_group("player")
	var camera := player.find_child("PhantomCamera3D", true, false) as PhantomCamera3D if player else null
	if camera == null:
		return
	var offset := camera.follow_offset
	var distance := clampf(offset.length() * pow(ZOOM_STEP, step), ZOOM_RANGE.x, ZOOM_RANGE.y)
	camera.follow_offset = offset.normalized() * distance
	print("Camera %.1f m away, follow_offset %s" % [distance, camera.follow_offset.snapped(Vector3.ONE * 0.1)])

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


## Seconds toggle_console (the 0 key) has to be held to open the menu
const OPEN_HOLD_TIME := 3.0
var _held := 0.0
# Set when the menu closes, so a key still down does not count towards opening it again
var _wait_for_release := false

func _process(delta: float) -> void:
	if not enabled or visible:
		return
	if not Input.is_action_pressed("toggle_console"):
		_held = 0.0
		_wait_for_release = false
		return
	if _wait_for_release:
		return
	_held += delta
	if _held >= OPEN_HOLD_TIME:
		_held = 0.0
		_wait_for_release = true
		toggle_visibility()

func toggle_visibility() -> void:
	if not enabled:
		return
	visible = !visible


func print(text: String) -> void:
	if not enabled:
		return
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
