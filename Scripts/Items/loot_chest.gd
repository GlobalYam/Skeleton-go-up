class_name LootChest
extends Node3D

signal consumed

## On for the hub's chest: it is only there when the last run cleared a boss room
## (RunManager.last_run_cleared_boss), filled from hub_loot_room's loot settings. Otherwise hidden
@export var hub_reward: bool = false
## The room whose loot tags and choice count the hub chest uses (the treasure room)
@export var hub_loot_room: RoomData

## Seconds into the open animation that the sparkles burst out, when the lid lifts
@export var open_effect_delay: float = 0.45

var offers: Array[InventoryItem] = []
var _claimed: bool = false

@onready var interact_area: InteractComponent = $InteractComponent
## The shine of a chest that can still be opened, and what bursts out when it opens
@onready var shine: ParticleEmitter = $Shine
@onready var open_burst: ParticleEmitter = $OpenBurst
@onready var open_ring: ParticleEmitter = $OpenRing
@onready var animation_tree: AnimationTree = \
	$ChestVisual/AnimationPlayer/AnimationTree


func _ready() -> void:
	animation_tree.animation_started.connect(_on_animation_started)
	if not hub_reward:
		return
	
	if RunManager.last_run_cleared_boss and hub_loot_room != null:
		var table := ItemFactory.pick_room_items(hub_loot_room, hub_loot_room.loot_choice_count)
		if not table.is_empty():
			setup(table, mini(table.size(), hub_loot_room.loot_choice_count))
			return
	hide()
	interact_area.set_deferred("monitorable", false)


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
		
	# Disabled due to feedback. "too loud, does not fit"
	#AudioManager.play_audio(SoundEffect.SOUND_EFFECT_TYPE.CHEST_SHINE)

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

	# Opening a chest heals the player to full
	var player := get_tree().get_first_node_in_group("player") as Player
	if player != null and player.health != null:
		player.health.heal(player.stats.total.max_health)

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
	shine.stop()
	consumed.emit()
	return true


# The chest finishes its idle hop before it opens, so the wait counts from the animation's start
func _on_animation_started(animation: StringName) -> void:
	if animation != &"open_anim":
		return
	# false: waits while the game is paused, like the animation
	await get_tree().create_timer(open_effect_delay, false).timeout
	open_burst.play()
	open_ring.play()


func _play_open() -> void:
	if animation_tree == null:
		return
	var playback := animation_tree.get("parameters/playback") \
		as AnimationNodeStateMachinePlayback
	if playback != null:
		playback.travel("open_anim")
