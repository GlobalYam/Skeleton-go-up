class_name EquipmentPanel
extends Control

signal live_models_toggled(enabled: bool)
signal item_dropped

enum View { SINGLE_SLOT, HAND }

@onready var selected_part: Label = %SelectedPart
@onready var item_name: Label = %ItemName
@onready var item_list: ItemList = %ItemList
@onready var item_effects: RichTextLabel = %ItemEffects
@onready var item_description: RichTextLabel = %ItemDescription
@onready var status: Label = %Status
@onready var equip_button: Button = %EquipButton
@onready var unequip_button: Button = %UnequipButton
@onready var drop_button: Button = %DropButton
## The box the item is shown in. An ItemSpinView fills it and turns the item's model
@onready var item_picture: TextureRect = %ItemPicture
## Either side of Drop, shown for the head when two or more hats are worn: they step through the
## hats, and Drop drops the one shown
@onready var hat_up_button: Button = %HatUpButton
@onready var hat_down_button: Button = %HatDownButton
@onready var live_models_toggle: CheckButton = %LiveModelsToggle

var player: Player
var inventory: InventoryManager
var _part := EquipmentHitTarget.Part.HAND
var _view := View.HAND
var _selected_item: InventoryItem
var _listed_items: Array[InventoryItem] = []
## Which hat the head view shows, counted from the top of the stack (0 is the top hat)
var _hat_index := 0
var _spin_view: ItemSpinView
## The picture's height and text size when the text fits, see _fit_text()
var _picture_height := 0.0
var _font_size := 0
## Counts _fit_text() calls, so an older one still waiting for a frame stops
var _fit_run := 0

## The smallest the item picture gets before the text gets smaller
const MIN_PICTURE_HEIGHT := 64.0
## The smallest text size the effects get to, so they never turn unreadable
const MIN_FONT_SIZE := 8


func _ready() -> void:
	live_models_toggle.toggled.connect(_on_live_models_toggled)
	hat_up_button.pressed.connect(_step_hat.bind(-1))
	hat_down_button.pressed.connect(_step_hat.bind(1))
	# Item effects carry colours, and condition names that show their definitions on hover
	item_effects.bbcode_enabled = true
	ConditionHover.attach(item_effects)
	_picture_height = item_picture.custom_minimum_size.y
	_font_size = item_effects.get_theme_font_size(&"normal_font_size")
	_spin_view = ItemSpinView.new()
	item_picture.add_child(_spin_view)
	_spin_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func bind_player(source: Player) -> void:
	player = source
	inventory = player.inventory_manager
	var visuals := player.equipment_visuals
	live_models_toggle.disabled = visuals == null
	live_models_toggle.set_pressed_no_signal(
		visuals == null or visuals.live_visuals_enabled)


func _on_live_models_toggled(enabled: bool) -> void:
	if player != null and player.equipment_visuals != null:
		player.equipment_visuals.set_live_visuals_enabled(enabled)
	live_models_toggled.emit(enabled)


## Rings are owned and changed by the ring shop / RingComponent, not this panel.
func open_for_part(
	part: EquipmentHitTarget.Part,
	_open_ring_menu: bool,
	_preferred_ring_index: int
) -> void:
	if inventory == null:
		return
	_part = part
	_selected_item = null
	_hat_index = 0
	match part:
		EquipmentHitTarget.Part.HEAD:
			_view = View.SINGLE_SLOT
			selected_part.text = "Head"
		EquipmentHitTarget.Part.HAND:
			_view = View.HAND
			selected_part.text = "Main Hand"
		EquipmentHitTarget.Part.OFF_HAND:
			_view = View.SINGLE_SLOT
			selected_part.text = "Off-hand"
		EquipmentHitTarget.Part.CHEST:
			_view = View.SINGLE_SLOT
			selected_part.text = "Chest"
		EquipmentHitTarget.Part.LEGS:
			_view = View.SINGLE_SLOT
			selected_part.text = "Legs"
		EquipmentHitTarget.Part.SHOES:
			_view = View.SINGLE_SLOT
			selected_part.text = "Shoes"
	_populate_items()


func refresh() -> void:
	if visible:
		_populate_items()


func _populate_items() -> void:
	item_list.clear()
	_listed_items.clear()
	_selected_item = null
	item_name.text = "No item equipped"
	item_effects.text = ""
	item_description.text = "Select an item to see its details."
	status.text = ""
	equip_button.disabled = true
	unequip_button.disabled = true
	drop_button.disabled = true
	_spin_view.show_item(null)
	hat_up_button.visible = false
	hat_down_button.visible = false

	match _view:
		View.HAND:
			_show_single_slot(EquipmentSlot.Type.HAND)
		View.SINGLE_SLOT:
			_show_single_slot(_slot_for_part(_part))


func _show_single_slot(slot: EquipmentSlot.Type) -> void:
	if slot == EquipmentSlot.Type.HEAD:
		_show_hat()
		return
	var item := inventory.get_equipped_item(slot)
	if item != null:
		_add_item_entry(item, true)
		drop_button.disabled = false
		unequip_button.disabled = true


