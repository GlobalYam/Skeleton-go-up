class_name InventoryModelPreview
extends SubViewportContainer

signal equipment_part_selected(
	part: EquipmentHitTarget.Part,
	open_ring_menu: bool,
	preferred_ring_index: int,
)

const PREVIEW_PICK_MASK := 1

@export var model_scene: PackedScene = preload("res://Scenes/Characters/Player/player_model.tscn")
@export var rotation_sensitivity := 0.01

@onready var preview_viewport: SubViewport = %PreviewViewport
@onready var preview_pivot: Node3D = %PreviewPivot
@onready var preview_camera: Camera3D = %PreviewCamera

var _inventory: InventoryManager
var _preview_model: Node3D
var _visuals: EquipmentVisuals
var _hit_targets: Array[EquipmentHitTarget] = []
var _dragging := false

func _ready() -> void:
	if model_scene == null:
		push_error("InventoryModelPreview: model_scene is not assigned")
		return
	_preview_model = model_scene.instantiate() as Node3D
	if _preview_model == null:
		push_error("InventoryModelPreview: model scene root must be Node3D")
		return
	preview_pivot.add_child(_preview_model)
	_visuals = _preview_model.find_child("EquipmentVisuals", true, false) as EquipmentVisuals
	for node in _preview_model.find_children("*", "EquipmentHitTarget", true, false):
		var target := node as EquipmentHitTarget
		if target == null:
			continue
		# The preview has its own World3D, so this pick layer cannot hit gameplay.
		target.collision_layer = PREVIEW_PICK_MASK
		target.collision_mask = 0
		_hit_targets.append(target)
	_set_selected_target(null)
	_refresh_visuals()
	

func set_inventory(inventory: InventoryManager) -> void:
	_inventory = inventory
	_refresh_visuals()

func refresh_visuals() -> void:
	_refresh_visuals()

func _refresh_visuals() -> void:
	if _visuals != null and _inventory != null:
		_visuals.refresh_from_inventory(_inventory)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = event.pressed
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_pick_equipment_part()
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		preview_pivot.rotate_y(-event.relative.x * rotation_sensitivity)
		accept_event()

func _pick_equipment_part() -> void:
	if preview_viewport.world_3d == null:
		return
	var mouse := preview_viewport.get_mouse_position()
	var origin := preview_camera.project_ray_origin(mouse)
	var direction := preview_camera.project_ray_normal(mouse)
	var query := PhysicsRayQueryParameters3D.create(
		origin, origin + direction * 100.0, PREVIEW_PICK_MASK
	)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit := preview_viewport.world_3d.direct_space_state.intersect_ray(query)
	var target := hit.get("collider") as EquipmentHitTarget
	_set_selected_target(target)
	if target != null:
		equipment_part_selected.emit(
			target.part,
			target.open_ring_menu,
			target.preferred_ring_index
		)

func _set_selected_target(selected: EquipmentHitTarget) -> void:
	for target in _hit_targets:
		if is_instance_valid(target) and target.selection_marker != null:
			target.selection_marker.visible = target == selected
