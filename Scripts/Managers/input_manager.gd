extends Node

## Tracks which device the player last used and supplies the matching UI glyphs.
## It is an autoload: gameplay, the HUD, and menus all read the same device state.

signal device_changed(device: Device)

enum Device { KEYBOARD_MOUSE, CONTROLLER }
enum ControllerFamily { XBOX, PLAYSTATION }

## A stick has to move this far before it counts as controller input. This keeps
## resting-stick noise from switching the UI away from the mouse.
const DETECT_DEADZONE := 0.6
const STICK_AXES := [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]

const KEYBOARD_INTERACT_ICON := preload("res://Assets/2D/UI/InteractButton.png")

const XBOX_A := preload("res://Assets/2D/UI/ControllerIcons/T_X_A_Color.png")
const XBOX_B := preload("res://Assets/2D/UI/ControllerIcons/T_X_B_Color.png")
const XBOX_X := preload("res://Assets/2D/UI/ControllerIcons/T_X_X_Color.png")
const XBOX_Y := preload("res://Assets/2D/UI/ControllerIcons/T_X_Y_Color.png")
const XBOX_LB := preload("res://Assets/2D/UI/ControllerIcons/T_X_LB.png")
const XBOX_RB := preload("res://Assets/2D/UI/ControllerIcons/T_X_RB.png")
const XBOX_L := preload("res://Assets/2D/UI/ControllerIcons/T_X_L.png")
const XBOX_R := preload("res://Assets/2D/UI/ControllerIcons/T_X_R.png")
const XBOX_L_2D := preload("res://Assets/2D/UI/ControllerIcons/T_X_L_2D.png")
const XBOX_R_2D := preload("res://Assets/2D/UI/ControllerIcons/T_X_R_2D.png")

const PS_CROSS := preload("res://Assets/2D/UI/ControllerIcons/T_P5_Cross_Color.png")
const PS_CIRCLE := preload("res://Assets/2D/UI/ControllerIcons/T_P5_Circle_Color.png")
const PS_SQUARE := preload("res://Assets/2D/UI/ControllerIcons/T_P5_Square_Color.png")
const PS_TRIANGLE := preload("res://Assets/2D/UI/ControllerIcons/T_P5_Triangle_Color.png")
const PS_L1 := preload("res://Assets/2D/UI/ControllerIcons/T_P5_L1.png")
const PS_R1 := preload("res://Assets/2D/UI/ControllerIcons/T_P5_R1.png")
const PS_L := preload("res://Assets/2D/UI/ControllerIcons/T_P5_L.png")
const PS_R := preload("res://Assets/2D/UI/ControllerIcons/T_P5_R.png")
const PS_L_2D := preload("res://Assets/2D/UI/ControllerIcons/T_P5_L_2D.png")
const PS_R_2D := preload("res://Assets/2D/UI/ControllerIcons/T_P5_R_2D.png")
const PS_OPTIONS := preload("res://Assets/2D/UI/ControllerIcons/T_P5_Options.png")

var device: Device = Device.KEYBOARD_MOUSE
var controller_family: ControllerFamily = ControllerFamily.XBOX
var using_controller: bool:
	get:
		return device == Device.CONTROLLER

var _active_joy_id := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	# Godot's built-in UI navigation actions include D-pad and stick movement,
	# but not accept/cancel on the face buttons in this project. Add them so
	# focused buttons and menus work with a controller.
	_add_joy_button(&"ui_accept", JOY_BUTTON_A)
	_add_joy_button(&"ui_cancel", JOY_BUTTON_B)


func _add_joy_button(action: StringName, button: int) -> void:
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadButton and event.button_index == button:
			return
	var event := InputEventJoypadButton.new()
	event.device = -1
	event.button_index = button
	event.pressed = true
	InputMap.action_add_event(action, event)


func _input(event: InputEvent) -> void:
	observe_event(event)


