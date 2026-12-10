class_name EquipmentVisuals
extends Node

## Shows the equipped items on the player model. How an item is attached depends on its slot:
## - Chest, legs, shoes: rigged items. Their skinned meshes move onto this Skeleton3D and bend
##   with it. A mesh without a rig is fixed to the slot's bone where it was modelled, until its
##   rig is added
## - Head: the bottom hat is fixed to SocketHead where it was modelled, like the other worn items.
##   Each hat above it stands upright on the hat below: its Bottom point on that hat's Top point,
##   with its own Bottom and Top straight above each other, whatever angle the head is at
## - Main hand, off-hand: the placement in the item's visual profile
## Worn items and the bottom hat can also squeeze the body with the model's blend shapes
## (BodyShapes on the item scene's root), so it does not poke through them.
## Item scenes are modelled on a copy of Skelly, so they are brought into this skeleton the same
## way Skelly.glb brings in its own skeleton. The scale of the player model does not matter

## Toggles the item visuals on the live player. When this is off, the static placeholders in
## player_model.tscn are shown instead.
@export var live_visuals_enabled := true
## The rig every wearable is modelled on. Only where its Skeleton3D sits in the scene is read
@export var reference_rig: PackedScene = preload("res://Assets/Skeleton/Skelly.glb")

## The bone a rigged slot's item is fixed to while it has no rig. Shoes have no single bone
const RIGID_FALLBACK_SOCKETS: Dictionary[EquipmentSlot.Type, StringName] = {
	EquipmentSlot.Type.CHEST: &"SocketChest",
	EquipmentSlot.Type.LEGS: &"SocketWaist",
	EquipmentSlot.Type.SHOES: &"",
}

var _skeleton: Skeleton3D
var _sockets: Dictionary[StringName, BoneAttachment3D] = {}
## Not used since 2026-12-02 (hats sit where they were modelled); the node is kept for later
var _hat_point: Node3D
## Item scene space -> skeleton space
var _skeleton_from_authoring := Transform3D.IDENTITY
var _live_visuals: Array[Node3D] = []
## The drawn hat stack, bottom to top, and the items they show. Kept between refreshes so only
## hats that changed are rebuilt
var _hat_visuals: Array[Node3D] = []
var _hat_items: Array[InventoryItem] = []
## Each drawn hat's Bottom and Top points in its own space
var _hat_bottoms: Array[Vector3] = []
var _hat_tops: Array[Vector3] = []
var _head_bone := -1
## The player model's up, in skeleton space
var _upright := Vector3.UP
var _placeholder_nodes: Array[Node3D] = []
## The skeleton's own meshes that have blend shapes (the body), found before any item is added
var _body_meshes: Array[MeshInstance3D] = []
## The highest value each blend shape is asked for by the items drawn this refresh
var _shape_weights: Dictionary[StringName, float] = {}
var _last_inventory: InventoryManager

func _ready() -> void:
	_skeleton = get_parent() as Skeleton3D
	if _skeleton == null:
		push_warning("EquipmentVisuals must be a direct child of Skeleton3D")
		return

	for child in _skeleton.get_children():
		if child is BoneAttachment3D and String(child.name).begins_with("Socket"):
			_sockets[StringName(child.name)] = child
	var head := _sockets.get(&"SocketHead") as BoneAttachment3D
	if head != null:
		_hat_point = head.get_node_or_null("HatPoint") as Node3D
		_head_bone = _skeleton.find_bone(head.bone_name)
	_skeleton_from_authoring = _read_skeleton_from_authoring()
	var model_root := _find_model_root(_skeleton)
	if model_root != null:
		_upright = (transform_in(_skeleton, model_root).basis.inverse() * Vector3.UP).normalized()
	_skeleton.skeleton_updated.connect(_stand_hats_upright)

	for child in _skeleton.get_children():
		var mesh := child as MeshInstance3D
		if mesh != null and mesh.mesh != null and mesh.mesh.get_blend_shape_count() > 0:
			_body_meshes.append(mesh)

	for node in _skeleton.find_children("*", "Node3D", true, false):
		if node.is_in_group("equipment_placeholder"):
			_placeholder_nodes.append(node as Node3D)
	_update_placeholder_visibility()

