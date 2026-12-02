class_name Shopkeeper
extends CharacterBody3D

@onready var animation_player: AnimationPlayer = $Shopkeep/shopkeeper2/AnimationPlayer
## Invites and the goodbye wave
@onready var animations: ShopkeeperAnimations = get_node_or_null("Animations") as ShopkeeperAnimations

var game_ui: GameUI

@export var stock: ShopStock
## Sells every item the game finds in Resources/Items/ (ItemRegistery), not only stock's entries,
## so a new item can be bought here for testing without adding it anywhere. An item listed in
## stock keeps that entry's price; every other item costs default_price
@export var stock_every_item := false
@export var default_price := 5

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
	if stock_every_item:
		stock = _stock_with_every_item()


## Every registered item, sorted by slot and then name, priced from stock where listed there
func _stock_with_every_item() -> ShopStock:
	var prices: Dictionary[String, int] = {}
	if stock != null:
		for entry in stock.entries:
			if entry != null and entry.item != null:
				prices[entry.item.id] = entry.price

	var items := ItemRegistery.get_all()
	items.sort_custom(func(a: ItemData, b: ItemData) -> bool:
		var slot_a := int((a as EquipmentData).equipment_slot_type) if a is EquipmentData else 0
		var slot_b := int((b as EquipmentData).equipment_slot_type) if b is EquipmentData else 0
		if slot_a != slot_b:
			return slot_a < slot_b
		return a.item_name.naturalnocasecmp_to(b.item_name) < 0)

	var result := ShopStock.new()
	for item in items:
		var entry := ShopStockEntry.new()
		entry.item = item
		entry.price = prices.get(item.id, default_price)
		result.entries.append(entry)
	return result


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

	

	if stock != null and not stock.entries.is_empty():
		game_ui.show_shop(self)
		if animations != null and game_ui.shop_panel.visible:
			animations.wave_when_closed(game_ui)
		return

	game_ui.dialogue_label_text(dialogue_options.pick_random())
	game_ui.show_dialogue_box()
