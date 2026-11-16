class_name RingSlotsRow
extends HBoxContainer

## The five ring slots of a RingComponent: each worn ring's icon and level. A scene of its own so
## any screen (the ring shop now, a new inventory or ring screen later) can show it. Clicking a
## slot emits slot_pressed; what that does is up to the screen

signal slot_pressed(slot: int)

const SLOT_SIZE := Vector2(96, 120)

var _buttons: Array[Button] = []

func _ready() -> void:
	for i in RingComponent.SLOT_COUNT:
		var button := Button.new()
		button.custom_minimum_size = SLOT_SIZE
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.pressed.connect(func() -> void: slot_pressed.emit(i))
		add_child(button)
		_buttons.append(button)

## Shows what is worn in rings' slots
func refresh(rings: RingComponent) -> void:
	if rings == null:
		return
	var slotted := rings.get_slotted()
	for i in _buttons.size():
		var ring := slotted[i]
		var button := _buttons[i]
		if ring == null:
			button.icon = null
			button.text = "Empty"
			button.tooltip_text = ""
		else:
			var level := rings.get_level(ring)
			button.icon = ring.get_icon(level)
			button.text = "Lv %d" % level
			button.tooltip_text = "%s\n%s" % [ring.ring_name, ring.describe_levels(level)]