func set_live_visuals_enabled(enabled: bool) -> void:
	if live_visuals_enabled == enabled:
		return
	live_visuals_enabled = enabled
	_update_placeholder_visibility()
	if _last_inventory != null:
		refresh_from_inventory(_last_inventory)

func _update_placeholder_visibility() -> void:
	for node in _placeholder_nodes:
		if is_instance_valid(node):
			node.visible = not live_visuals_enabled

func refresh_from_inventory(inventory: InventoryManager) -> void:
	_last_inventory = inventory
	_clear_visuals()
	_update_placeholder_visibility()
	_shape_weights.clear()
	if not live_visuals_enabled or inventory == null or _skeleton == null:
		_keep_hats(0)
		_apply_body_shapes()
		return

	for slot: EquipmentSlot.Type in inventory.equipment:
		if slot == EquipmentSlot.Type.RING_1 or slot == EquipmentSlot.Type.RING_2:
			continue
		var item := inventory.get_equipped_item(slot)
		if item == null or not item.is_valid():
			continue
		_spawn_item(item, slot)
	_refresh_hats(inventory.hats)
	# Only the bottom hat touches the head; the hats stacked on it do not squeeze the body
	if not _hat_visuals.is_empty():
		_take_body_shapes(_hat_visuals[0])
	_apply_body_shapes()

func _spawn_item(item: InventoryItem, slot: EquipmentSlot.Type) -> void:
	var data := item.data as EquipmentData
	if data == null:
		return
	var scene: PackedScene = data.model
	if data.visual_profile != null and data.visual_profile.visual_scene != null:
		scene = data.visual_profile.visual_scene
	if scene == null:
		push_warning("No wearable model for %s" % data.item_name)
		return

	match slot:
		EquipmentSlot.Type.HAND, EquipmentSlot.Type.OFF_HAND:
			_add_held(scene, data, slot)
		_:
			if RIGID_FALLBACK_SOCKETS.has(slot):
				_add_worn(scene, data, slot)

## Rigged slots. Skinned meshes go onto the player's skeleton; anything left is fixed to the
## slot's bone in the place it was modelled
func _add_worn(scene: PackedScene, data: EquipmentData, slot: EquipmentSlot.Type) -> void:
	var visual := _instantiate_cosmetic(scene)
	if visual == null:
		return
	_take_body_shapes(visual)

	var has_rigid_mesh := false
	for node in visual.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.skin == null:
			has_rigid_mesh = true
			continue
		mesh.owner = null
		mesh.get_parent().remove_child(mesh)
		_skeleton.add_child(mesh)
		mesh.transform = Transform3D.IDENTITY
		mesh.skeleton = mesh.get_path_to(_skeleton)
		_live_visuals.append(mesh)

	if not has_rigid_mesh:
		visual.free()
		return

	var socket := _sockets.get(RIGID_FALLBACK_SOCKETS[slot]) as BoneAttachment3D
	if socket == null:
		push_warning("%s has no rig and no bone to fall back on" % data.item_name)
		visual.free()
		return
	visual.transform = _authoring_to_socket(socket)
	socket.add_child(visual)
	_live_visuals.append(visual)

## Keeps the drawn hats that still match the bottom of the stack and builds the rest on top
func _refresh_hats(hats: Array[InventoryItem]) -> void:
	var kept := 0
	while kept < hats.size() and kept < _hat_items.size() and hats[kept] == _hat_items[kept] \
			and is_instance_valid(_hat_visuals[kept]):
		kept += 1
	_keep_hats(kept)
	for i in range(kept, hats.size()):
		if not hats[i].is_valid() or not _add_hat(hats[i]):
			break
	_stand_hats_upright()

