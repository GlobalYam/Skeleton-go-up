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
	if inventory_item == null:
		inventory_item = ItemFactory.create(item_data)
	_instantiate_model()

func setup_from_inventory_item(item: InventoryItem) -> void:
	inventory_item = item
	item_data = item.data if item != null else null

func _instantiate_model() -> void:
	if model_scene == null and item_data != null:
		model_scene = item_data.model

	if model_scene != null:
		var model := model_scene.instantiate()
		model_holder.add_child(model)
		EquipmentVisuals.center_wearable(model as Node3D, item_data)
		return

	if item_data == null or item_data.icon == null:
		return

	var sprite := Sprite3D.new()
	sprite.texture = item_data.icon
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.pixel_size = 0.01
	model_holder.add_child(sprite)

func get_interaction_prompt() -> String:
	if is_taken or item_data == null:
		return ""
	return "Pick up %s" % item_data.item_name

func get_interaction_data() -> Dictionary:
	return {"kind": "item", "item": inventory_item}

func on_interact() -> void:
	if is_taken or inventory_item == null:
		return

	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return

	var result := player.acquire_item(inventory_item)
	if not result.get("ok", false):
		DebugUI.print(result.get("reason", "Cannot pick up item."))
		return

	is_taken = true
	queue_free()
