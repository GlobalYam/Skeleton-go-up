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

## Whether the run going on has cleared a boss room. Set by BaseRoom.on_room_cleared()
var boss_cleared_this_run: bool = false
## Whether an unclaimed hub reward is waiting. A boss clear sets it; claiming the hub chest clears
## it. It is saved and restored through GameData.is_hub_chest_unlocked, so it survives quitting to
## the menu or restarting the game until the player takes the item.
var hub_reward_pending: bool = false

# Post-boss treasure handling
var is_in_post_boss_treasure: bool = false
var post_boss_treasures_left: int = 0


# Read by BaseRoom right after get_next_choises()
var next_door_advances_floor: bool = false

func _ready() -> void:
	#Load rooms from the filepath instead of manually adding them
	_load_rooms_from_path("res://Resources/Rooms/")

func _reset_transition_state() -> void:
	is_in_post_boss_treasure = false
	next_door_advances_floor = false
	post_boss_treasures_left = 0

func start_new_run() -> void:
	current_depth = 1
	current_floor = 1
	current_room = null
	previous_room = null
	is_run_active = true
	boss_cleared_this_run = false
	
	_reset_transition_state()
	var start_rooms = _get_rooms_by_type(RoomData.RoomType.COMBAT)
	if start_rooms.is_empty():
		push_error("RunManager: No COMBAT rooms in roompool.")
		return
	request_room_change(start_rooms.pick_random())

## Debug (DebugRoomPicker): loads a room as the next room without moving depth or floor on. From the
## hub it starts a run first, at depth 1 on the floor the picker shows (its Floor buttons change it).
## The room after it is chosen as usual from the depth it kept
func debug_load_room(data: RoomData) -> void:
	if not is_run_active:
		current_depth = 1
		current_floor = maxi(current_floor, 1)
		current_room = null
		previous_room = null
		is_run_active = true
		boss_cleared_this_run = false
	_reset_transition_state()
	request_room_change(data)

## Ends the run and sends the player back to the hub, by reloading the scene the game started in
func end_run() -> void:
	# Only once per run: the death state calls end_run() every frame until the scene reloads
	if is_run_active:
		# An unclaimed reward from an earlier boss clear stays until the player claims it.
		hub_reward_pending = hub_reward_pending or boss_cleared_this_run
		boss_cleared_this_run = false
	is_run_active = false
	current_depth = 1
	current_floor = 1
	current_room = null
	previous_room = null
	SaveManager.save_game()
	_reset_transition_state()
	get_tree().reload_current_scene()

## Ends the run without saving, for quitting to the main menu in the middle of a run. Unlike end_run() it
## does not count a cleared boss this run (no new hub reward) and does not reload the scene: the caller
## changes it. Any reward already pending before the run stays pending
func abandon_run() -> void:
	boss_cleared_this_run = false
	is_run_active = false
	current_depth = 1
	current_floor = 1
	current_room = null
	previous_room = null
	_reset_transition_state()

func request_room_change(data: RoomData) -> void:
	TransitionScreen.transition()
	await TransitionScreen.on_transition_finished
	previous_room = current_room
	current_room = data
	room_change_requested.emit(data)

## A new floor. Depth goes to 0: the first room's door then adds 1 (combat) or elite_skip (elite)
func increase_floor() -> void:
	current_floor += 1
	current_depth = 0
	floor_changed.emit()
	_reset_transition_state()

## Moves depth on for the room a door leads to: +1 for a combat room, +elite_skip for an elite
## room (it skips ahead, so it is harder and the boss comes sooner), straight to the boss depth for
## the boss. A floor exit starts the next floor first. Called by DoorPortal.enter()
func advance_depth(room: RoomData, floor_exit: bool) -> void:
	if floor_exit:
		increase_floor()
	match room.room_type:
		RoomData.RoomType.BOSS:
			current_depth = generation.rooms_per_floor
		RoomData.RoomType.ELITE:
			current_depth += generation.elite_skip
		_:
			current_depth += 1

## The rooms behind the doors of the room just cleared:
## - after the boss: the treasure room, then a floor exit offering combat or elite;
## - when the next room is the boss (depth rooms_per_floor): the boss only;
## - when an elite skip would reach the boss: combat or the boss;
## - otherwise: combat or elite. See docs/run-generation.md
func get_next_choices() -> Array[RoomData]:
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
		return _combat_or_elite_choices()
	
	var boss_depth: int = generation.rooms_per_floor
	if current_depth + 1 >= boss_depth:
		return _boss_choices()
	
	if current_depth + generation.elite_skip >= boss_depth:
		var result := _combat_or_elite_choices()
		# The skip would land on the boss: the second door goes there instead of to an elite room
		result = result.filter(func(r: RoomData): return r.room_type != RoomData.RoomType.ELITE)
		result.append_array(_boss_choices())
		return result
	
	return _combat_or_elite_choices()

func _boss_choices() -> Array[RoomData]:
	var result: Array[RoomData] = []
	if generation.boss_room_override != null:
		result.append(generation.boss_room_override)
		return result
	
	var boss := _pick_room(RoomData.RoomType.BOSS)
	if boss == null:
		push_error("RunManager: No BOSS rooms in roompool; using a combat room")
		boss = _pick_room(RoomData.RoomType.COMBAT)
	if boss != null:
		result.append(boss)
	return result

func _post_boss_treasure_choices() -> Array[RoomData]:
	var data := generation.post_boss_treasure_override
	
	if data == null:
		data = _pick_room(RoomData.RoomType.TREASURE)
	
	if data == null:
		push_error("RunManager: No TREASURE room for post-boss slot")
		is_in_post_boss_treasure = false
		post_boss_treasures_left = 0
		next_door_advances_floor = true
		return _combat_or_elite_choices()
	
	var result: Array[RoomData] = []
	result.append(data)
	return result

## One combat room and one elite room, in random door order. Just the combat room if there are no
## elite rooms
func _combat_or_elite_choices() -> Array[RoomData]:
	var result: Array[RoomData] = []
	for type in [RoomData.RoomType.COMBAT, RoomData.RoomType.ELITE]:
		var room := _pick_room(type)
		if room != null:
			result.append(room)
	result.shuffle()
	return result

## A random room of a type, not the room the player is in now (unless it is the only one), so a
## door never leads back into the same room. Null if the pool has none of that type
func _pick_room(type: RoomData.RoomType) -> RoomData:
	var rooms := _get_rooms_by_type(type)
	if rooms.size() > 1:
		rooms = rooms.filter(func(r: RoomData): return r != current_room)
	if rooms.is_empty():
		return null
	return rooms.pick_random()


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

func _get_rooms_by_type(type: RoomData.RoomType) -> Array[RoomData]:
	return room_pool.filter(func(r: RoomData): return r.room_type == type)
	
