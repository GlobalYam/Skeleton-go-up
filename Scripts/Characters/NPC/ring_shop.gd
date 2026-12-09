class_name RingShop
extends Node3D

## The hub's ring keeper, a skeleton like the wares shopkeeper. Talking to it gives a tip (its
## SpeechComponent's on_interact lines); the rings themselves are bought at the ring box, which
## opens the RingShopPanel. See docs/dialogue.md

const INTERACT_SCENE := preload("res://Scenes/Components/interact_component.tscn")

@onready var animation_player: AnimationPlayer = $Shopkeep/shopkeeper2/AnimationPlayer
## Invites and the goodbye wave
@onready var animations: ShopkeeperAnimations = get_node_or_null("Animations") as ShopkeeperAnimations
@onready var speech: SpeechComponent = get_node_or_null("Speech") as SpeechComponent

## The display box the rings are bought at. Empty: a sibling node named ring_box_name, looked up
## anywhere under this node's parent
@export var ring_box: Node3D
@export var ring_box_name := "ring_shop_box"

func _ready() -> void:
	if ring_box == null and get_parent() != null:
		ring_box = get_parent().find_child(ring_box_name, true, false) as Node3D
	if ring_box == null:
		push_warning("RingShop: no ring box (%s), rings cannot be bought" % ring_box_name)
		return
	# A counter at the box, unscaled, so the interact area keeps its own size
	var counter := RingBoxCounter.new()
	counter.name = "RingBoxCounter"
	counter.shop = self
	get_parent().add_child.call_deferred(counter)
	counter.ready.connect(func() -> void:
		counter.global_position = ring_box.global_position
		counter.add_child(INTERACT_SCENE.instantiate()), CONNECT_ONE_SHOT)

func get_interaction_prompt() -> String:
	return "Talk"

func on_interact() -> void:
	if speech != null:
		speech.speak(&"interact")
	if animations != null:
		animations.invite()

## Opens the ring shop; the keeper waves when it is closed
func open_ring_shop() -> void:
	var game_ui := get_tree().get_first_node_in_group("game_ui") as GameUI
	if game_ui == null:
		return
	game_ui.show_ring_shop()
	if animations != null and game_ui.ring_shop_panel.visible:
		animations.wave_when_closed(game_ui)
