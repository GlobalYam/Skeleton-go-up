class_name RingShop
extends Node3D

## The hub's ring shop, kept by a skeleton like the wares shop. Interacting opens the RingShopPanel

@onready var animation_player: AnimationPlayer = $Shopkeep/shopkeeper2/AnimationPlayer

func get_interaction_prompt() -> String:
	return "Rings"

func on_interact() -> void:
	var game_ui := get_tree().get_first_node_in_group("game_ui") as GameUI
	if game_ui == null:
		return
	game_ui.show_ring_shop()
