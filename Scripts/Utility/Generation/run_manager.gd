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
## Set by end_run() before the hub reloads, read and cleared by PlayerIntro: the hub was entered
## after a run (the faster intro), not from the main menu. Not saved
var hub_entry_after_run := false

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

## Freeze breadcrumbs (NP-068): a frame longer than this logs a warning, so a player's godot.log
## shows a hang that recovered, and the breadcrumb lines show what happened just before a freeze
const LONG_FRAME_USEC := 1_000_000
var _last_frame_usec := 0

func _ready() -> void:
	#Load rooms from the filepath instead of manually adding them
	_load_rooms_from_path("res://Resources/Rooms/")
	# Always: the frame watch must also run while the game is paused
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var took := now - _last_frame_usec
	_last_frame_usec = now
	# The loading screen's warm-up is meant to take long frames
	if took > LONG_FRAME_USEC and took < now and not LoadingScreen.is_loading():
		breadcrumb("Long frame: %.1f s" % (took / 1_000_000.0))

## Writes one line to the log (godot.log in the user folder, also in exported builds), with the
## time, floor, depth and room. For finding out what happened before a freeze (NP-068)
func breadcrumb(text: String) -> void:
	var room := current_room.resource_path.get_file() if current_room != null else "-"
	print("[%s] %s (floor %d, depth %d, room %s)" % [Time.get_time_string_from_system(), text,
		current_floor, current_depth, room])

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
	breadcrumb("Run start")
	_reset_transition_state()
	var first := _pick_fight_room(RoomData.RoomType.COMBAT, current_floor, current_depth, [])
	if first == null:
		push_error("RunManager: No COMBAT or ELITE rooms in roompool.")
		return
	request_room_change(first)
	_set_run_music(MusicTrack.TRACK_TYPE.COMBAT_SONG)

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
		_set_run_music(MusicTrack.TRACK_TYPE.COMBAT_SONG)
	_reset_transition_state()
	request_room_change(data)

## Ends the run and sends the player back to the hub, by reloading the scene the game started in
func end_run() -> void:
	# Only once per run: the death state calls end_run() every frame until the scene reloads
	if is_run_active:
		breadcrumb("Run end")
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
	hub_entry_after_run = true
	get_tree().reload_current_scene()
	AudioManager.stop_all_music()

## Ends the run without saving, for quitting to the main menu in the middle of a run. Unlike end_run() it
## does not count a cleared boss this run (no new hub reward) and does not reload the scene: the caller
## changes it. Any reward already pending before the run stays pending
func abandon_run() -> void:
	breadcrumb("Run abandoned")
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
	# The music only changes when entering or leaving the treasure room. Every other room keeps
	# whatever plays: the combat song from the run start, or after the treasure room
	var was_treasure := current_room != null and current_room.room_type == RoomData.RoomType.TREASURE
	var is_treasure := data != null and data.room_type == RoomData.RoomType.TREASURE
	if is_treasure and not was_treasure:
		_set_run_music(MusicTrack.TRACK_TYPE.TREASURE_SONG)
	elif was_treasure and not is_treasure:
		_set_run_music(MusicTrack.TRACK_TYPE.COMBAT_SONG)
	previous_room = current_room
	current_room = data
	breadcrumb("Room change")
	room_change_requested.emit(data)

## Crossfades the run's music to [param track]. Called on a run start and when entering or
## leaving the treasure room, so the rest of the run never changes tracks
func _set_run_music(track: MusicTrack.TRACK_TYPE, fade_time: float = 0.5) -> void:
	AudioManager.stop_all_music(fade_time)
	AudioManager.play_music(track, fade_time)

## A new floor. Depth goes to 0: the first room's door then adds 1 (combat) or elite_skip (elite)
func increase_floor() -> void:
	current_floor += 1
	current_depth = 0
	breadcrumb("New floor")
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

## One combat door and one elite door, in random order, each with a room sized for the enemies it
## will get at the depth (and floor) the door leads to. The two doors get different rooms when
## there are enough
func _combat_or_elite_choices() -> Array[RoomData]:
	var result: Array[RoomData] = []
	var taken: Array[PackedScene] = []
	if current_room != null:
		taken.append(current_room.room_scene)
	for type: RoomData.RoomType in [RoomData.RoomType.COMBAT, RoomData.RoomType.ELITE]:
		var to_floor := current_floor
		var to_depth := current_depth
		if next_door_advances_floor:
			to_floor += 1
			to_depth = 0
		to_depth += generation.elite_skip if type == RoomData.RoomType.ELITE else 1
		var room := _pick_fight_room(type, to_floor, to_depth, taken)
		if room != null:
			result.append(room)
			taken.append(room.room_scene)
	result.shuffle()
	return result

## Regular enemies a room spawns: depth x floor, the floor capped at
## generation.enemy_count_max_floor. Boss rooms take a share of it
func regular_enemy_count(floor_number: int, depth: int) -> int:
	return maxi(0, depth * _count_floor(floor_number))

## Elite enemies an elite room adds on top: at least one, more deeper in a floor and on later floors
## (the floor capped as in regular_enemy_count)
func elite_enemy_count(floor_number: int, depth: int) -> int:
	return maxi(1, floori(depth / 5.0)) * _count_floor(floor_number)

## The floor the enemy counts use: no higher than generation.enemy_count_max_floor
func _count_floor(floor_number: int) -> int:
	if generation == null or generation.enemy_count_max_floor <= 0:
		return floor_number
	return mini(floor_number, generation.enemy_count_max_floor)

## All the enemies a combat or elite room spawns at that floor and depth
func enemy_count_for(type: RoomData.RoomType, floor_number: int, depth: int) -> int:
	var count := regular_enemy_count(floor_number, depth)
	if type == RoomData.RoomType.ELITE:
		count += elite_enemy_count(floor_number, depth)
	return count

## The room size (RoomData.get_room_size()) for that many enemies, from the generation thresholds
func room_size_for(enemy_count: int) -> int:
	if enemy_count <= generation.small_room_max_enemies:
		return 0
	if enemy_count <= generation.medium_room_max_enemies:
		return 1
	return 2

## A room for a combat or elite door, picked by size only from every combat and elite room: their
## type in the pool only tells the artists which is which. The door's own type decides the rest
## (depth skip, elite enemies, banners), so the room comes back as a copy with that type.
## Rooms in `taken` are left out while others fit. With no room of the size, the nearest size
## that has one. Null if the pool has no combat or elite rooms
func _pick_fight_room(type: RoomData.RoomType, floor_number: int, depth: int,
		taken: Array[PackedScene]) -> RoomData:
	var rooms := room_pool.filter(func(r: RoomData):
		return r.room_scene != null \
			and (r.room_type == RoomData.RoomType.COMBAT or r.room_type == RoomData.RoomType.ELITE))
	if rooms.is_empty():
		return null
	var free := rooms.filter(func(r: RoomData): return not taken.has(r.room_scene))
	if not free.is_empty():
		rooms = free
	var size := room_size_for(enemy_count_for(type, floor_number, depth))
	var nearest := 3
	for r: RoomData in rooms:
		nearest = mini(nearest, absi(r.get_room_size() - size))
	rooms = rooms.filter(func(r: RoomData): return absi(r.get_room_size() - size) == nearest)
	var room := (rooms.pick_random() as RoomData).duplicate() as RoomData
	room.room_type = type
	return room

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
	