## The head shows one hat at a time, starting with the top one. The arrows step through the
## stack and wrap round: down from the bottom hat gives the top one
func _show_hat() -> void:
	var hats := inventory.hats
	selected_part.text = "Head"
	if hats.is_empty():
		return
	_hat_index = clampi(_hat_index, 0, hats.size() - 1)
	_add_item_entry(hats[hats.size() - 1 - _hat_index], true)
	drop_button.disabled = false
	if hats.size() > 1:
		selected_part.text = "Head %d/%d" % [_hat_index + 1, hats.size()]
		hat_up_button.visible = true
		hat_down_button.visible = true


## step -1 goes up the stack, 1 goes down
func _step_hat(step: int) -> void:
	if inventory == null or inventory.hats.is_empty():
		return
	_hat_index = wrapi(_hat_index + step, 0, inventory.hats.size())
	_populate_items()


func _slot_for_part(part: EquipmentHitTarget.Part) -> EquipmentSlot.Type:
	match part:
		EquipmentHitTarget.Part.HEAD:
			return EquipmentSlot.Type.HEAD
		EquipmentHitTarget.Part.CHEST:
			return EquipmentSlot.Type.CHEST
		EquipmentHitTarget.Part.LEGS:
			return EquipmentSlot.Type.LEGS
		EquipmentHitTarget.Part.SHOES:
			return EquipmentSlot.Type.SHOES
		EquipmentHitTarget.Part.OFF_HAND:
			return EquipmentSlot.Type.OFF_HAND
		_:
			return EquipmentSlot.Type.NONE


func _add_item_entry(item: InventoryItem, is_equipped: bool) -> void:
	var text := item.data.item_name
	if is_equipped:
		text += " (Equipped)"
	var index := item_list.add_item(text, ItemRender.icon_for(item.data))
	item_list.set_item_metadata(index, item)
	_listed_items.append(item)
	if is_equipped:
		item_list.select(index)
		_select_item(item)


func _on_item_selected(index: int) -> void:
	if index < 0 or index >= _listed_items.size():
		return
	_select_item(_listed_items[index])


func _select_item(item: InventoryItem) -> void:
	_selected_item = item
	var data := item.data as EquipmentData
	item_name.text = data.item_name
	_spin_view.show_item(data)
	item_description.text = data.description
	var bonuses := item.get_effective_stats()
	var lines := PackedStringArray()
	for key in bonuses:
		lines.append("%s %s" % [
			CharacterStats.get_stat_label(StringName(key)),
			CharacterStats.format_signed(float(bonuses[key]))
		])
	var stats_text := "\n".join(lines) if not lines.is_empty() else "No stat bonuses."
	# The written effects above the stat bonuses
	item_effects.text = ConditionText.with_links(data.effects) + "\n\n" + stats_text if not data.effects.is_empty() else stats_text
	_fit_text()


## Makes the whole text fit in the panel, so long effects never push the title or the buttons out:
## first the item picture gets shorter, down to MIN_PICTURE_HEIGHT, then the effects text smaller,
## down to MIN_FONT_SIZE. Each step waits a frame for the labels to measure their new height
func _fit_text() -> void:
	_fit_run += 1
	var run := _fit_run
	var box := item_effects.get_parent() as Control
	var frame := box.get_parent() as Control
	item_picture.custom_minimum_size.y = _picture_height
	var font_size := _font_size
	item_effects.remove_theme_font_size_override(&"normal_font_size")
	item_effects.remove_theme_font_size_override(&"bold_font_size")
	for step in 40:
		# The panel can be refreshed while it leaves the tree (the player died, the scene changes)
		if not is_inside_tree():
			return
		await get_tree().process_frame
		if run != _fit_run or not is_inside_tree():
			return
		# The box is the frame's full size less its margins
		var room := frame.size.y - (box.offset_top - box.offset_bottom)
		var overflow := box.get_combined_minimum_size().y - room
		if overflow <= 0.0:
			return
		if item_picture.custom_minimum_size.y > MIN_PICTURE_HEIGHT:
			item_picture.custom_minimum_size.y = maxf(MIN_PICTURE_HEIGHT,
				item_picture.custom_minimum_size.y - overflow)
		elif font_size > MIN_FONT_SIZE:
			font_size -= 1
			item_effects.add_theme_font_size_override(&"normal_font_size", font_size)
			item_effects.add_theme_font_size_override(&"bold_font_size", font_size)
		else:
			return


func _on_equip_button_pressed() -> void:
	# Ordinary slots hold exactly one item and are replaced by acquiring another.
	return


func _on_unequip_button_pressed() -> void:
	var success := false
	match _view:
		View.HAND, View.SINGLE_SLOT:
			var slot := EquipmentSlot.Type.HAND if _view == View.HAND \
				else _slot_for_part(_part)
			var item := inventory.get_equipped_item(slot)
			if item != null:
				player.drop_item(item)
				success = item != null
	if not success:
		status.text = "Nothing to unequip."
		return
	_populate_items()
	status.text = "Equipment updated."


func _on_drop_button_pressed() -> void:
	drop_selected()

## Drops the item currently shown in the equipment panel. Used by the Drop
## button and by the controller's A button in the inventory.
func drop_selected() -> bool:
	if player == null or _selected_item == null:
		return false
	player.drop_item(_selected_item)
	_populate_items()
	status.text = "Dropped item."
	item_dropped.emit()
	return true
