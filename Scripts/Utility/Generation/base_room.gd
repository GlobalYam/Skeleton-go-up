class_name BaseRoom
extends Node

@export var door_spawners: Array[Marker3D] = []
@export var door_scene: PackedScene

var player: PackedScene = preload("uid://dhinsy1svsdjw")
var enemies_remaining: int = 0


func _ready() -> void:
	var player_inst = player.instantiate()
	add_child(player_inst)
	var enemies = get_tree().get_nodes_in_group("enemy")
	enemies_remaining = enemies.size()
	
	if enemies_remaining <= 0:
		on_room_cleared()

func on_enemy_killed() -> void:
	enemies_remaining -= 1
	if enemies_remaining <= 0: 
		on_room_cleared()

func on_room_cleared() -> void:
	var choices = RunManager.get_next_choices(2)
	for i in range(choices.size()):
		if i < door_spawners.size():
			var door_instance = door_scene.instantiate() as Door3D
			door_spawners[i].add_child(door_instance)
			door_instance.setup_door(choices[i])
	
