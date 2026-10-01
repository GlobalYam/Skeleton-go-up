extends Node3D

@onready var level_container: Node3D = $LevelContainer
@onready var player: Player = $Player

@export var game_data: GameData

func _ready() -> void:
	RunManager.room_change_requested.connect(_on_room_change_requested)

func _on_room_change_requested(data: RoomData) -> void:
	# 1. Clear existing level nodes under Levels container
	for child in level_container.get_children():
		child.queue_free()
	# 2. Instantiate and add the new level room scene
	var new_level = data.room_scene.instantiate() as BaseRoom
	level_container.add_child(new_level)

	# 3. Position player at room spawn point (if spawn point exists)
	if new_level.has_node("SpawnPoint"):
		var spawn_point = new_level.get_node("SpawnPoint") as Marker3D
		player.global_position = spawn_point.global_position
		player.global_rotation = spawn_point.global_rotation
	else:
		player.global_position = Vector3.ZERO

#FIXME: Implement saving of gamedata
func populate_save_data(data: GameData) -> void:
	data = data

func load_from_save_data(data: GameData) -> void:
	game_data = data
