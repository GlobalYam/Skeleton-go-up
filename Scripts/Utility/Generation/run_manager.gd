extends Node

signal room_change_requested(next_room_data: RoomData)


# Automation Implemented
@export var room_pool: Array[RoomData] = []
@export var max_depth: int = 10

var current_floor: int = 1
var current_depth: int = 1
var current_room: RoomData

var is_run_active: bool = false
var previous_room: RoomData

func _ready() -> void:
	#Load rooms from the filepath instead of manually adding them
	_load_rooms_from_path("res://Resources/Rooms/")

func start_new_run() -> void:
	current_depth = 1
	current_floor = 1
	is_run_active = true
	var start_rooms = _get_rooms_by_type(RoomData.RoomType.COMBAT)
	if start_rooms.size() > 0:
		request_room_change(start_rooms.pick_random())

## Ends the run and sends the player back to the hub, by reloading the scene the game started in
func end_run() -> void:
	is_run_active = false
	current_depth = 1
	current_floor = 1
	current_room = null
	get_tree().reload_current_scene()

func request_room_change(data: RoomData) -> void:
	current_room = data
	room_change_requested.emit(data)

func increase_floor() -> void:
	current_floor += 1
	current_depth = 1

func get_next_choices(count: int = 2)-> Array[RoomData]:
	var next_depth = current_depth + 1
	
	if next_depth >= max_depth:
		return [_get_rooms_by_type(RoomData.RoomType.BOSS).pick_random()]
	var choices: Array[RoomData] = []
	var attempts = 0
	
	while choices.size() < count and attempts < 20:
		attempts += 1
		var type = _roll_weighted_type(next_depth)
		var valid_rooms = _get_rooms_by_type(type)
		if valid_rooms.size() > 0:
			var selected = valid_rooms.pick_random()
			if not choices.has(selected):
				choices.append(selected)
	return choices

func _load_rooms_from_path(path: String) -> void:
	room_pool.clear()
	_recursive_scan(path)
	print("Loaded ", room_pool.size(), " rooms into the pool.")

func _recursive_scan(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir:
		dir.list_dir_begin()
		var file_name = dir.get_next()
		while file_name != "":
			if file_name == "." or file_name == "..":
				file_name = dir.get_next()
				continue
			
			var full_path = path + "/" + file_name
			if dir.current_is_dir():
				_recursive_scan(full_path)
			elif file_name.ends_with(".tres") or file_name.ends_with(".res"):
				var resource = load(full_path)
				if resource is RoomData:
					room_pool.append(resource)
			file_name = dir.get_next()
		dir.list_dir_end()
	else:
		printerr("An error occurred when trying to access the path: ", path)

func _roll_weighted_type(depth: int) -> RoomData.RoomType:
	var roll = randf()
	
	if depth < 2:
		return RoomData.RoomType.COMBAT
	
	if roll < 0.50:
		return RoomData.RoomType.COMBAT
	elif roll < 0.75:
		return RoomData.RoomType.TREASURE
	else:
		return RoomData.RoomType.ELITE

func _get_rooms_by_type(type: RoomData.RoomType) -> Array[RoomData]:
	return room_pool.filter(func(r: RoomData): return r.room_type == type)
	