## Frees every drawn hat above the first `count`
func _keep_hats(count: int) -> void:
	while _hat_visuals.size() > count:
		var hat: Node3D = _hat_visuals.pop_back()
		_hat_items.pop_back()
		_hat_bottoms.pop_back()
		_hat_tops.pop_back()
		if is_instance_valid(hat):
			if hat.get_parent() != null:
				hat.get_parent().remove_child(hat)
			hat.queue_free()

## The bottom hat sits where it was modelled on the head. The hats above it go on the skeleton
## and are placed by _stand_hats_upright. False if the hat could not be drawn
func _add_hat(item: InventoryItem) -> bool:
	var data := item.data as EquipmentData
	if data == null:
		return false
	var scene: PackedScene = data.model
	if data.visual_profile != null and data.visual_profile.visual_scene != null:
		scene = data.visual_profile.visual_scene
	if scene == null:
		push_warning("No wearable model for %s" % data.item_name)
		return false
	var head := _sockets.get(&"SocketHead") as BoneAttachment3D
	if head == null:
		push_warning("No SocketHead for %s" % data.item_name)
		return false
	var hat := _instantiate_cosmetic(scene)
	if hat == null:
		return false

	if _hat_visuals.is_empty():
		hat.transform = _authoring_to_socket(head)
		head.add_child(hat)
	else:
		_skeleton.add_child(hat)
	_hat_visuals.append(hat)
	_hat_items.append(item)
	_hat_bottoms.append(_hat_bottom(hat))
	_hat_tops.append(_hat_top(hat))
	return true

## Runs whenever the skeleton's pose changes. Works in skeleton space from the head bone's pose,
## so it does not wait for SocketHead to catch up. Every hat above the bottom one gets the bottom
## hat's turn and size, tipped so its up is the player model's up, and its Bottom point is put on
## the Top point of the hat below
func _stand_hats_upright() -> void:
	if _hat_visuals.size() < 2 or _head_bone < 0:
		return
	var below := _skeleton.get_bone_global_pose(_head_bone) * _hat_visuals[0].transform
	var tip := Quaternion(below.basis.y.normalized(), _upright)
	var upright := Basis(tip) * below.basis
	for i in range(1, _hat_visuals.size()):
		var top := below * _hat_tops[i - 1]
		var placed := Transform3D(upright, top - upright * _hat_bottoms[i])
		_hat_visuals[i].transform = placed
		below = placed

## Adds an item scene's BodyShapes sliders to this refresh, keeping the highest value per shape
func _take_body_shapes(visual: Node3D) -> void:
	var shapes := visual as BodyShapes
	if shapes == null:
		return
	for shape: StringName in BodyShapes.SHAPES:
		var weight: float = shapes.get(BodyShapes.SHAPES[shape])
		_shape_weights[shape] = maxf(_shape_weights.get(shape, 0.0), weight)

## Sets every blend shape on the body: what the drawn items asked for, the rest back to 0
func _apply_body_shapes() -> void:
	for body in _body_meshes:
		if not is_instance_valid(body):
			continue
		for shape: StringName in BodyShapes.SHAPES:
			var index := body.find_blend_shape_by_name(shape)
			if index >= 0:
				body.set_blend_shape_value(index, _shape_weights.get(shape, 0.0))

## Held items keep their hand-tuned placements from the visual profile
func _add_held(scene: PackedScene, data: EquipmentData, slot: EquipmentSlot.Type) -> void:
	if data.visual_profile == null:
		push_warning("No equipment visual profile for %s" % data.item_name)
		return
	var matched := false
	for placement: EquipmentVisualPlacement in data.visual_profile.placements:
		if placement.ring_index != -1 or placement.equipment_slot != slot:
			continue
		matched = true
		_add_visual(
			scene,
			placement.socket_name,
			placement.local_transform,
			placement.visual_scale,
			placement.auto_center,
			placement.world_offset
		)
	if not matched:
		push_warning("No visual placement for %s" % data.item_name)

