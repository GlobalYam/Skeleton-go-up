extends Container

## Seconds the full HUD stays open after the scene starts. Only happens once.
@export var auto_close_delay := 5.0
## Seconds the open/close slide takes.
@export var anim_time := 0.35

@onready var handle: Button = %Banner
@onready var extra_rows: VBoxContainer = %ExtraRows
@onready var name_label: Label = %CashLabel
@onready var room_label: Label = %ExtraRows/RoomLabel
@onready var frame: Control = $"../frame"
@onready var mask: Control = $"../mask"

var expanded := true
var tween: Tween

var _auto_close_pending := true
var _closed_shift := 0.0  # how far the panel bottom moves up when closed
var _frame_open_bottom := 0.0
var _mask_open_bottom := 0.0
var _handle_open_y := 0.0


func _ready() -> void:
	handle.pressed.connect(toggle)
	_frame_open_bottom = frame.offset_bottom
	_mask_open_bottom = mask.offset_bottom
	_handle_open_y = handle.position.y

	# Let the VBox lay out its labels before measuring them.
	await get_tree().process_frame
	# Closed panel ends the same distance under Cash as the open one does under Room.
	_closed_shift = room_label.get_global_rect().end.y - name_label.get_global_rect().end.y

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
	_animate(0.0, 1.0)


func collapse() -> void:
	if not expanded:
		return
	expanded = false
	_animate(_closed_shift, 0.0)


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
