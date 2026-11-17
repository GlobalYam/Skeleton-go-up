class_name EquipmentVisuals
extends Node

var _sockets: Dictionary[StringName, BoneAttachment3D] = {}
var _live_visuals: Array[Node3D] = []

func _ready() -> void:
	var skeleton := get_parent() as Skeleton3D
	if skeleton == null: 
		push_warning("EquipmentVisuals must be a direct child of Skeleton3D")
		return
	
	for child in skeleton.get_children():
		if child is BoneAttachment3D and String(child.name).begins_with("Socket"):
			_sockets[StringName(child.name)] = child

func refresh_from_inventory(inventory: InventoryManager) -> void:
	_clear_visuals()
	if inventory == null:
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
		push_warning("No wearable model for %s" % item.data.item_name)
		return
	
	var matched := false
	for placement: EquipmentVisualPlacement in profile.placements:
		var placement_matches := false
		if ring_index >= 0:
			placement_matches = placement.ring_index == ring_index
		else:
			placement_matches = placement.ring_index == -1 and placement.equipment_slot == slot
		if not placement_matches:
			continue
		matched = true
		_add_visuals(visual_scene, placement)
	if not matched:
		push_warning("No visual placement for %s" % item.data.item_name)
	

func _add_visuals(scene: PackedScene, placement: EquipmentVisualPlacement) -> void:
	var socket := _sockets.get(placement.socket_name) as BoneAttachment3D
	if socket == null:
		push_warning("Equipment socket not found: %s" % placement.socket_name)
		return
	
	var visual := scene.instantiate() as Node3D
	if visual == null:
		push_warning("Wearable scene root must be Node3D: %s" % scene.resource_path)
		return
	
	for node in visual.find_children("*", "CollisionObject3D", true, false):
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		node.queue_free()
	
	visual.transform = placement.local_transform
	visual.scale = visual.scale * placement.visual_scale
	socket.add_child(visual)
	_live_visuals.append(visual)

func _clear_visuals():
	for visual in _live_visuals:
		if is_instance_valid(visual):
			if visual.get_parent() != null:
				visual.get_parent().remove_child(visual)
			visual.queue_free()
	_live_visuals.clear()