func _add_visual(
	scene: PackedScene,
	socket_name: StringName,
	local_transform: Transform3D,
	visual_scale: float,
	auto_center: bool,
	world_offset: Vector3
) -> void:
	var socket := _sockets.get(socket_name) as BoneAttachment3D
	if socket == null:
		push_warning("Equipment socket not found: %s" % socket_name)
		return

	var visual := _instantiate_cosmetic(scene)
	if visual == null:
		return

	visual.transform = local_transform
	visual.scale = visual.scale * visual_scale
	socket.add_child(visual)

	if auto_center:
		var bounds := _mesh_bounds_in_socket(visual, socket)
		if bounds.size.length_squared() > 0.0:
			visual.position -= bounds.get_center()

	if not world_offset.is_zero_approx():
		visual.position += _model_offset_to_socket(socket, world_offset)

	_live_visuals.append(visual)

## A wearable is cosmetic. Pickup scenes may contain HitboxComponent or other gameplay areas;
## never let those run as equipment.
func _instantiate_cosmetic(scene: PackedScene) -> Node3D:
	var visual := scene.instantiate() as Node3D
	if visual == null:
		push_warning("Wearable scene root must be Node3D: %s" % scene.resource_path)
		return null
	for node in visual.find_children("*", "CollisionObject3D", true, false):
		node.get_parent().remove_child(node)
		node.free()
	return visual

## Where a scene modelled on the reference rig goes, in a socket's space, at the rest pose
func _authoring_to_socket(socket: BoneAttachment3D) -> Transform3D:
	var rest := _skeleton.get_bone_global_rest(_skeleton.find_bone(socket.bone_name))
	return rest.affine_inverse() * _skeleton_from_authoring

## Where the next hat sits on this one, in the hat's own space. Without a Top point: the middle
## of its highest side
func _hat_top(hat: Node3D) -> Vector3:
	var marker := hat.find_child("Top", true, false) as Node3D
	if marker != null:
		return transform_in(marker, hat).origin
	var bounds := authored_bounds(hat)
	return Vector3(bounds.get_center().x, bounds.end.y, bounds.get_center().z)

func _hat_bottom(hat: Node3D) -> Vector3:
	var marker := hat.find_child("Bottom", true, false) as Node3D
	if marker != null:
		return transform_in(marker, hat).origin
	var bounds := authored_bounds(hat)
	return Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)

## The reference rig's skeleton sits under a scaled, turned root (Blender's units and Z-up).
## Item scenes are in that root's space, so its inverse brings them into skeleton space
func _read_skeleton_from_authoring() -> Transform3D:
	if reference_rig == null:
		push_warning("EquipmentVisuals has no reference rig")
		return Transform3D.IDENTITY
	var rig := reference_rig.instantiate()
	var skeletons := rig.find_children("*", "Skeleton3D", true, false)
	var result := Transform3D.IDENTITY
	if skeletons.is_empty():
		push_warning("Reference rig has no Skeleton3D")
	else:
		result = transform_in(skeletons[0], rig).affine_inverse()
	rig.free()
	return result

## A node's transform relative to an ancestor, without needing the scene tree
static func transform_in(node: Node, root: Node) -> Transform3D:
	var result := Transform3D.IDENTITY
	var current := node
	while current != null and current != root:
		if current is Node3D:
			result = (current as Node3D).transform * result
		current = current.get_parent()
	return result

## Bounds of every mesh in an item scene, in the scene root's space. A skinned mesh is drawn
## where it was modelled, so its own AABB is already in that space
static func authored_bounds(root: Node3D) -> AABB:
	var bounds := AABB()
	var first := true
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null:
			continue
		var box := mesh.get_aabb()
		if mesh.skin == null:
			box = transform_in(mesh, root) * box
		bounds = box if first else bounds.merge(box)
		first = false
	return bounds

