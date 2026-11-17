class_name InventoryPanel
extends Control

@onready var player: Player = get_tree().get_first_node_in_group("player") as Player
@onready var model_preview: InventoryModelPreview = %ModelPreview
@onready var equipment_panel: EquipmentPanel = %SelectedGearStats
@onready var stats_panel: PlayerStatsPanel = %Stats

var inventory: InventoryManager

func _ready() -> void:
	if player != null and not player.is_node_ready():
		await player.ready
	if player == null:
		push_error("InvetoryPanel: no player in the player group")
		return
	
	inventory = player.inventory_manager
	model_preview.set_inventory(inventory)
	model_preview.equipment_part_selected.connect(equipment_panel.open_for_part)
	equipment_panel.bind_player(player)
	equipment_panel.live_models_toggled.connect(_on_live_models_toggled)
	stats_panel.bind_player(player)
	inventory.stats_changed.connect(_on_inventory_changed)
	visibility_changed.connect(_on_visibility_changed)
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
		_sync_live_model_toggle()
		_refresh_panels()
	else:
		# Do not keep a stale selection/hover while the screen is closed.
		model_preview.set_active(false)

func _refresh_panels():
	if inventory == null:
		return
	model_preview.refresh_visuals()
	equipment_panel.refresh()
	stats_panel.refresh()
