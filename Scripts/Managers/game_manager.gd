class_name GameManager
extends Node3D

@onready var level_container: Node3D = $LevelContainer
#TODO: Fix the level loading. this is a ducttape solution for now to get the new hub working first -K
@onready var hub: Node3D = $LevelContainer/Hub
@export var game_data: GameData

@export var player_scene: PackedScene 
var player: Player

var accumulated_play_time: float = 0.0
var enemies_killed_amount: int = 0
var enemies_killed_dict: Dictionary = {}


func _ready() -> void:
	#Spawn the player
	if player_scene != null:
		player = player_scene.instantiate() as Player
		add_child(player)
		player.global_position = get_spawn_point().global_position
	RunManager.room_change_requested.connect(_on_room_change_requested)
	game_data.is_hub_chest_unlocked = RunManager.hub_reward_pending

func _process(delta: float) -> void:
	accumulated_play_time += delta

func enemies_killed():
	enemies_killed_amount += 1

## The level the player is in now: the hub or the current room. Skips a level already queued
## for deletion during a room change
func get_current_level() -> Node:
	for child in level_container.get_children():
		if not child.is_queued_for_deletion():
			return child
	return null

## Where attacks, projectiles and dropped items are added, so they are freed with the level on a
## room change. Falls back to the current scene when there is no game manager, e.g. a test scene
static func spawn_parent(from: Node) -> Node:
	var tree := from.get_tree()
	var game_manager := tree.get_first_node_in_group("game_manager") as GameManager
	if game_manager:
		var level := game_manager.get_current_level()
		if level:
			return level
	if tree.current_scene:
		return tree.current_scene
	return tree.root

func get_spawn_point() -> Marker3D:
	return hub.get_node_or_null("SpawnPoint")

func _on_room_change_requested(data: RoomData) -> void:
	if data == null:
		return
	# Coins still on their way are not lost with the room
	Coin.collect_all(player)
	# 1. Clear existing level nodes under Levels container
	for child in level_container.get_children():
		child.queue_free()
	for item in get_tree().get_nodes_in_group("item_pickup"):
		if item != null:
			item.queue_free()
	# 2. Instantiate and add the new level room scene
	var new_level = data.room_scene.instantiate() as BaseRoom
	new_level.room_data = data
	level_container.add_child(new_level)
	
	# 3. Position player at room spawn point (if spawn point exists)
	if new_level:
		if new_level.has_node("SpawnPoint"):
			var spawn_point = new_level.get_node("SpawnPoint") as Marker3D
			player.global_position = spawn_point.global_position
			player.global_rotation = spawn_point.global_rotation
		else:
			player.global_position = Vector3.ZERO

func populate_save_data(data: GameData) -> void:
	data.play_time = accumulated_play_time
	data.enemies_killed_amount = enemies_killed_amount
	data.enemies_killed_dict = enemies_killed_dict.duplicate()
	data.is_hub_chest_unlocked = RunManager.hub_reward_pending

func load_from_save_data(data: GameData) -> void:
	accumulated_play_time = data.play_time
	enemies_killed_amount = data.enemies_killed_amount
	enemies_killed_dict = data.enemies_killed_dict.duplicate()
	# Restore the unclaimed hub reward. The hub chest checks this one frame later, after the player
	# has loaded the save.
	RunManager.hub_reward_pending = data.is_hub_chest_unlocked
	game_data.is_hub_chest_unlocked = data.is_hub_chest_unlocked
