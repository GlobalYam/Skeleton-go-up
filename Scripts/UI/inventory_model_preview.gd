class_name InventoryModelPreview
extends SubViewportContainer

signal equipment_part_selected(
	part: EquipmentHitTarget.Part,
	open_ring_menu: bool,
	preferred_ring_index: int,
)

const PREVIEW_PICK_MASK := 1
const RAY_LENGTH := 100.0

@export var model_scene: PackedScene = preload("res://Scenes/Characters/Player/player_model.tscn")
@export var rotation_sensitivity := 0.01
## Radians per second the preview turns while the controller's right stick is held
@export var controller_rotation_speed := 2.5
@export var controller_rotation_deadzone := 0.2

@export_group("Selection highlight")
@export var hover_color := Color(0.35, 0.85, 1.0, 1.0)
@export var selected_color := Color(0.0, 0.0, 0.0, 1.0)
## Dark edge under the coloured hover brackets.
@export var hover_shadow_color := Color(0.0, 0.0, 0.0, 0.65)
## Light edge under the black selected brackets. Alpha 0 leaves pure black.
@export var selected_shadow_color := Color(1.0, 1.0, 1.0, 0.30)
@export var bracket_line_width := 3.0
@export var selected_line_width := 4.0
@export var bracket_corner_length := 24.0
@export var bracket_padding := 10.0

## The preview reaches up past its box to the top of the screen, so a tall hat stack spills
## over the UI instead of being cut off (wanted: it shows the player is breaking the game). The
## camera follows, so the model keeps its size and place in the box
@export var reach_screen_top := true

@onready var preview_viewport: SubViewport = %PreviewViewport
@onready var preview_pivot: Node3D = %PreviewPivot
@onready var preview_camera: Camera3D = %PreviewCamera

var _inventory: InventoryManager
var _preview_model: Node3D
var _visuals: EquipmentVisuals
var _hit_targets: Array[EquipmentHitTarget] = []
var _selected_target: EquipmentHitTarget
var _hover_target: EquipmentHitTarget
var _dragging := false
var _active := true
## How far the preview reaches above its box, in this control's units
var _overhang := 0.0
var _box_top_on_screen := NAN
var _camera_size := 0.0
var _camera_height := 0.0


func _ready() -> void:
	stretch = true
	preview_viewport.size_2d_override = Vector2i.ZERO
	_camera_size = preview_camera.size
	_camera_height = preview_camera.position.y
	get_parent_control().resized.connect(_reach_screen_top)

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
	elif what == NOTIFICATION_MOUSE_EXIT:
		_set_hover_target(null)


func _process(delta: float) -> void:
	# The box can move without resizing (the panel's layout or opening animation)
	if is_visible_in_tree() and _box_top_screen_y() != _box_top_on_screen:
		_reach_screen_top()
	if not _active or not is_visible_in_tree() or not InputManager.using_controller:
		return
	var axis := Input.get_axis("aim_left", "aim_right")
	if absf(axis) <= controller_rotation_deadzone:
		return
	preview_pivot.rotate_y(axis * controller_rotation_speed * delta)
	queue_redraw()


func set_inventory(inventory: InventoryManager) -> void:
	_inventory = inventory
	_refresh_visuals()


func refresh_visuals() -> void:
	_refresh_visuals()


func _refresh_visuals() -> void:
	if _visuals != null and _inventory != null:
		_visuals.refresh_from_inventory(_inventory)


## Used by InventoryPanel while the screen is hidden, so no stale selection or
## hover survives until the next open.
func set_active(value: bool) -> void:
	_active = value
	if not _active:
		clear_selection()
	else:
		mouse_default_cursor_shape = Control.CURSOR_ARROW


func clear_selection() -> void:
	_set_selected_target(null)
	_set_hover_target(null)


## Highlights and selects a body part without a mouse click. Used by controller
## shoulder-button part cycling in the inventory.
func select_part(part: EquipmentHitTarget.Part) -> void:
	_set_hover_target(null)
	for target in _hit_targets:
		if is_instance_valid(target) and target.part == part:
			_set_selected_target(target)
			return


## Mirrors the live player's equipment-model toggle on the preview model.
func set_live_equipment_enabled(enabled: bool) -> void:
	if _visuals != null:
		_visuals.set_live_visuals_enabled(enabled)


func _input(event: InputEvent) -> void:
	# A hidden preview must never consume input: the shop and chest modals are
	# full-screen and overlap this control's stale rectangle. An inactive preview
	# must not consume input either when an overlay covers it.
	if not _active or not is_visible_in_tree():
		return

	var mouse_event := make_input_local(event) as InputEventMouse
	if mouse_event == null:
		return

	if mouse_event is InputEventMouseButton:
		var button := mouse_event as InputEventMouseButton
		var inside := _box_rect().has_point(button.position)
		if button.button_index == MOUSE_BUTTON_RIGHT:
			# A release outside the column still has to stop the drag.
			if button.pressed and not inside:
				return
			_dragging = button.pressed
			get_viewport().set_input_as_handled()
		elif button.button_index == MOUSE_BUTTON_LEFT and button.pressed:
			if not inside:
				return
			_pick_equipment_part(button.position)
			get_viewport().set_input_as_handled()
	elif mouse_event is InputEventMouseMotion:
		var motion := mouse_event as InputEventMouseMotion
		if _dragging:
			# Horizontal yaw only. Never rotate on left click or left drag.
			preview_pivot.rotate_y(motion.relative.x * rotation_sensitivity)
			queue_redraw()
			get_viewport().set_input_as_handled()
		else:
			# Hover must update whenever the pointer moves without a right drag.
			_update_hover(motion.position)


