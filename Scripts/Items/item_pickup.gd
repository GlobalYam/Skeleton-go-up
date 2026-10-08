class_name ItemPickup
extends Node3D


## Item gained from this pickup
@export var item_data: ItemData
var inventory_item: InventoryItem
## Fallback model
@export var model_scene: PackedScene
## Models whose longest side is shorter than this are scaled up to it
@export var min_model_size: float = 0.9

@onready var model_holder: Node3D = $Model

var is_taken: bool

func _ready() -> void:
	inventory_item = InventoryItem.new(item_data)
	_instantiate_model()

func _instantiate_model():
	if model_scene == null and item_data != null:
		model_scene = item_data.model
	if model_scene:
		var model := model_scene.instantiate()
		model_holder.add_child(model)
		if model is Node3D:
			_fit_model(model)

## Centres the model on the pickup and scales small models up, since many are modelled
## at real size in the place they are worn (a helmet at head height, shoes at the feet)
func _fit_model(model: Node3D) -> void:
	var bounds := _mesh_bounds(model, Transform3D.IDENTITY)
	if not bounds.has_volume():
		return
	var longest: float = maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
	var fit_scale := min_model_size / longest if longest < min_model_size else 1.0
	model.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * fit_scale), -bounds.get_center() * fit_scale)

func _mesh_bounds(node: Node, to_model: Transform3D) -> AABB:
	var bounds := AABB()
	for child in node.get_children():
		if not child is Node3D:
			continue
		var child_to_model: Transform3D = to_model * child.transform
		if child is MeshInstance3D and child.mesh:
			var mesh_bounds: AABB = child_to_model * child.mesh.get_aabb()
			bounds = mesh_bounds if not bounds.has_volume() else bounds.merge(mesh_bounds)
		var below := _mesh_bounds(child, child_to_model)
		if below.has_volume():
			bounds = below if not bounds.has_volume() else bounds.merge(below)
	return bounds

func on_interact():
	if is_taken or item_data == null:
		return
	
	var inventory := _player_inventory()
	if inventory == null:
		DebugUI.print("No Inventory To Pick Up To!")
		return
	
	if not inventory.add_item(inventory_item):
		DebugUI.print("Backpack full: " + item_data.item_name)
		return
	
	is_taken = true
	DebugUI.print("Picked up: " + item_data.item_name)
	queue_free()
	
	

func _player_inventory() -> InventoryManager:
	var player: Player = get_tree().get_first_node_in_group("player")
	return player.inventory_manager if player else null
