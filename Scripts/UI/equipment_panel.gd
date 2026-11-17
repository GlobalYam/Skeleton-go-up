class_name EquipmentPanel
extends Control

signal live_models_toggled(enabled: bool)

enum View { SINGLE_SLOT, HATS, HAND, RINGS}

@onready var selected_part: Label = %SelectedPart
@onready var item_name: Label = %ItemName
@onready var hand_mode_selector: OptionButton = %HandModeSelector
@onready var ring_slot_selector: OptionButton = %RingSlotSelector
@onready var item_list: ItemList = %ItemList
@onready var item_effects: RichTextLabel = %ItemEffects
@onready var item_description: RichTextLabel = %ItemDescription
@onready var status: Label = %Status
@onready var equip_button: Button = %EquipButton
@onready var unequip_button: Button = %UnequipButton
@onready var drop_button: Button = %DropButton
@onready var live_models_toggle: CheckButton = %LiveModelsToggle

var player: Player
var inventory: InventoryManager
var _part := EquipmentHitTarget.Part.HAND
var _view := View.RINGS
var _ring_index := 0
var _selected_item: InventoryItem
var _listed_items: Array[InventoryItem] = []


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	hand_mode_selector.clear()
	hand_mode_selector.add_item("Hand item")
	hand_mode_selector.add_item("Rings")
	hand_mode_selector.hide()
	ring_slot_selector.hide()
	live_models_toggle.toggled.connect(_on_live_models_toggled)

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

func open_for_part(part: EquipmentHitTarget.Part, open_ring_menu: bool, preferred_ring_index: int):
	if inventory == null:
		return
	_part = part
	_selected_item = null
	hand_mode_selector.visible = part == EquipmentHitTarget.Part.HAND
	match part:
		EquipmentHitTarget.Part.HEAD:
			_view = View.HATS
			selected_part.text = "Hats"
		EquipmentHitTarget.Part.HAND:
			_view = View.RINGS if open_ring_menu else View.HAND
			selected_part.text = "Rings" if _view == View.RINGS else "Hand Item"
			hand_mode_selector.select(1 if _view == View.RINGS else 0)
		EquipmentHitTarget.Part.CHEST:
			_view = View.SINGLE_SLOT
			selected_part.text = "Chest"
		EquipmentHitTarget.Part.LEGS:
			_view = View.SINGLE_SLOT
			selected_part.text = "Legs"
		EquipmentHitTarget.Part.SHOES:
			_view = View.SINGLE_SLOT
			selected_part.text = "Shoes"
	
	_rebuild_ring_slots()
	if _view == View.RINGS and preferred_ring_index >= 0:
		_ring_index = mini(preferred_ring_index, inventory.ring_capacity - 1)
		ring_slot_selector.select(_ring_index)
	_populate_items()




func _on_hand_mode_selected(index: int) -> void:
	_view = View.RINGS if index == 1 else View.HAND
	selected_part.text = "Rings" if _view == View.RINGS else "Hand Item"
	_rebuild_ring_slots()
	_populate_items()

func _rebuild_ring_slots():
	if inventory == null:
		return
	ring_slot_selector.clear()
	for index in inventory.ring_capacity:
		ring_slot_selector.add_item("Ring %s" % (index + 1))
	ring_slot_selector.visible = _view == View.RINGS
	_ring_index = clampi(_ring_index, 0, maxi(inventory.ring_capacity - 1, 0))
	if inventory.ring_capacity > 0:
		ring_slot_selector.select(_ring_index)
		

func _on_ring_slot_selected(index: int):
	if index < 0 or index >= inventory.ring_capacity:
		return
	_ring_index = index
	_populate_items()

func refresh():
	if visible:
		_rebuild_ring_slots()
		_populate_items()

