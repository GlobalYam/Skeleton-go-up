class_name EquipmentVisuals
extends Node

## Shows the equipped items on the player model. How an item is attached depends on its slot:
## - Chest, legs, shoes: rigged items. Their skinned meshes move onto this Skeleton3D and bend
##   with it. A mesh without a rig is fixed to the slot's bone where it was modelled, until its
##   rig is added
## - Head: the hat's Bottom point is placed on the HatPoint node under SocketHead
## - Main hand, off-hand: the placement in the item's visual profile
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
var _hat_point: Node3D
## Item scene space -> skeleton space
var _skeleton_from_authoring := Transform3D.IDENTITY
var _live_visuals: Array[Node3D] = []
var _placeholder_nodes: Array[Node3D] = []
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
	_skeleton_from_authoring = _read_skeleton_from_authoring()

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
	if not live_visuals_enabled or inventory == null or _skeleton == null:
		return

	for slot: EquipmentSlot.Type in inventory.equipment:
		if slot == EquipmentSlot.Type.RING_1 or slot == EquipmentSlot.Type.RING_2:
			continue
		var item := inventory.get_equipped_item(slot)
		if item == null or not item.is_valid():
			continue
		_spawn_item(item, slot)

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
		EquipmentSlot.Type.HEAD:
			_add_hat(scene, data)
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

## The hat's Bottom point lands on HatPoint. Its Top point is for stacking hats, later
func _add_hat(scene: PackedScene, data: EquipmentData) -> void:
	var head := _sockets.get(&"SocketHead") as BoneAttachment3D
	if head == null or _hat_point == null:
		push_warning("No SocketHead/HatPoint for %s" % data.item_name)
		return
	var hat := _instantiate_cosmetic(scene)
	if hat == null:
		return

	var placement := _authoring_to_socket(head)
	var bottom := _hat_bottom(hat)
	hat.transform = placement
	head.add_child(hat)
	hat.position += _hat_point.position - placement * bottom
	_live_visuals.append(hat)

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

func _clear_visuals():
	for visual in _live_visuals:
		if is_instance_valid(visual):
			if visual.get_parent() != null:
				visual.get_parent().remove_child(visual)
			visual.queue_free()
	_live_visuals.clear()
