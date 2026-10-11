class_name ItemPickup
extends Node3D


## Item gained from this pickup
@export var item_data: ItemData
var inventory_item: InventoryItem
## Fallback model
@export var model_scene: PackedScene

@onready var model_holder: Node3D = $Model

var is_taken: bool

func _ready() -> void:
	inventory_item = InventoryItem.new(item_data)
	_instantiate_model()

func _instantiate_model():
	if model_scene == null and item_data != null:
		model_scene = item_data.model
	if model_scene:
		model_holder.add_child(model_scene.instantiate())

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
	
	# A new item is put on straight away if a slot of its kind is free, otherwise it stays in
	# the backpack. A stacked item has merged into a stack the player already has (placeholder,
	# see InventoryManager._add_to_existing_stack)
	if inventory_item in inventory.storage:
		inventory.equip_to_free_slot(inventory_item)
	
	is_taken = true
	DebugUI.print("Picked up: " + item_data.item_name)
	queue_free()
	
	

func _player_inventory() -> InventoryManager:
	var player: Player = get_tree().get_first_node_in_group("player")
	return player.inventory_manager if player else null
