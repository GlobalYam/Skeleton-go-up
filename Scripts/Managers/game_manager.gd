extends Node3D

@onready var level_container: Node3D = $LevelContainer
@onready var player: Player = $Player

@export var game_data: GameData

var accumulated_play_time: float = 0.0
var enemies_killed_amount: int = 0
var enemies_killed_dict: Dictionary = {}


func _ready() -> void:
	RunManager.room_change_requested.connect(_on_room_change_requested)

func _process(delta: float) -> void:
	accumulated_play_time += delta

func enemies_killed():
	enemies_killed_amount += 1

func _on_room_change_requested(data: RoomData) -> void:
	# 1. Clear existing level nodes under Levels container
	for child in level_container.get_children():
		child.queue_free()
	# 2. Instantiate and add the new level room scene
	var new_level = data.room_scene.instantiate() as BaseRoom
	level_container.add_child(new_level)
	new_level.room_data = data
	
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

func load_from_save_data(data: GameData) -> void:
	accumulated_play_time = data.play_time
	enemies_killed_amount = data.enemies_killed_amount
	enemies_killed_dict = data.enemies_killed_dict.duplicate()
