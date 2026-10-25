class_name BaseRoom
extends Node


@onready var door_spawn_markers: Node3D = get_node_or_null("DoorSpawnMarkers")
@onready var item_spawn_markers: Node3D = get_node_or_null("ItemSpawnMarkers")

var door_scene: PackedScene = preload("uid://l1hkqg6kdcou")
var door_spawners: Array[Marker3D] = []

var item_pickup: PackedScene = preload("res://Scenes/Items/item_pickup.tscn")
var item_spawners: Array[Marker3D] = []

var enemies_remaining: int = 0
var room_data: RoomData

func _ready() -> void:
	if door_spawn_markers != null:
		for i in door_spawn_markers.get_children():
			if i is Marker3D:
				door_spawners.append(i)
	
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

#FIXME: Fix icon loading on doors
func on_room_cleared() -> void:
	if room_data == null:
		return
	
	_spawn_room_loot()
	
	var choices = RunManager.get_next_choices(2)
	var advances_floor := RunManager.next_door_advances_floor
	
	if choices.is_empty():
		push_error("BaseRoom: no next rooms were returned")
		return
	
	for i in range(choices.size()):
		if i < door_spawners.size():
			var door_instance = door_scene.instantiate() as Door3D
			door_spawners[i].add_child(door_instance)
			door_instance.setup_door(choices[i], advances_floor)
	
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
