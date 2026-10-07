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

var container: Array =[]
var equip_slot: EquipmentSlot.Type = EquipmentSlot.Type.NONE

signal hovered(widget: SlotWidget)
signal unhovered(widget: SlotWidget)
signal primary_pressed(widget: SlotWidget)
signal secondary_pressed(widget: SlotWidget)
signal dropped_on(widget: SlotWidget, payload: Variant)
signal drag_started(widget: SlotWidget)

@onready var _icon: TextureRect = $Icon
@onready var _quantity: Label = $Quantity
@onready var _corner: Label = $Corner
@onready var _placeholder: Label = $Placeholder
@onready var _cooldown_fill: ColorRect = $CooldownFill
@onready var _cooldown_label: Label = $CooldownLabel

var _item: InventoryItem = null
var _drop_ready := false

func _ready() -> void:
	mouse_entered.connect(func() -> void: hovered.emit(self))
	mouse_exited.connect(func() -> void: unhovered.emit(self))
	if source == Source.STORAGE:
		_corner.text = str(slot_index)
	else:
		_corner.text = placeholder
	_bind()
	refresh(null)

func _bind() -> void:
	if container == null:
		return
	if source == Source.EQUIPMENT:
		@warning_ignore("int_as_enum_without_cast")
		equip_slot = slot_index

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

func _get_border_color() -> Color:
	if _drop_ready:
		return Color("f0b429")
	if _item == null or not _item.is_valid():
		return Color("3a4152")
	return Color.CRIMSON

func _make_slot_style(has_item: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	if has_item:
		style.bg_color = Color("272c38")
	else:
		Color(0, 0, 0, 0.22)
	style.set_border_width_all(2)
	style.border_color = _get_border_color()
	style.set_corner_radius_all(6)
	return style

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			primary_pressed.emit(self)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			secondary_pressed.emit(self)
			accept_event()
