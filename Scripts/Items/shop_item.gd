class_name ShopItem
extends Node3D

## Item sold here, it goes straight into the player's inventory
@export var item_data: ItemData
@export var price: int = 5
@export var color: Color = Color.WHITE

@onready var label: Label3D = $Label3D
@onready var mesh: MeshInstance3D = $MeshInstance3D
@onready var interact_component: InteractComponent = $InteractComponent

func _ready() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material_override = material
	if item_data:
		label.text = "%s\n%d cash" % [item_data.item_name, price]

func on_interact() -> void:
	var player: Player = get_tree().get_first_node_in_group("player")
	if player == null or item_data == null:
		return
	if player.cash < price:
		_say("Not enough cash, %s costs %d." % [item_data.item_name, price])
	else:
		var item := InventoryItem.new(item_data)
		if player.inventory_manager.add_item(item):
			player.add_cash(-price)
			# A new stack is put on right away if a slot for it is free
			if item in player.inventory_manager.storage:
				player.inventory_manager.equip_to_free_slot(item)
			# The shop is in the hub, so the player is topped up to their new max health
			player.stats.current_health = player.stats.total_max_health
			_say("Bought %s." % item_data.item_name)
		else:
			_say("Backpack full!")
	_reset_interaction()

func _say(text: String) -> void:
	var game_ui: GameUI = get_tree().get_first_node_in_group("game_ui")
	if game_ui:
		game_ui.dialogue_label_text(text)
		game_ui.show_dialogue_box()

# The player's interact component forgets its target after every use.
# Leaving and re-entering the area lets the player buy again without walking away
func _reset_interaction() -> void:
	interact_component.monitorable = false
	await get_tree().physics_frame
	await get_tree().physics_frame
	interact_component.monitorable = true
