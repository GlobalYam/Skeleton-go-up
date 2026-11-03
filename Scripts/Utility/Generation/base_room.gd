class_name BaseRoom
extends Node


## The room's exits: the Door3D children of Doors, placed by hand. Door1 gets the first choice
@onready var doors_node: Node3D = get_node_or_null("Doors")
@onready var item_spawn_markers: Node3D = get_node_or_null("ItemSpawnMarkers")

var doors: Array[Door3D] = []

var item_pickup: PackedScene = preload("res://Scenes/Items/item_pickup.tscn")
var item_spawners: Array[Marker3D] = []

var enemies_remaining: int = 0
var room_data: RoomData

func _ready() -> void:
	if doors_node != null:
		for i in doors_node.get_children():
			if i is Door3D:
				doors.append(i)
	
	if item_spawn_markers != null:
		for i in item_spawn_markers.get_children():
			if i is Marker3D:
				item_spawners.append(i)
	
	var enemies = find_children("*", "Enemy", true, false)
	enemies_remaining = enemies.size()
	for enemy in enemies:
		if not enemy.killed.is_connected(on_enemy_killed):
			enemy.killed.connect(on_enemy_killed)
	 
	if enemies_remaining <= 0:
		on_room_cleared()
	DebugUI.print(name)

func on_enemy_killed() -> void:
	enemies_remaining -= 1
	if enemies_remaining <= 0: 
		on_room_cleared()

func on_room_cleared() -> void:
	if room_data == null:
		return
	
	_spawn_room_loot()
	
	var choices = RunManager.get_next_choices(2)
	var advances_floor := RunManager.next_door_advances_floor
	
	if choices.is_empty():
		push_error("BaseRoom: no next rooms were returned")
		return
	
	# Doors without a choice stay inactive, and their banners hidden
	for i in mini(choices.size(), doors.size()):
		doors[i].setup_door(choices[i], advances_floor)
		_show_banners(doors[i], choices[i].room_type)

## Shows the hand-placed banners under a door as the type of the room behind it
func _show_banners(door: Door3D, type: RoomData.RoomType) -> void:
	for banner: RoomBanner in door.find_children("*", "RoomBanner", true, false):
		banner.show_room_type(type)

func _spawn_room_loot() -> void:
	if room_data == null:
		DebugUI.print("RoomData is missing!")
		print(room_data)
		return
	if room_data.loot_table.is_empty():
		DebugUI.print("Loot table is empty!")
		return
	for i in mini(room_data.loot_count, item_spawners.size()):
		var item = room_data.loot_table.pick_random()
		var pickup := item_pickup.instantiate() as ItemPickup
		pickup.item_data = item
		item_spawners[i].add_child(pickup)
