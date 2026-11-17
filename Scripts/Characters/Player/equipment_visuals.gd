class_name EquipmentVisuals
extends Node

## Toggles the profile-driven equipment visuals on the live player. When this is
## off, the static hat/sword placeholders in player_model.tscn are shown instead.
@export var live_visuals_enabled := true

var _sockets: Dictionary[StringName, BoneAttachment3D] = {}
var _live_visuals: Array[Node3D] = []
var _placeholder_nodes: Array[Node3D] = []
var _last_inventory: InventoryManager

func _ready() -> void:
	var skeleton := get_parent() as Skeleton3D
	if skeleton == null: 
		push_warning("EquipmentVisuals must be a direct child of Skeleton3D")
		return
	
	for child in skeleton.get_children():
		if child is BoneAttachment3D and String(child.name).begins_with("Socket"):
			_sockets[StringName(child.name)] = child

	for node in skeleton.find_children("*", "Node3D", true, false):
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
	if not live_visuals_enabled or inventory == null:
		return
	
	for slot: EquipmentSlot.Type in inventory.equipment:
		if slot == EquipmentSlot.Type.RING_1 or slot == EquipmentSlot.Type.RING_2:
			continue
		var item := inventory.get_equipped_item(slot)
		if item == null or not item.is_valid():
			continue
		_spawn_item(item, slot, -1)
	
	for ring_index in inventory.equipped_rings.size():
		var ring := inventory.equipped_rings[ring_index] as InventoryItem
		if ring != null and ring.is_valid():
			_spawn_item(ring, EquipmentSlot.Type.NONE, ring_index)

func _spawn_item(item: InventoryItem, slot: EquipmentSlot.Type, ring_index: int) -> void:
	var data := item.data as EquipmentData
	if data == null or data.visual_profile == null:
		push_warning("No equipment visual profile for %s" % item.data.item_name)
		return

	var profile := data.visual_profile
	var visual_scene: PackedScene = profile.visual_scene
	if visual_scene == null:
		visual_scene = data.model
	if visual_scene == null:
		push_warning("No wearable model for %s" % data.item_name)
		return

	if ring_index >= 0:
		# One global layout replaces ten placement rows. See P3.3.
		_add_visual(
			visual_scene,
			EquipmentVisualProfile.ring_socket_for(ring_index),
			profile.ring_local_transform,
			profile.ring_visual_scale,
			profile.ring_auto_center,
			profile.ring_world_offset
		)
		return

	var matched := false
	for placement: EquipmentVisualPlacement in profile.placements:
		# Ring placements are ignored; rings are handled above.
		if placement.ring_index != -1:
			continue
		if placement.equipment_slot != slot:
			continue
		matched = true
		_add_visual(
			visual_scene,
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

	var visual := scene.instantiate() as Node3D
	if visual == null:
		push_warning("Wearable scene root must be Node3D: %s" % scene.resource_path)
		return

	# A wearable is cosmetic. Pickup scenes may contain HitboxComponent or other
	# gameplay areas; never let those run as equipment.
	for node in visual.find_children("*", "CollisionObject3D", true, false):
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		node.queue_free()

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
