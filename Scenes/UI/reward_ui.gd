class_name RewardUI
extends Control

signal close_requested

@onready var reward_1: Control = %Reward1
@onready var reward_2: Control = %Reward2
@onready var reward_3: Control = %Reward3
@onready var reward_4: Control = %Reward4
@onready var item_sub_viewport: SubViewportContainer = %ItemSubViewport
@onready var replace_item: Label = %ReplaceItem
@onready var item_name: Label = %ItemName
@onready var item_effect: RichTextLabel = %ItemEffect
@onready var flavor_text: RichTextLabel = %FlavorText

var chest: LootChest
var _buttons: Array[Button] = []

func open(source: LootChest) -> bool:
	chest = source
	if chest == null or chest.offers.is_empty():
		push_warning("RewardUI: chest offers empty")
		return false

	show()
	for i in chest.offers.size():
		_add_offer_button(i, chest.offers[i])

	#_on_offer_focused(0)
	if not _buttons.is_empty():
		_buttons[0].grab_focus()
	return true

func _add_offer_button(index: int, item: InventoryItem) -> void:
	if item == null or item.data == null:
		return
	
	item_name.text = "%d\n%s\n%s" % [
		index + 1,
		item.data.item_name,
		EquipmentSlot.SLOT_NAMES[int(item.get_slot_type())],
	]
	
	var button := Button.new()


	button.icon = item.data.icon
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 48)
	button.pressed.connect(_on_offer_pressed.bind(index))
	button.mouse_entered.connect(_on_offer_focused.bind(index))
	button.focus_entered.connect(_on_offer_focused.bind(index))
	_buttons.append(button)

func _on_offer_focused(index: int) -> void:
	if chest == null or index < 0 or index >= chest.offers.size():
		return
	#comparison.show_preview(chest.offers[index])
	#status_label.text = ""


func _on_offer_pressed(index: int) -> void:
	if chest == null:
		return
	if not chest.choose(index):
		#status_label.text = "That item cannot be carried."
		return
	close_requested.emit()


func _on_close_pressed() -> void:
	close_requested.emit()


func _clear_offers() -> void:
	for button in _buttons:
		if is_instance_valid(button):

			button.queue_free()
	_buttons.clear()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return

	if event.is_action_pressed("pause"):
		close_requested.emit()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		var index := -1
		match event.keycode:
			KEY_1:
				index = 0
			KEY_2:
				index = 1
			KEY_3:
				index = 2
		if chest != null and index >= 0 and index < chest.offers.size():
			_on_offer_pressed(index)
			get_viewport().set_input_as_handled()