## Also called by UI roots before they handle an action, because a UI can mark
## an event handled before the autoload's own _input callback runs.
func observe_event(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		if event.pressed:
			_use_controller(event.device)
		return

	if event is InputEventJoypadMotion:
		# Trigger axes rest at an extreme value on some controllers, so only
		# the four stick axes count as "the player touched the controller".
		if event.axis in STICK_AXES and absf(event.axis_value) >= DETECT_DEADZONE:
			_use_controller(event.device)
		return

	if event is InputEventKey:
		if event.pressed and not event.echo:
			_use_keyboard_mouse()
		return

	if event is InputEventMouseMotion:
		if event.relative.length_squared() > 0.0:
			_use_keyboard_mouse()
		return

	if event is InputEventMouseButton:
		if event.pressed:
			_use_keyboard_mouse()


## The glyph for an action on the current device, or null when there is none.
## Keyboard/mouse has a real icon only for interact; other prompts use text.
func get_action_icon(action: StringName) -> Texture2D:
	if not using_controller:
		return KEYBOARD_INTERACT_ICON if action == &"interact" else null

	# Built-in UI actions do not always expose their joypad events through
	# InputMap, so map the two common ones explicitly.
	match action:
		&"ui_accept":
			return _controller_icon_for_button(JOY_BUTTON_A)
		&"ui_cancel":
			return _controller_icon_for_button(JOY_BUTTON_B)

	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadButton:
			return _controller_icon_for_button(event.button_index)
	return null


## Short keyboard/mouse text for actions without a supplied icon.
func get_action_label(action: StringName) -> String:
	match action:
		&"interact":
			return "E"
		&"attack":
			return "LMB"
		&"dash":
			return "Space"
		&"toggle_inventory":
			return "Tab"
		&"pause":
			return "Esc"
		&"ui_accept":
			return "Enter"
		&"ui_cancel":
			return "Esc"
	return ""


## The two 2D stick markers are for movement hints, not button presses.
func get_left_stick_icon() -> Texture2D:
	return PS_L_2D if controller_family == ControllerFamily.PLAYSTATION else XBOX_L_2D


func get_right_stick_icon() -> Texture2D:
	return PS_R_2D if controller_family == ControllerFamily.PLAYSTATION else XBOX_R_2D


func _controller_icon_for_button(button_index: int) -> Texture2D:
	if controller_family == ControllerFamily.PLAYSTATION:
		match button_index:
			JOY_BUTTON_A:
				return PS_CROSS
			JOY_BUTTON_B:
				return PS_CIRCLE
			JOY_BUTTON_X:
				return PS_SQUARE
			JOY_BUTTON_Y:
				return PS_TRIANGLE
			JOY_BUTTON_LEFT_SHOULDER:
				return PS_L1
			JOY_BUTTON_RIGHT_SHOULDER:
				return PS_R1
			JOY_BUTTON_LEFT_STICK:
				return PS_L
			JOY_BUTTON_RIGHT_STICK:
				return PS_R
			JOY_BUTTON_START:
				return PS_OPTIONS
	else:
		match button_index:
			JOY_BUTTON_A:
				return XBOX_A
			JOY_BUTTON_B:
				return XBOX_B
			JOY_BUTTON_X:
				return XBOX_X
			JOY_BUTTON_Y:
				return XBOX_Y
			JOY_BUTTON_LEFT_SHOULDER:
				return XBOX_LB
			JOY_BUTTON_RIGHT_SHOULDER:
				return XBOX_RB
			JOY_BUTTON_LEFT_STICK:
				return XBOX_L
			JOY_BUTTON_RIGHT_STICK:
				return XBOX_R
	return null


func _use_controller(joy_id: int) -> void:
	var family_changed := false
	if joy_id != _active_joy_id:
		_active_joy_id = joy_id
		var new_family := _detect_controller_family(joy_id)
		family_changed = new_family != controller_family
		controller_family = new_family

	_set_device(Device.CONTROLLER)
	# A different pad can change the glyph family without changing the device.
	if family_changed and device == Device.CONTROLLER:
		device_changed.emit(device)


func _use_keyboard_mouse() -> void:
	_set_device(Device.KEYBOARD_MOUSE)


func _set_device(new_device: Device) -> void:
	if device == new_device:
		return
	device = new_device
	if device == Device.CONTROLLER:
		Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	elif Input.get_mouse_mode() != Input.MOUSE_MODE_VISIBLE:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	device_changed.emit(device)


func _detect_controller_family(joy_id: int) -> ControllerFamily:
	if joy_id < 0:
		return ControllerFamily.XBOX

	var device_name := Input.get_joy_name(joy_id).to_lower()
	var info := Input.get_joy_info(joy_id)
	if typeof(info) == TYPE_DICTIONARY:
		device_name += " " + str(info.get("raw_name", "")).to_lower()

	if device_name.contains("xbox"):
		return ControllerFamily.XBOX
	if device_name.contains("dualsense") or device_name.contains("dualshock") \
			or device_name.contains("playstation") or device_name.contains("sony") \
			or device_name.contains("ps4") or device_name.contains("ps5"):
		return ControllerFamily.PLAYSTATION
	return ControllerFamily.XBOX


func _on_joy_connection_changed(joy_id: int, connected: bool) -> void:
	if connected:
		if _active_joy_id == -1:
			_active_joy_id = joy_id
			controller_family = _detect_controller_family(joy_id)
	elif joy_id == _active_joy_id:
		# The pad in use went away: show the cursor again, as the mouse is the
		# only remaining pointer.
		_active_joy_id = -1
		_use_keyboard_mouse()
