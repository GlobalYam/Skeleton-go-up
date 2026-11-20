class_name WeaponRack
extends Node3D

## The hub's weapon rack: weapons are unlocked here once with cash, then taken and put back for
## free, like owned rings. Interacting opens the WeaponRackPanel. The weapons on the wall next to it
## are the look; this node is only the interact area. See docs/inventory.md

## The weapons on the rack and their unlock prices. Stock counts are not used
@export var stock: ShopStock

func get_interaction_prompt() -> String:
	return "Weapon rack"

func on_interact() -> void:
	var game_ui := get_tree().get_first_node_in_group("game_ui") as GameUI
	if game_ui:
		game_ui.show_weapon_rack(self)
