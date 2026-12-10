extends Container

## Seconds the full HUD stays open after the scene starts. Only happens once. 0: stays open
@export var auto_close_delay := 5.0
## Seconds the open/close slide takes.
@export var anim_time := 0.35
## Space between the widest text and the panel's right edge. Below 0: the same as on the left
@export var right_padding := -1.0

@onready var handle: Button = %Banner
@onready var extra_rows: VBoxContainer = %ExtraRows
@onready var name_label: Label = %CashLabel
@onready var room_label: Label = %ExtraRows/RoomLabel
@onready var floor_label: Label = %ExtraRows/FloorLabel
@onready var frame: Control = $"../frame"
@onready var mask: Control = $"../mask"

var expanded := true
var tween: Tween

## Whether the panel was last folded. Every room builds a new HUD: it starts folded then, without
## the slide or the auto close, until the player opens it again
static var remembered_collapsed := false

var _auto_close_pending := true
var _closed_shift := 0.0  # how far the panel bottom moves up when closed
var _frame_open_bottom := 0.0
var _mask_open_bottom := 0.0
var _handle_open_y := 0.0
# How far the mask's right edge sits inside the frame's
var _mask_inset := 0.0


func _ready() -> void:
	handle.pressed.connect(toggle)
	_frame_open_bottom = frame.offset_bottom
	_mask_open_bottom = mask.offset_bottom
	_handle_open_y = handle.position.y

	# Let the VBox lay out its labels before measuring them.
	await get_tree().process_frame
	# Closed panel ends the same distance under Cash as the open one does under Room. Measured on
	# screen, then turned into the panel's own units (the HUD scales the panel)
	_closed_shift = (room_label.get_global_rect().end.y - name_label.get_global_rect().end.y) \
			/ get_global_transform().get_scale().y

	# The panel is as wide as its widest line: refit whenever a text changes, or the screen size
	_mask_inset = frame.get_rect().end.x - mask.get_rect().end.x
	for label: Label in [name_label, floor_label, room_label]:
		label.minimum_size_changed.connect(fit_to_text)
	(get_parent() as Control).resized.connect(fit_to_text)
	fit_to_text()

	if remembered_collapsed:
		_auto_close_pending = false
		expanded = false
		frame.offset_bottom = _frame_open_bottom - _closed_shift
		mask.offset_bottom = _mask_open_bottom - _closed_shift
		handle.position.y = _handle_open_y - _closed_shift
		extra_rows.modulate.a = 0.0
	elif auto_close_delay > 0.0:
		get_tree().create_timer(auto_close_delay).timeout.connect(_on_auto_close)


func toggle() -> void:
	# Once the player uses the banner, the HUD only opens/closes on banner presses.
	_auto_close_pending = false
	if expanded:
		collapse()
	else:
		expand()


func expand() -> void:
	if expanded:
		return
	expanded = true
	remembered_collapsed = false
	_animate(0.0, 1.0)


func collapse() -> void:
	if not expanded:
		return
	expanded = false
	remembered_collapsed = true
	_animate(_closed_shift, 0.0)


## Sets the panel's right edge so the widest of the three lines fits, with right_padding after it.
## The left edge stays where the scene puts it. All in the panel root's own units, so it holds
## however the HUD scales the panel
func fit_to_text() -> void:
	var widest := 0.0
	for label: Label in [name_label, floor_label, room_label]:
		widest = maxf(widest, label.get_combined_minimum_size().x)
	var padding := right_padding if right_padding >= 0.0 else position.x - frame.position.x
	var right := position.x + widest + padding
	_set_right_edge(frame, right)
	_set_right_edge(mask, right - _mask_inset)


## Moves a panel's right edge to x in its parent's units, leaving its left edge: the right anchor
## goes to the left one (lower would drag the left anchor with it), so the offset is measured from there
func _set_right_edge(panel: Control, x: float) -> void:
	var parent := panel.get_parent() as Control
	panel.anchor_right = panel.anchor_left
	panel.offset_right = x - panel.anchor_left * parent.size.x


func set_header(item_name: String) -> void:
	name_label.text = item_name


func _on_auto_close() -> void:
	if _auto_close_pending:
		_auto_close_pending = false
		collapse()


func _animate(shift: float, rows_alpha: float) -> void:
	if tween:
		tween.kill()
	tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(frame, "offset_bottom", _frame_open_bottom - shift, anim_time)
	tween.tween_property(mask, "offset_bottom", _mask_open_bottom - shift, anim_time)
	tween.tween_property(handle, "position:y", _handle_open_y - shift, anim_time)

	# Floor/Room fade out fast when closing, and fade in once there's room when opening.
	var fade := tween.tween_property(extra_rows, "modulate:a", rows_alpha, anim_time * 0.5)
	if rows_alpha > 0.0:
		fade.set_delay(anim_time * 0.5)