## How much bigger than its own scene an item is drawn on this character, so a pickup can match.
## Worn items grow with the skeleton (it is 0.017 here, 0.01 on the rig they were modelled on);
## held items also take their placement's scale. 1.0 when the item is not drawn on the body
func drawn_scale(data: ItemData) -> float:
	var equipment := data as EquipmentData
	if equipment == null or _skeleton == null:
		return 1.0
	match equipment.equipment_slot_type:
		EquipmentSlot.Type.HEAD, EquipmentSlot.Type.CHEST, EquipmentSlot.Type.LEGS, \
		EquipmentSlot.Type.SHOES:
			return (_skeleton.global_basis * _skeleton_from_authoring.basis).get_scale().x
		EquipmentSlot.Type.HAND, EquipmentSlot.Type.OFF_HAND:
			if equipment.visual_profile == null:
				return 1.0
			for placement: EquipmentVisualPlacement in equipment.visual_profile.placements:
				if placement.ring_index == -1 \
						and placement.equipment_slot == equipment.equipment_slot_type:
					var socket := _sockets.get(placement.socket_name) as Node3D
					if socket == null:
						return 1.0
					return socket.global_basis.get_scale().x \
						* placement.local_transform.basis.get_scale().x * placement.visual_scale
	return 1.0

## Pickups and reward cards show a model on its own. Worn items are modelled where they sit on
## the body, so this moves their centre onto the model's origin. Held items keep their grip
static func center_wearable(model: Node3D, data: ItemData) -> void:
	var equipment := data as EquipmentData
	if model == null or equipment == null:
		return
	match equipment.equipment_slot_type:
		EquipmentSlot.Type.HEAD, EquipmentSlot.Type.CHEST, EquipmentSlot.Type.LEGS, \
		EquipmentSlot.Type.SHOES:
			var bounds := authored_bounds(model)
			model.position -= model.basis * bounds.get_center()

## Union of every MeshInstance3D AABB expressed in the socket's local space.
func _mesh_bounds_in_socket(visual: Node3D, socket: Node3D) -> AABB:
	var to_socket := socket.global_transform.affine_inverse()
	var bounds := AABB()
	var first := true
	for node in visual.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		var box: AABB = to_socket * (mesh.global_transform * mesh.get_aabb())
		bounds = box if first else bounds.merge(box)
		first = false
	return bounds

## Converts metres in PlayerModel space into socket-local units. The conversion
## cancels both the socket rotation and the skeleton's 0.017 scale.
func _model_offset_to_socket(socket: Node3D, offset: Vector3) -> Vector3:
	var model_root := _find_model_root(socket)
	if model_root == null:
		return Vector3.ZERO
	# PlayerModel's local axes are the ordinary Y-up / Z-forward axes. The
	# Skeleton3D below it has the glTF axis conversion and must not be used here.
	var model_rotation := model_root.global_transform.basis.orthonormalized()
	return socket.global_transform.basis.inverse() * (model_rotation * offset)

func _find_model_root(node: Node3D) -> Node3D:
	var current: Node3D = node
	while current != null:
		if current.name == &"PlayerModel":
			return current
		current = current.get_parent() as Node3D
	return null

## The model's own meshes, such as the body: the skeleton's meshes that are not worn items. The
## player's death hides them and puts the broken skeleton in their place
func own_meshes() -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	if _skeleton == null:
		return meshes
	for child in _skeleton.get_children():
		if child is MeshInstance3D and not child in _live_visuals:
			meshes.append(child as MeshInstance3D)
	return meshes

func _clear_visuals():
	for visual in _live_visuals:
		if is_instance_valid(visual):
			if visual.get_parent() != null:
				visual.get_parent().remove_child(visual)
			visual.queue_free()
	_live_visuals.clear()
