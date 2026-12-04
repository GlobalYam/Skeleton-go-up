class_name LootChest
extends Node3D

signal consumed

## On for the hub's chest: it offers loot while an unclaimed boss reward is waiting
## (RunManager.hub_reward_pending), filled from hub_loot_room's loot settings. Otherwise it stays
## visible, chained and closed, but cannot be opened. The check is deferred until the player has
## loaded the save, so a reward saved before a restart is restored
@export var hub_reward: bool = false
## The room whose loot tags and choice count the hub chest uses (the treasure room)
@export var hub_loot_room: RoomData

## Seconds into the open animation that the sparkles burst out, when the lid lifts
@export var open_effect_delay: float = 0.45

var offers: Array[InventoryItem] = []
var _claimed: bool = false
## Where a debug reroll draws a fresh set of offers from. Set by whoever fills the chest
var source_room: RoomData
## How many offers a debug reroll asks the source room for
var offer_count: int = 3

@onready var interact_area: InteractComponent = $InteractComponent
## The shine of a chest that can still be opened, and what bursts out when it opens
@onready var shine: ParticleEmitter = $Shine
@onready var open_burst: ParticleEmitter = $OpenBurst
@onready var open_ring: ParticleEmitter = $OpenRing
@onready var animation_tree: AnimationTree = \
	$ChestVisual/AnimationPlayer/AnimationTree
## The hub scene adds chains as a child of the chest; other chests do not have them
@onready var chains: Node3D = get_node_or_null("chest_chains") as Node3D


func _ready() -> void:
	animation_tree.animation_started.connect(_on_animation_started)
	if hub_reward:
		# Lock it until the deferred check; the player's save load runs during this frame's _ready.
		shine.stop()
		if chains != null:
			chains.visible = true
		interact_area.set_deferred("monitorable", false)
		_setup_hub_reward.call_deferred()


## The hub chest only. Runs after the player's _ready() has loaded the save, so the persisted
## pending-reward flag is available. Leaves the chest chained and closed when there is none
func _setup_hub_reward() -> void:
	if not hub_reward:
		return
	if RunManager.hub_reward_pending and hub_loot_room != null:
		var table := ItemFactory.pick_room_items(hub_loot_room, hub_loot_room.loot_choice_count)
		if not table.is_empty():
			if chains != null:
				chains.visible = false
			shine.play()
			interact_area.set_deferred("monitorable", true)
			setup(table, hub_loot_room.loot_choice_count, hub_loot_room)
			return
	_show_locked()
	interact_area.set_deferred("monitorable", false)


## Keeps the hub chest in place with its chains on and the lid closed while it has no reward
func _show_locked() -> void:
	if chains != null:
		chains.visible = true
	if shine != null:
		shine.stop()
	if animation_tree == null:
		return

	# The chest's state machine auto-advances closed -> idle. Use a copy without that transition,
	# so the locked chest holds the closed pose instead of starting its idle loop
	var machine := animation_tree.tree_root as AnimationNodeStateMachine
	if machine != null:
		machine = machine.duplicate(true) as AnimationNodeStateMachine
		for i in machine.get_transition_count():
			if machine.get_transition_from(i) == &"closed" and machine.get_transition_to(i) == &"idle":
				machine.get_transition(i).advance_mode = \
					AnimationNodeStateMachineTransition.ADVANCE_MODE_DISABLED
		animation_tree.tree_root = machine

	var playback := animation_tree.get("parameters/playback") \
		as AnimationNodeStateMachinePlayback
	if playback != null:
		playback.start(&"closed")


func setup(items: Array[ItemData], count: int = 3, room: RoomData = null) -> void:
	offers.clear()
	_claimed = false
	source_room = room
	offer_count = maxi(count, 1)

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

## Debug: fills the chest with a fresh set of offers from the room it came from, so a new set of
## items and stat rolls can be tested without reloading the level. A chest with no source room
## rerolls the stats of what it already holds. Returns false when there is nothing to roll, such
## as after the chest has been claimed
func reroll() -> bool:
	if _claimed:
		return false

	if source_room != null:
		var table := ItemFactory.pick_room_items(source_room, offer_count)
		if not table.is_empty():
			setup(table, offer_count, source_room)
			return true

	if offers.is_empty():
		return false
	for offer in offers:
		ItemFactory.reroll(offer)
	return true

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

	# The hub reward is one item: consume it and write the item and flag together. Doing this now
	# means quitting or restarting cannot offer a second pick.
	if hub_reward:
		RunManager.hub_reward_pending = false
		if not SaveManager.save_game():
			push_warning("LootChest: hub reward claimed, but saving it failed")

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