## The box the preview was laid out in, in this control's coordinates. Clicks and hover above it
## are ignored, so the part that reaches up the screen only shows the model
func _box_rect() -> Rect2:
	return Rect2(0.0, _overhang, size.x, size.y - _overhang)


func _box_top_screen_y() -> float:
	return get_parent_control().get_global_transform_with_canvas().origin.y


## Stretches this control from its box up to the top of the screen and widens the camera's view
## by the same amount, upwards, so the model stays where it was in the box
func _reach_screen_top() -> void:
	var box := get_parent_control()
	_box_top_on_screen = _box_top_screen_y()
	var screen_top := box.get_global_transform_with_canvas().affine_inverse() * Vector2.ZERO
	var overhang := maxf(-screen_top.y, 0.0) if reach_screen_top else 0.0
	_overhang = overhang
	offset_top = -overhang
	var box_height := box.size.y
	if box_height <= 0.0:
		return
	# The camera is orthographic and keeps its height: size is the view's height in metres
	var metres_per_unit := _camera_size / box_height
	preview_camera.size = _camera_size + overhang * metres_per_unit
	preview_camera.position.y = _camera_height + overhang * 0.5 * metres_per_unit
	queue_redraw()


## A click arrives in SubViewportContainer-local coordinates. With stretch on,
## this is 1:1 with the SubViewport, but scaling keeps it correct otherwise.
func _container_to_viewport(container_position: Vector2) -> Vector2:
	var viewport_size := Vector2(preview_viewport.size)
	if size.x <= 0.0 or size.y <= 0.0:
		return container_position
	return container_position * (viewport_size / size)


func _raycast_target(container_position: Vector2) -> EquipmentHitTarget:
	# Viewport.world_3d is null unless a World3D was assigned manually.
	var world := preview_viewport.find_world_3d()
	if world == null:
		return null

	var mouse := _container_to_viewport(container_position)
	var origin := preview_camera.project_ray_origin(mouse)
	var direction := preview_camera.project_ray_normal(mouse)
	var query := PhysicsRayQueryParameters3D.create(
		origin, origin + direction * RAY_LENGTH, PREVIEW_PICK_MASK
	)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit := world.direct_space_state.intersect_ray(query)
	return hit.get("collider") as EquipmentHitTarget


func _pick_equipment_part(container_position: Vector2) -> void:
	var target := _raycast_target(container_position)
	_set_selected_target(target)
	if target != null:
		equipment_part_selected.emit(
			target.part,
			target.open_ring_menu,
			target.preferred_ring_index
		)


func _update_hover(container_position: Vector2) -> void:
	if not _box_rect().has_point(container_position):
		_set_hover_target(null)
		return
	_set_hover_target(_raycast_target(container_position))


func _set_hover_target(target: EquipmentHitTarget) -> void:
	if _hover_target == target:
		return
	_hover_target = target
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND \
		if _hover_target != null else Control.CURSOR_ARROW
	queue_redraw()


func _set_selected_target(selected: EquipmentHitTarget) -> void:
	_selected_target = selected
	for target in _hit_targets:
		if is_instance_valid(target) and target.selection_marker != null:
			target.selection_marker.visible = target == selected
	queue_redraw()


func _draw() -> void:
	if not _active:
		return
	var viewport_size := Vector2(preview_viewport.size)
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	draw_set_transform(Vector2.ZERO, 0.0, size / viewport_size)

	if _hover_target != null and _hover_target != _selected_target:
		var hover_rect := _target_screen_rect(_hover_target)
		if _valid_rect(hover_rect):
			_draw_corners(
				hover_rect,
				hover_color,
				bracket_line_width,
				hover_shadow_color
			)

	if _selected_target != null and is_instance_valid(_selected_target):
		var rect := _selection_screen_rect()
		if _valid_rect(rect):
			# Reference style: a broken box made of corner brackets only. No full
			# rectangle and no filled halo.
			_draw_corners(
				rect,
				selected_color,
				selected_line_width,
				selected_shadow_color
			)


func _valid_rect(rect: Rect2) -> bool:
	return rect.size.x > 1.0 and rect.size.y > 1.0


func _draw_corners(
	rect: Rect2,
	color: Color,
	width: float,
	shadow: Color
) -> void:
	var length := minf(
		bracket_corner_length,
		minf(rect.size.x, rect.size.y) * 0.45
	)
	_draw_corner(rect.position, Vector2.RIGHT, Vector2.DOWN,
		length, color, width, shadow)
	_draw_corner(Vector2(rect.end.x, rect.position.y), Vector2.LEFT,
		Vector2.DOWN, length, color, width, shadow)
	_draw_corner(rect.end, Vector2.LEFT, Vector2.UP,
		length, color, width, shadow)
	_draw_corner(Vector2(rect.position.x, rect.end.y), Vector2.RIGHT,
		Vector2.UP, length, color, width, shadow)


func _draw_corner(
	corner: Vector2,
	horizontal: Vector2,
	vertical: Vector2,
	length: float,
	color: Color,
	width: float,
	shadow: Color
) -> void:
	draw_line(corner, corner + horizontal * length,
		shadow, width + 2.0, true)
	draw_line(corner, corner + vertical * length,
		shadow, width + 2.0, true)
	draw_line(corner, corner + horizontal * length, color, width, true)
	draw_line(corner, corner + vertical * length, color, width, true)


## Shoes use one equip slot, so if more than one SHOES target exists they are
## framed together. The current model has one capsule on SocketLegLeft.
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
		if not _valid_rect(target_rect):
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