func _populate_items():
	item_list.clear()
	_listed_items.clear()
	_selected_item = null
	item_name.text = "No item Equipped"
	item_effects.text = ""
	item_description.text = "Select an item to see its details."
	status.text = ""
	equip_button.disabled = true
	unequip_button.disabled = true
	drop_button.disabled = true
	
	match _view:
		View.HATS:
			var worn_hat := inventory.equipment.get(EquipmentSlot.Type.HEAD) as InventoryItem
			for hat: InventoryItem in inventory.hat_collection:
				_add_item_entry(hat, hat == worn_hat)
			unequip_button.disabled = worn_hat == null
			if inventory.hat_collection.is_empty():
				status.text = "No hats collected."
		View.RINGS:
			var worn_ring := inventory.equipped_rings[_ring_index] as InventoryItem
			for ring: InventoryItem in inventory.ring_collection:
				var worn_index := inventory.equipped_rings.find(ring)
				_add_item_entry(ring, worn_index >= 0, worn_index)
			unequip_button.disabled = worn_ring == null
			if inventory.ring_collection.is_empty():
				status.text = "No rings collected."
		View.HAND:
			_show_single_slot(EquipmentSlot.Type.HAND)
		View.SINGLE_SLOT:
			_show_single_slot(_slot_for_part(_part))

func _show_single_slot(slot: EquipmentSlot.Type) -> void:
	var item := inventory.equipment.get(slot, null) as InventoryItem
	if item != null:
		_add_item_entry(item, true)
		drop_button.disabled = false
		unequip_button.disabled = true

func _slot_for_part(part: EquipmentHitTarget.Part) -> EquipmentSlot.Type:
	match part:
		EquipmentHitTarget.Part.CHEST:
			return EquipmentSlot.Type.CHEST
		EquipmentHitTarget.Part.LEGS:
			return EquipmentSlot.Type.LEGS
		EquipmentHitTarget.Part.SHOES:
			return EquipmentSlot.Type.SHOES
		_:
			return EquipmentSlot.Type.NONE

func _add_item_entry(item: InventoryItem, is_equipped: bool, worn_index: int = -1) -> void:
	var text := item.data.item_name
	if _view == View.RINGS:
		if worn_index >= 0:
			text += " (Ring %d)" % (worn_index + 1)
	else:
		if is_equipped:
			text += " (Equipped)"
	var index := item_list.add_item(text, item.data.icon)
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
	item_description.text = data.description
	var bonuses := data.get_effective_stats()
	var lines := PackedStringArray()
	for key in bonuses:
		lines.append("%s %s" % [
			CharacterStats.get_stat_label(StringName(key)),
			CharacterStats.format_signed(float(bonuses[key]))
		])
	item_effects.text = "\n".join(lines) if not lines.is_empty() else "No stat bonuses."
	if _view == View.HATS:
		equip_button.disabled = inventory.equipment[EquipmentSlot.Type.HEAD] == item
		drop_button.disabled = false
	elif _view ==  View.RINGS:
		equip_button.disabled = inventory.equipped_rings[_ring_index] == item
		drop_button.disabled = false

func _on_equip_button_pressed() -> void:
	if _selected_item == null:
		return
	var success := false
	match _view:
		View.HATS:
			success = inventory.equip_hat(_selected_item)
		View.RINGS:
			success = inventory.equip_ring(_selected_item, _ring_index)
		_:
			return
	if not success:
		status.text = "Could not equip this item"
		return
	_populate_items()
	status.text = "Equipment updated."

func _on_unequip_button_pressed() -> void:
	var success := false
	match _view:
		View.HATS:
			success = inventory.unequip_hat()
		View.RINGS:
			success = inventory.unequip_ring(_ring_index)
		View.HAND, View.SINGLE_SLOT:
			var slot := EquipmentSlot.Type.HAND if _view == View.HAND else _slot_for_part(_part)
			var item := inventory.equipment.get(slot, null) as InventoryItem
			if item != null:
				player.drop_item(item)
				success = item != null
	if not success:
		status.text = "Nothing to unequip."
		return
	_populate_items()
	status.text = "Equipment updated."

func _on_drop_button_pressed() -> void:
	if player == null or _selected_item == null:
		return
	player.drop_item(_selected_item)
	_populate_items()
	status.text = "Dropped item."
