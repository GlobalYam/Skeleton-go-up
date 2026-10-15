class_name SlotWidget
extends Panel

enum Source { STORAGE, EQUIPMENT}

const DRAG_KEY := "inventory_slot"

@export var source: Source = Source.STORAGE:
	set(value):
		source = value
		_bind()
@export var slot_index: int = 0:
	set(value):
		slot_index = value
		_bind()
@export var placeholder: String = ""

var container: Variant = null:
	set(value):
		container = value
		_bind()
var equip_slot: EquipmentSlot.Type = EquipmentSlot.Type.NONE

signal hovered(widget: SlotWidget)
signal unhovered(widget: SlotWidget)
signal primary_pressed(widget: SlotWidget)
signal secondary_pressed(widget: SlotWidget)
signal dropped_on(widget: SlotWidget, payload: Variant)
signal drag_started(widget: SlotWidget)

@onready var _icon: TextureRect = $Icon
@onready var _quantity: Label = $Quantity
@onready var _placeholder: Label = $Placeholder
@onready var _cooldown_fill: ColorRect = $CooldownFill
@onready var _cooldown_label: Label = $CooldownLabel

var _item: InventoryItem = null
var _drop_ready := false
var _cooldown_total: float = 1.0
var _drag_payload: Variant = null

func _ready() -> void:
	mouse_entered.connect(func() -> void: hovered.emit(self))
	mouse_exited.connect(func() -> void: unhovered.emit(self))
	_bind()
	refresh(null)

func _process(delta: float) -> void:
	if _item != null and _item.is_on_cooldown():
		_update_cooldown()

func _update_cooldown() -> void:
	if _item == null or not _item.is_on_cooldown():
		_cooldown_fill.hide()
		_cooldown_label.hide()
		set_process(false)
		return
	var remaining: float = float(_item.cooldown_until_ms - Time.get_ticks_msec()) / 1000.0
	if remaining <= 0.0:
		_item.start_cooldown(0.0)
		_cooldown_fill.hide()
		_cooldown_label.hide()
		set_process(false)
		return
	
	_cooldown_fill.show()
	_cooldown_label.show()
	_cooldown_label.text = "%.1f" % remaining
	_cooldown_fill.anchor_top = 1 - clampf(remaining / _cooldown_length(), 0.0, 1.0)

func _cooldown_length():
	return maxf(_cooldown_total, 0.001)

func _bind() -> void:
	if container == null:
		return
	if source == Source.EQUIPMENT:
		@warning_ignore("int_as_enum_without_cast")
		equip_slot = slot_index

func get_item() -> InventoryItem:
	return _item

func accepts(source_item: InventoryItem) -> bool:
	if source != Source.EQUIPMENT:
		return true
	if source_item == null or not source_item.is_equippable():
		return false
	var want: EquipmentSlot.Type = source_item.get_slot_type()
	if want == EquipmentSlot.Type.RING_1 or want == EquipmentSlot.Type.RING_2:
		return equip_slot == EquipmentSlot.Type.RING_1 or equip_slot == EquipmentSlot.Type.RING_2
	return want == equip_slot

func refresh(item: InventoryItem) -> void:
	_item = item
	var has_item := item != null and item.is_valid()
	
	if has_item and item.data.icon != null:
		_icon.texture = item.data.icon
	else:
		_icon.texture = null
	
	_icon.visible = has_item
	_quantity.visible = has_item and item.quantity > 1
	
	if has_item:
		_quantity.text = "x%d" % item.quantity
	else:
		_quantity.text = ""
	
	_placeholder.visible = not has_item and placeholder != ""
	if not has_item:
		_placeholder.text = placeholder
	else:
		_placeholder.text  = ""
	
	if has_item and item.is_on_cooldown():
		set_process(true)
		#_update_cooldown()
	else:
		set_process(false)
		_cooldown_fill.hide()
		_cooldown_label.hide()
	add_theme_stylebox_override("panel", _make_slot_style(has_item))

func _get_border_color() -> Color:
	if _drop_ready:
		return Color("f0b429")
	if _item == null or not _item.is_valid():
		return Color("3a4152")
	return Color.CRIMSON

func _make_slot_style(has_item: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("272c38") if has_item else Color(0, 0, 0, 0.22)
	style.set_border_width_all(2)
	style.border_color = _get_border_color()
	style.set_corner_radius_all(6)
	return style

func _get_drag_data(at_position: Vector2) -> Variant:
	var item := get_item()
	if item == null or not item.is_valid():
		return null
	set_drag_preview(_build_preview(item))
	_drag_payload = {DRAG_KEY: true, "source": self, "item": item}
	drag_started.emit(self)
	return _drag_payload

func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	var within := Rect2(Vector2.ZERO, size).has_point(at_position)
	if not (data is Dictionary) or not data.has(DRAG_KEY):
		if _drop_ready:
			_drop_ready = false
			refresh(_item)
		return false
	var slot_source: SlotWidget = data["source"]
	var slot_ready := within and slot_source != self and accepts(slot_source.get_item())
	if slot_ready != _drop_ready:
		_drop_ready = slot_ready
		refresh(_item)
	return slot_ready

func _drop_data(at_position: Vector2, data: Variant) -> void:
	if not (data is Dictionary) or not data.has(DRAG_KEY):
		return
	_drop_ready = false
	dropped_on.emit(self, data)
	_drag_payload = null
	refresh(_item)

func _build_preview(item: InventoryItem) -> Control:
	var box := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.35)
	style.set_border_width_all(2)
	style.border_color = _get_border_color()
	style.set_corner_radius_all(6)
	
	box.add_theme_stylebox_override("panel", style)
	box.modulate.a = 0.8
	
	var icon := TextureRect.new()
	icon.texture = item.data.icon
	icon.custom_minimum_size = Vector2(56, 56)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(icon)
	return box

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			primary_pressed.emit(self)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			secondary_pressed.emit(self)
			accept_event()
