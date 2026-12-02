class_name RingShop
extends Node3D

## The hub's ring shop, kept by a skeleton like the wares shop. Interacting opens the RingShopPanel

@onready var animation_player: AnimationPlayer = $Shopkeep/shopkeeper2/AnimationPlayer
## Invites and the goodbye wave
@onready var animations: ShopkeeperAnimations = get_node_or_null("Animations") as ShopkeeperAnimations

func get_interaction_prompt() -> String:
	return "Rings"

func on_interact() -> void:
	var game_ui := get_tree().get_first_node_in_group("game_ui") as GameUI
	if game_ui == null:
		return
	game_ui.show_ring_shop()
	if animations != null and game_ui.ring_shop_panel.visible:
		animations.wave_when_closed(game_ui)
