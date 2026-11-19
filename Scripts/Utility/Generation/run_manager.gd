extends Node

signal room_change_requested(next_room_data: RoomData)
signal floor_changed(current_floor)

## Automation Implemented, no need to touch
@export var room_pool: Array[RoomData] = []
@export var max_depth: int = 10
@export var generation: RunGenerationConfig



var current_floor: int = 1
var current_depth: int = 1
var current_room: RoomData
var previous_room: RoomData

var is_run_active: bool = false

# Post-boss treasure handling
var is_in_post_boss_treasure: bool = false
var post_boss_treasures_left: int = 0

# Consecutive guaranteed treasure rooms at a periodic trigger
var periodic_treasure_chain_left: int = 0

# Read by BaseRoom right after get_next_choises()
var next_door_advances_floor: bool = false

func _ready() -> void:
	#Load rooms from the filepath instead of manually adding them
	_load_rooms_from_path("res://Resources/Rooms/")

func _reset_transition_state() -> void:
	is_in_post_boss_treasure = false
	next_door_advances_floor = false
	post_boss_treasures_left = 0
	periodic_treasure_chain_left = 0

func start_new_run() -> void:
	current_depth = 1
	current_floor = 1
	current_room = null
	previous_room = null
	is_run_active = true
	_reset_transition_state()
	var start_rooms = _get_rooms_by_type(RoomData.RoomType.COMBAT)
	if start_rooms.is_empty():
		push_error("RunManager: No COMBAT rooms in roompool.")
		return
	request_room_change(start_rooms.pick_random())

## Ends the run and sends the player back to the hub, by reloading the scene the game started in
func end_run() -> void:
	is_run_active = false
	current_depth = 1
	current_floor = 1
	current_room = null
	previous_room = null
	SaveManager.save_game()
	_reset_transition_state()
	get_tree().reload_current_scene()

func request_room_change(data: RoomData) -> void:
	TransitionScreen.transition()
	await TransitionScreen.on_transition_finished
	previous_room = current_room
	current_room = data
	room_change_requested.emit(data)

func increase_floor() -> void:
	current_floor += 1
	current_depth = 1
	floor_changed.emit()
	_reset_transition_state()

func get_next_choices(count: int = 2)-> Array[RoomData]:
	next_door_advances_floor = false
	
	if current_room != null and current_room.room_type == RoomData.RoomType.BOSS:
		is_in_post_boss_treasure = true
		post_boss_treasures_left = maxi(generation.post_boss_treasure_rooms, 1)
		return _post_boss_treasure_choices()
	
	if is_in_post_boss_treasure:
		if post_boss_treasures_left > 1:
			post_boss_treasures_left -= 1
			return _post_boss_treasure_choices()
		
		is_in_post_boss_treasure = false
		post_boss_treasures_left = 0
		next_door_advances_floor = true
		return _first_room_choices()
	
	var next_depth: int = current_depth + 1
	
	
	if next_depth >= generation.rooms_per_floor:
		return _boss_choices()
	
	if periodic_treasure_chain_left > 0:
		periodic_treasure_chain_left -= 1
		return _treasure_choices(count)
	
	if _is_treasure_slot(next_depth):
		periodic_treasure_chain_left = maxi(generation.treasure_rooms_per_trigger - 1, 0)
		return _treasure_choices(count)
	
	return _normal_choices(count)

func _is_treasure_slot(depth: int) -> bool:
	if not generation.treasure_depths.is_empty():
		return generation.treasure_depths.has(depth)
	if generation.treasure_every_n_rooms <= 0:
		return false
	return depth % generation.treasure_every_n_rooms == 0

func _boss_choices() -> Array[RoomData]:
	var result: Array[RoomData] = []
	if generation.boss_room_override != null:
		result.append(generation.boss_room_override)
		return result
	
	var bosses := _get_rooms_by_type(RoomData.RoomType.BOSS)
	if bosses.is_empty():
		push_error("RunManager: No BOSS rooms in roompool; using a normal room")
		return _normal_choices(1)
	
	result.append(bosses.pick_random())
	return result
	
func _treasure_choices(count: int) -> Array[RoomData]:
	var treasures := _get_rooms_by_type(RoomData.RoomType.TREASURE)
	if treasures.is_empty():
		push_error("RunManager: No TREASURE rooms in roompool; using a normal room")
		return _normal_choices(count)
	
	return _pick_distinct(treasures, count)

func _post_boss_treasure_choices() -> Array[RoomData]:
	var data := generation.post_boss_treasure_override
	
	if data == null:
		var treasures := _get_rooms_by_type(RoomData.RoomType.TREASURE)
		if not treasures.is_empty():
			data = treasures.pick_random()
	
	if data == null:
		push_error("RunManager: No TREASURE room for post-boss slot")
		is_in_post_boss_treasure = false
		post_boss_treasures_left = 0
		next_door_advances_floor = true
		return _first_room_choices()
	
	var result: Array[RoomData] = []
	result.append(data)
	return result

func _first_room_choices() -> Array[RoomData]:
	var starts := _get_rooms_by_type(RoomData.RoomType.COMBAT)
	if starts.is_empty():
		return _normal_choices(1)
	
	var result: Array[RoomData] = []
	result.append(starts.pick_random())
	return result

func _normal_choices(count: int) -> Array[RoomData]:
	var choices: Array[RoomData] = []
	var attempts: int = 0
	
	while choices.size() < count and attempts < 20:
		attempts += 1
		var type := _roll_weighted_type(current_depth + 1)
		var rooms := _get_rooms_by_type(type)
		if rooms.is_empty():
			continue
		var selected = rooms.pick_random()
		if not choices.has(selected):
			choices.append(selected)
	
	if choices.size() < count:
		for room in room_pool:
			if room.room_type in [
				RoomData.RoomType.BOSS,
				RoomData.RoomType.HUB,
				RoomData.RoomType.SHOP,
				RoomData.RoomType.TREASURE,
			]:
				continue
			if not choices.has(room):
				choices.append(room)
				if choices.size() >= count:
					break
	
	return choices


func _pick_distinct(rooms: Array[RoomData], count: int) -> Array[RoomData]:
	var copy := rooms.duplicate()
	copy.shuffle()
	
	var result: Array[RoomData] = []
	for i in mini(count, copy.size()):
		result.append(copy[i])
	return result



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
			
			# Exported games keep converted resources as "name.tres.remap"; loading "name.tres" still works
			file_name = file_name.trim_suffix(".remap")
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
	if depth < 2:
		return RoomData.RoomType.COMBAT
	
	var max_value: int = generation.combat_room_chance + generation.elite_room_chance + generation.random_treasure_chance
	var roll := randi_range(0, max_value)
	if roll < generation.combat_room_chance:
		return RoomData.RoomType.COMBAT
	elif roll < generation.combat_room_chance + generation.random_treasure_chance:
		return RoomData.RoomType.TREASURE
	return RoomData.RoomType.ELITE

func _get_rooms_by_type(type: RoomData.RoomType) -> Array[RoomData]:
	return room_pool.filter(func(r: RoomData): return r.room_type == type)
	
