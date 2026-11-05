class_name Shopkeeper
extends CharacterBody3D

@onready var animation_player: AnimationPlayer = $skeleton/AnimationPlayer

var game_ui: GameUI

@export var stock: ShopStock

var dialogue_options: Array = [
	"Who are you?",
	"I am Mr. Bones, i will eat your bones!", 
	"Welcome to the bread bank
	we sell bread, we sell loafs
	we got bread on deck, bread on the floor",
	"I am the leader of the notorious Boneless Gang.",
	"It's dangerous to go alone! 
	Take this.",
	"Idk what to say man,
	i have been stuck here for 6000 years"
]

func get_interaction_prompt() -> String:
	if stock == null or stock.entries.is_empty():
		return "Talk to Mr. Bones"
	return "Browse wares"


func get_interaction_data() -> Dictionary:
	return {"kind": "shop"}


func on_interact() -> void:
	game_ui = get_tree().get_first_node_in_group("game_ui") as GameUI
	if game_ui == null:
		return

	animation_player.play("skeleton-skeleton|taunt")

	if stock != null and not stock.entries.is_empty():
		game_ui.show_shop(self)
		return

	game_ui.dialogue_label_text(dialogue_options.pick_random())
	game_ui.show_dialogue_box()
