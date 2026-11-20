class_name LootChest
extends Node3D

signal consumed

var offers: Array[InventoryItem] = []
var _claimed: bool = false

@onready var interact_area: InteractComponent = $InteractComponent
@onready var animation_tree: AnimationTree = \
	$ChestVisual/AnimationPlayer/AnimationTree


func setup(items: Array[ItemData], count: int = 3) -> void:
	offers.clear()
	_claimed = false

	var seen: Dictionary = {}
	var pool: Array[ItemData] = []
	for item in items:
		if item == null or seen.has(item.id):
			continue
		seen[item.id] = true
		pool.append(item)

	pool.shuffle()
	for i in mini(maxi(count, 1), pool.size()):
		offers.append(ItemFactory.create(pool[i]))
	AudioManager.play_audio_at_location(global_position, SoundEffect.SOUND_EFFECT_TYPE.CHEST_SHINE)

func get_interaction_prompt() -> String:
	if _claimed or offers.is_empty():
		return ""
	return "Open treasure chest"


func get_interaction_data() -> Dictionary:
	return {"kind": "chest", "chest": self}


func on_interact() -> void:
	if _claimed or offers.is_empty():
		return
	AudioManager.play_audio_at_location(global_position, SoundEffect.SOUND_EFFECT_TYPE.CHEST_OPEN)

	var game_ui := get_tree().get_first_node_in_group("game_ui") as GameUI
	if game_ui != null:
		game_ui.show_chest(self)

func choose(index: int) -> bool:
	if _claimed or index < 0 or index >= offers.size():
		return false

	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return false

	var result := player.acquire_item(offers[index])
	if not result.get("ok", false):
		return false

	_claimed = true
	if interact_area != null:
		interact_area.set_deferred("monitorable", false)

	_play_open()
	consumed.emit()
	return true


func _play_open() -> void:
	if animation_tree == null:
		return
	var playback := animation_tree.get("parameters/playback") \
		as AnimationNodeStateMachinePlayback
	if playback != null:
		playback.travel("open_anim")
