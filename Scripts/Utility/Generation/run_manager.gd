extends Node

signal room_change_requested(next_room_data: RoomData)


#TODO: Automate room pool array by finding the room datas in the filestructure 
@export var room_pool: Array[RoomData] = []
@export var max_depth: int = 10
## Combat rooms the player clears before each treasure room
@export var combat_rooms_per_treasure: int = 5
## Every this many rooms deeper into a run, rooms get one more enemy
@export var rooms_per_extra_enemy: int = 2
@export var max_extra_enemies: int = 10
## Combat rooms get one ghost for every this many rooms of depth
@export var rooms_per_ghost: int = 5

var current_depth: int = 1
var current_room: RoomData

var is_run_active: bool = false

# Kept between runs, since ending a run reloads the scene and the player with it
const RING_SLOTS: Array[EquipmentSlot.Type] = [EquipmentSlot.Type.RING_1, EquipmentSlot.Type.RING_2]
var kept_cash: int = 0
var kept_equipped_rings: Dictionary[EquipmentSlot.Type, InventoryItem] = {}
var kept_stored_rings: Array[InventoryItem] = []
var previous_room: RoomData

func start_new_run() -> void:
	current_depth = 1
	is_run_active = true
	var start_rooms = _get_rooms_by_type(RoomData.RoomType.COMBAT)
	if start_rooms.size() > 0:
		request_room_change(start_rooms.pick_random())

## Enemies a room adds on top of the ones placed in it. Grows with depth, which resets when a run ends
func get_extra_enemy_count() -> int:
	@warning_ignore("integer_division")
	return mini((current_depth - 1) / rooms_per_extra_enemy, max_extra_enemies)

## Ghosts a combat room spawns: none on the first floors, then one more every rooms_per_ghost rooms
func get_ghost_count() -> int:
	@warning_ignore("integer_division")
	return current_depth / rooms_per_ghost

## Ends the run and sends the player back to the hub, by reloading the scene the game started in
func end_run() -> void:
	keep_player_progress(get_tree().get_first_node_in_group("player"))
	is_run_active = false
	current_depth = 1
	current_room = null
	get_tree().reload_current_scene()

## Remembers what the player keeps after a run: cash and rings
func keep_player_progress(player: Player) -> void:
	if player == null:
		return
	kept_cash = player.cash
	var inventory := player.inventory_manager
	kept_equipped_rings.clear()
	for slot in RING_SLOTS:
		if inventory.equipment[slot] != null:
			kept_equipped_rings[slot] = inventory.equipment[slot]
	kept_stored_rings.assign(inventory.storage.filter(
		func(item: InventoryItem): return item != null and item.get_slot_type() in RING_SLOTS))

## Gives a freshly loaded player back what was kept, called from Player._ready
func restore_player_progress(player: Player) -> void:
	player.cash = kept_cash
	var inventory := player.inventory_manager
	for slot in kept_equipped_rings:
		inventory.equipment[slot] = kept_equipped_rings[slot]
	for item in kept_stored_rings:
		inventory.add_item(item)

func request_room_change(data: RoomData) -> void:
	current_room = data
	room_change_requested.emit(data)

func get_next_choices(count: int = 2)-> Array[RoomData]:
	var type := _get_room_type(current_depth + 1)
	var valid_rooms := _get_rooms_by_type(type)
	# Don't offer the room the player is already in, if there are others
	var other_rooms := valid_rooms.filter(func(r: RoomData): return r != current_room)
	if not other_rooms.is_empty():
		valid_rooms = other_rooms
	valid_rooms.shuffle()
	return valid_rooms.slice(0, count)


## The run loops forever: combat_rooms_per_treasure combat rooms, then one treasure room
func _get_room_type(depth: int) -> RoomData.RoomType:
	if depth % (combat_rooms_per_treasure + 1) == 0:
		return RoomData.RoomType.TREASURE
	return RoomData.RoomType.COMBAT

func _get_rooms_by_type(type: RoomData.RoomType) -> Array[RoomData]:
	return room_pool.filter(func(r: RoomData): return r.room_type == type)
	
