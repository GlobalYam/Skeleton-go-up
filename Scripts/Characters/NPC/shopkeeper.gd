class_name Shopkeeper
extends CharacterBody3D

@onready var animation_player: AnimationPlayer = $skeleton/AnimationPlayer



## Cash given to the player every time they talk to the shopkeeper
@export var cash_gift: int = 100

var game_ui: GameUI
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

func _ready() -> void:
	game_ui = get_tree().get_first_node_in_group("game_ui")

func on_interact() -> void:
	var player: Player = get_tree().get_first_node_in_group("player")
	if player:
		player.add_cash(cash_gift)
	if game_ui != null:
		animation_player.play("skeleton-skeleton|taunt")
		game_ui.dialogue_label_text(dialogue_options.pick_random())
		game_ui.show_dialogue_box()
