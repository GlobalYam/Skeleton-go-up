class_name InventoryPanel
extends Control

## The order the controller's shoulder buttons cycle through while inspecting gear
const PART_ORDER := [
	EquipmentHitTarget.Part.HAND,
	EquipmentHitTarget.Part.OFF_HAND,
	EquipmentHitTarget.Part.HEAD,
	EquipmentHitTarget.Part.CHEST,
	EquipmentHitTarget.Part.LEGS,
	EquipmentHitTarget.Part.SHOES,
]

@onready var player: Player = get_tree().get_first_node_in_group("player") as Player
@onready var model_preview: InventoryModelPreview = %ModelPreview
@onready var equipment_panel: EquipmentPanel = %SelectedGearStats
@onready var stats_panel: PlayerStatsPanel = %Stats
@onready var controller_hints: HBoxContainer = %ControllerHints

var inventory: InventoryManager
var _part_index := 0

func _ready() -> void:
	if player != null and not player.is_node_ready():
		await player.ready
	if player == null:
		push_error("InvetoryPanel: no player in the player group")
		return
	
	inventory = player.inventory_manager
	model_preview.set_inventory(inventory)
	model_preview.equipment_part_selected.connect(_on_equipment_part_selected)
	equipment_panel.bind_player(player)
	equipment_panel.item_list.focus_mode = Control.FOCUS_ALL
	equipment_panel.live_models_toggled.connect(_on_live_models_toggled)
	equipment_panel.item_dropped.connect(_on_equipment_dropped)
	stats_panel.bind_player(player)
	inventory.stats_changed.connect(_on_inventory_changed)
	visibility_changed.connect(_on_visibility_changed)
	InputManager.device_changed.connect(_on_device_changed)
	_build_controller_hints()
	_update_controller_hints()
	_sync_live_model_toggle()
	_refresh_panels()

func _on_live_models_toggled(enabled: bool) -> void:
	model_preview.set_live_equipment_enabled(enabled)

func _sync_live_model_toggle() -> void:
	if player == null or player.equipment_visuals == null:
		return
	model_preview.set_live_equipment_enabled(
		player.equipment_visuals.live_visuals_enabled)


func _on_inventory_changed():
	call_deferred("_refresh_panels")

func _on_visibility_changed():
	if is_visible_in_tree():
		model_preview.set_active(true)
		_build_controller_hints()
		_update_controller_hints()
		_sync_live_model_toggle()
		_refresh_panels()
		_focus_equipment()
	else:
		# Do not keep a stale selection/hover while the screen is closed.
		model_preview.set_active(false)
		_update_controller_hints()
		get_viewport().gui_release_focus()

func _refresh_panels():
	if inventory == null:
		return
	model_preview.refresh_visuals()
	equipment_panel.refresh()
	stats_panel.refresh()

func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("inventory_part_prev"):
		_cycle_part(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("inventory_part_next"):
		_cycle_part(1)
		get_viewport().set_input_as_handled()
	elif InputManager.using_controller and event.is_action_pressed("ui_accept"):
		# When focus is on a real button the GUI handles A first, so this only
		# fires while the item list is focused.
		if equipment_panel.drop_selected():
			get_viewport().set_input_as_handled()

func _on_equipment_dropped() -> void:
	equipment_panel.item_list.grab_focus.call_deferred()

func _cycle_part(step: int) -> void:
	_part_index = wrapi(_part_index + step, 0, PART_ORDER.size())
	@warning_ignore("int_as_enum_without_cast")
	var part: EquipmentHitTarget.Part = PART_ORDER[_part_index]
	model_preview.select_part(part)
	equipment_panel.open_for_part(part, false, -1)
	_focus_equipment()

func _on_equipment_part_selected(
	part: EquipmentHitTarget.Part,
	open_ring_menu: bool,
	preferred_ring_index: int
) -> void:
	var index := PART_ORDER.find(part)
	if index >= 0:
		_part_index = index
	equipment_panel.open_for_part(part, open_ring_menu, preferred_ring_index)

## Called by GameUI when the inventory opens with a controller
func focus_first() -> void:
	_focus_equipment()

func _focus_equipment() -> void:
	if not is_visible_in_tree() or not InputManager.using_controller:
		return
	# Never pull focus back after the player has already started navigating
	# within the inventory.
	var focus := get_viewport().gui_get_focus_owner()
	if focus != null and is_ancestor_of(focus):
		return
	equipment_panel.item_list.grab_focus.call_deferred()

func _on_device_changed(_device: int) -> void:
	_build_controller_hints()
	_update_controller_hints()
	if is_visible_in_tree():
		if InputManager.using_controller:
			_focus_equipment()
		else:
			get_viewport().gui_release_focus()

func _update_controller_hints() -> void:
	if controller_hints != null:
		controller_hints.visible = InputManager.using_controller and is_visible_in_tree()

func _build_controller_hints() -> void:
	if controller_hints == null:
		return
	for child in controller_hints.get_children():
		controller_hints.remove_child(child)
		child.queue_free()
	if not InputManager.using_controller:
		return

	_add_controller_hint([InputManager.get_right_stick_icon()], "Rotate")
	_add_controller_hint([
		InputManager.get_action_icon(&"inventory_part_prev"),
		InputManager.get_action_icon(&"inventory_part_next"),
	], "Body part")
	_add_controller_hint([InputManager.get_action_icon(&"ui_accept")], "Drop")
	_add_controller_hint([InputManager.get_action_icon(&"ui_cancel")], "Close")

func _add_controller_hint(icons: Array, text: String) -> void:
	var group := HBoxContainer.new()
	group.add_theme_constant_override("separation", 3)
	for texture in icons:
		if texture == null:
			continue
		var icon := TextureRect.new()
		icon.texture = texture
		icon.custom_minimum_size = Vector2(28, 28)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		group.add_child(icon)
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	group.add_child(label)
	controller_hints.add_child(group)
