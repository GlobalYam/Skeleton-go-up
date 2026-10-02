class_name BaseRoom
extends Node

var door_scene: PackedScene = preload("uid://l1hkqg6kdcou")
@onready var door_spawn_markers: Node3D = $DoorSpawnMarkers
var door_spawners: Array[Marker3D] = []

var enemies_remaining: int = 0


func _ready() -> void:
	for i in door_spawn_markers.get_children():
		if i is Marker3D:
			door_spawners.append(i)
	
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
	var choices = RunManager.get_next_choices(2)
	for i in range(choices.size()):
		if i < door_spawners.size():
			var door_instance = door_scene.instantiate() as Door3D
			door_spawners[i].add_child(door_instance)
			door_instance.setup_door(choices[i])
	
