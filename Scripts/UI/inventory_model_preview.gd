class_name InventoryModelPreview
extends SubViewportContainer

signal equipment_part_selected(
	part: EquipmentHitTarget.Part,
	open_ring_menu: bool,
	preferred_ring_index: int,
)

const PREVIEW_PICK_MASK := 1
const RAY_LENGHT := 100.0

@export var model_scene: PackedScene = preload("res://Scenes/Characters/Player/player_model.tscn")
@export var rotation_sensitivity := 0.01

@export var bracket_color := Color(1.0, 0.0, 0.0, 1.0)
@export var bracket_shadow := Color(0.0, 0.0, 0.0, 0.85)
@export var bracket_line_width := 3.0
@export var bracket_corner_length := 24.0
@export var bracket_padding := 10.0

@onready var preview_viewport: SubViewport = %PreviewViewport
@onready var preview_pivot: Node3D = %PreviewPivot
@onready var preview_camera: Camera3D = %PreviewCamera

var _inventory: InventoryManager
var _preview_model: Node3D
var _visuals: EquipmentVisuals
var _hit_targets: Array[EquipmentHitTarget] = []
var _selected_target: EquipmentHitTarget
var _dragging := false

func _ready() -> void:
	stretch = true
	preview_viewport.size_2d_override = Vector2i.ZERO
	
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
	

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_dragging = false

func set_inventory(inventory: InventoryManager) -> void:
	_inventory = inventory
	_refresh_visuals()

func refresh_visuals() -> void:
	_refresh_visuals()

func _refresh_visuals() -> void:
	if _visuals != null and _inventory != null:
		_visuals.refresh_from_inventory(_inventory)

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var mouse_event := make_input_local(event) as InputEventMouse
	if mouse_event == null:
		return
	
	if mouse_event is InputEventMouseButton:
		var button := mouse_event as InputEventMouseButton
		var inside := Rect2(Vector2.ZERO, size).has_point(button.position)
		if button.button_index == MOUSE_BUTTON_RIGHT:
			if button.pressed and not inside:
				return
			_dragging = event.pressed
			get_viewport().set_input_as_handled()
		elif button.button_index == MOUSE_BUTTON_LEFT and button.pressed:
			if not inside:
				return
			_pick_equipment_part(button.position)
			get_viewport().set_input_as_handled()
	elif mouse_event is InputEventMouseMotion and _dragging:
		var motion := mouse_event as InputEventMouseMotion
		
		preview_pivot.rotate_y(motion.relative.x * rotation_sensitivity)
		queue_redraw()
		get_viewport().set_input_as_handled()

func _container_to_viewport(container_position: Vector2) -> Vector2:
	var viewport_size := Vector2(preview_viewport.size)
	if size.x <= 0.0 or size.y <= 0.0:
		return container_position
	return container_position * (viewport_size / size)

func _pick_equipment_part(container_position: Vector2) -> void:
	var world := preview_viewport.find_world_3d()
	if world == null:
		push_warning("InventoryModelPreview: no 3D world in the preview viewport")
		return
	
	var mouse := _container_to_viewport(container_position)
	var origin := preview_camera.project_ray_origin(mouse)
	var direction := preview_camera.project_ray_normal(mouse)
	var query := PhysicsRayQueryParameters3D.create(
		origin, origin + direction * RAY_LENGHT, PREVIEW_PICK_MASK
	)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit := world.direct_space_state.intersect_ray(query)
	var target := hit.get("collider") as EquipmentHitTarget
	_set_selected_target(target)
	if target != null:
		equipment_part_selected.emit(
			target.part,
			target.open_ring_menu,
			target.preferred_ring_index
		)

func _set_selected_target(selected: EquipmentHitTarget) -> void:
	_selected_target = selected
	for target in _hit_targets:
		if is_instance_valid(target) and target.selection_marker != null:
			target.selection_marker.visible = target == selected
	queue_redraw()

func _draw() -> void:
	if _selected_target == null or not is_instance_valid(_selected_target):
		return
	var viewport_size := Vector2(preview_viewport.size)
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var rect := _selection_screen_rect()
	if rect.size.x <= 1.0 or rect.size.y <= 1.0:
		return

	# All drawing below is in viewport pixels; map that onto the container.
	draw_set_transform(Vector2.ZERO, 0.0, size / viewport_size)
	var length := minf(bracket_corner_length, minf(rect.size.x, rect.size.y) * 0.45)
	_draw_corner(rect.position, Vector2.RIGHT, Vector2.DOWN, length)
	_draw_corner(Vector2(rect.end.x, rect.position.y), Vector2.LEFT, Vector2.DOWN, length)
	_draw_corner(rect.end, Vector2.LEFT, Vector2.UP, length)
	_draw_corner(Vector2(rect.position.x, rect.end.y), Vector2.RIGHT, Vector2.UP, length)

func _draw_corner(corner: Vector2, horizontal: Vector2, vertical: Vector2, length: float) -> void:
	draw_line(corner, corner + horizontal * length, bracket_shadow,
		bracket_line_width + 2.0, true)
	draw_line(corner, corner + vertical * length, bracket_shadow,
		bracket_line_width + 2.0, true)
	draw_line(corner, corner + horizontal * length, bracket_color,
		bracket_line_width, true)
	draw_line(corner, corner + vertical * length, bracket_color,
		bracket_line_width, true)

## Shoes are one slot, so both boots are framed inside one bracket like the
## reference sketch. Every other part frames only the clicked target.
func _selection_targets() -> Array[EquipmentHitTarget]:
	var targets: Array[EquipmentHitTarget] = []
	if _selected_target == null:
		return targets
	if _selected_target.part != EquipmentHitTarget.Part.SHOES:
		targets.append(_selected_target)
		return targets
	for target in _hit_targets:
		if target.part == EquipmentHitTarget.Part.SHOES:
			targets.append(target)
	return targets

func _selection_screen_rect() -> Rect2:
	var rect := Rect2()
	var first := true
	for target in _selection_targets():
		var target_rect := _target_screen_rect(target)
		if target_rect.size.x <= 0.0 or target_rect.size.y <= 0.0:
			continue
		if first:
			rect = target_rect
			first = false
		else:
			rect = rect.merge(target_rect)
	return rect

func _target_screen_rect(target: EquipmentHitTarget) -> Rect2:
	var shape_node := target.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape_node == null or shape_node.shape == null:
		return Rect2()
	var extents := _shape_extents(shape_node.shape)
	var shape_transform := shape_node.global_transform
	var min_point := Vector2(INF, INF)
	var max_point := Vector2(-INF, -INF)
	for i in 8:
		var corner := Vector3(
			extents.x * (1.0 if (i & 1) != 0 else -1.0),
			extents.y * (1.0 if (i & 2) != 0 else -1.0),
			extents.z * (1.0 if (i & 4) != 0 else -1.0)
		)
		var world_point := shape_transform * corner
		if preview_camera.is_position_behind(world_point):
			return Rect2()
		var screen_point := preview_camera.unproject_position(world_point)
		min_point = min_point.min(screen_point)
		max_point = max_point.max(screen_point)
	return Rect2(min_point, max_point - min_point).grow(bracket_padding)

func _shape_extents(shape: Shape3D) -> Vector3:
	if shape is CapsuleShape3D:
		return Vector3(shape.radius, shape.height * 0.5, shape.radius)
	if shape is SphereShape3D:
		return Vector3.ONE * shape.radius
	if shape is BoxShape3D:
		return shape.size * 0.5
	if shape is CylinderShape3D:
		return Vector3(shape.radius, shape.height * 0.5, shape.radius)
	return Vector3.ONE * 0.25
