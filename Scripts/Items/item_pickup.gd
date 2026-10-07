class_name ItemPickup
extends Node3D


## Item gained from this pickup
@export var item: ItemData
## Fallback model
@export var model_scene: PackedScene

@onready var model_holder: Node3D = $Model

var is_taken: bool

func _ready() -> void:
	_instantiate_model()

func _instantiate_model():
	if model_scene == null and item is WeaponData:
		model_scene = (item as WeaponData).weapon_scene
	if model_scene:
		model_holder.add_child(model_scene.instantiate())

func on_interact():
	if is_taken or item == null:
		return
	
	var inventory := _player_inventory()
	if inventory == null:
		DebugUI.print("No Inventory To Pick Up To!")
		return
	
	if not inventory.add_item(item):
		DebugUI.print("Backpack full: " + item.item_name)
		return
	
	is_taken = true
	DebugUI.print("Picked up: " + item.item_name)
	queue_free()
	
	

func _player_inventory() -> InventoryManager:
	var player: Player = get_tree().get_first_node_in_group("player")
	return player.inventory_manager if player else null
