class_name BaseRoom
extends Node


@onready var door_spawn_markers: Node3D = get_node_or_null("DoorSpawnMarkers")
@onready var item_spawn_markers: Node3D = get_node_or_null("ItemSpawnMarkers")

var door_scene: PackedScene = preload("uid://l1hkqg6kdcou")
var door_spawners: Array[Marker3D] = []

var item_pickup: PackedScene = preload("res://Scenes/Items/item_pickup.tscn")
var item_spawners: Array[Marker3D] = []

var ghost_scene: PackedScene = preload("res://Scenes/Characters/Enemies/ghost_enemy.tscn")

var enemies_remaining: int = 0
## Extra enemies are not spawned closer than this to where the player enters
@export var min_enemy_distance_to_spawn: float = 10.0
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
	# Deeper rooms get more enemies, copies of the ones placed in the room
	var extra_enemies: int = RunManager.get_extra_enemy_count() if not enemies.is_empty() else 0
	var ghosts: int = RunManager.get_ghost_count() if not enemies.is_empty() else 0
	enemies_remaining = enemies.size() + extra_enemies + ghosts
	for enemy in enemies:
		if not enemy.killed.is_connected(on_enemy_killed):
			enemy.killed.connect(on_enemy_killed)
	if extra_enemies + ghosts > 0:
		_spawn_extra_enemies(enemies, extra_enemies, ghosts)
	 
	if enemies_remaining <= 0:
		on_room_cleared()
	DebugUI.print(name)

func on_enemy_killed() -> void:
	enemies_remaining -= 1
	if enemies_remaining <= 0: 
		on_room_cleared()

func _spawn_extra_enemies(placed_enemies: Array, copies: int, ghosts: int) -> void:
	# Read before any of the placed enemies can die
	var placed_scenes: Array[PackedScene] = []
	var taken: Array[Vector3] = []
	for placed: Enemy in placed_enemies:
		placed_scenes.append(load(placed.scene_file_path))
		taken.append(placed.global_position)
	var fallback := taken[0]
	# Each copy is a random one of the placed enemies, ghosts come on top of those
	var scenes: Array[PackedScene] = []
	for i in copies:
		scenes.append(placed_scenes.pick_random())
	for i in ghosts:
		scenes.append(ghost_scene)
	# The room's collision shapes only exist after a couple of physics frames
	await get_tree().physics_frame
	await get_tree().physics_frame
	for scene in scenes:
		var enemy := scene.instantiate() as Enemy
		enemy.killed.connect(on_enemy_killed)
		add_child(enemy)
		enemy.global_position = _find_enemy_spot(fallback, fallback.y, taken)
		taken.append(enemy.global_position)

## A free spot on the room's navmesh, away from the player's spawn and from other enemies.
## Falls back to a spot next to the template enemy
func _find_enemy_spot(fallback: Vector3, height: float, taken: Array[Vector3]) -> Vector3:
	var region := find_children("*", "NavigationRegion3D", true, false).pop_front() as NavigationRegion3D
	var spawn_point := get_node_or_null("SpawnPoint") as Node3D
	if region and region.navigation_mesh and region.navigation_mesh.get_polygon_count() > 0:
		var navmesh := region.navigation_mesh
		var vertices := navmesh.get_vertices()
		var body := BoxShape3D.new()
		body.size = Vector3(1.2, 1.6, 1.2)
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = body
		for attempt in 30:
			# Random point in a random triangle of a random navmesh polygon
			var polygon := navmesh.get_polygon(randi() % navmesh.get_polygon_count())
			var corner := 1 + randi() % (polygon.size() - 2)
			var a := vertices[polygon[0]]
			var b := vertices[polygon[corner]]
			var c := vertices[polygon[corner + 1]]
			var u := randf()
			var v := randf()
			if u + v > 1.0:
				u = 1.0 - u
				v = 1.0 - v
			var spot: Vector3 = region.global_transform * (a + (b - a) * u + (c - a) * v)
			spot.y = height
			if spawn_point and spot.distance_to(spawn_point.global_position) < min_enemy_distance_to_spawn:
				continue
			if taken.any(func(other: Vector3): return other.distance_to(spot) < 2.0):
				continue
			var space := get_tree().root.get_world_3d().direct_space_state
			# There has to be floor right under the spot, or the enemy falls out of the room
			var floor_query := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 0.5, spot + Vector3.DOWN * 1.5)
			if space.intersect_ray(floor_query).is_empty():
				continue
			# The navmesh can run through obstacles that were not part of its bake
			query.transform = Transform3D(Basis.IDENTITY, spot + Vector3.UP * 0.6)
			if space.intersect_shape(query, 1).is_empty():
				return spot
	return fallback + Vector3(2.0, 0, 0).rotated(Vector3.UP, randf() * TAU)

#FIXME: Fix icon loading on doors
func on_room_cleared() -> void:
	_spawn_room_loot()
	var choices = RunManager.get_next_choices(2)
	for i in range(choices.size()):
		if i < door_spawners.size():
			var door_instance = door_scene.instantiate() as Door3D
			door_spawners[i].add_child(door_instance)
			door_instance.setup_door(choices[i])
	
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
