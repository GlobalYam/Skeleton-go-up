class_name SpawnEnemiesEffect
extends ConditionEffect

## Spawns enemies round the character that has it, such as a boss summoning its skulls (on_expire
## of a cycle). They go in the current level (the room), on the navmesh, and each gets the
## conditions in give_conditions, such as a timer that kills it and an attack it keeps making. They
## are not given the room's enemy scaling. See docs/enemies.md

@export var enemy_scene: PackedScene
@export var count: int = 3
## Metres from the holder they appear at, spread evenly round it
@export var radius: float = 4.0
## Conditions every spawned enemy starts with, each for its own duration
@export var give_conditions: Array[ConditionData] = []
## Gives each the floor's enemy scaling (BaseRoom.scale_enemy), as enemies placed in the room get:
## more damage, attack speed and move speed per floor
@export var scale_with_floor := true
## Whether that scaling raises their max health too. Off, the skulls keep their 5 on every floor
@export var scale_health_with_floor := false
## Scene played where each appears. Empty: none
@export var spawn_effect: PackedScene = preload("res://Scenes/Dynamics/death_burst.tscn")

func run(holder: Character, _condition: Condition) -> void:
	if enemy_scene == null or count <= 0:
		return
	# Deferred: bodies can't be added during a physics callback
	_spawn.call_deferred(holder, holder.global_position, randf() * TAU)

# Untyped: the holder may be gone by now
func _spawn(who: Variant, center: Vector3, first_angle: float) -> void:
	var holder := Character.if_valid(who)
	if holder == null or not holder.is_inside_tree():
		return
	var level := GameManager.spawn_parent(holder)
	for i in count:
		var angle := first_angle + TAU * i / count
		var spot := center + Vector3.FORWARD.rotated(Vector3.UP, angle) * radius
		var enemy := enemy_scene.instantiate() as Character
		if enemy == null:
			push_warning("SpawnEnemiesEffect: the scene's root must be a Character")
			return
		level.add_child(enemy)
		var enemy3d := enemy as Node3D
		var agent := enemy3d.get_node_or_null(^"NavigationAgent3D") as NavigationAgent3D
		if agent != null and NavigationServer3D.map_get_iteration_id(agent.get_navigation_map()) != 0:
			spot = NavigationServer3D.map_get_closest_point(agent.get_navigation_map(), spot)
		enemy3d.global_position = spot
		var room := level as BaseRoom
		if scale_with_floor and room != null and enemy is Enemy:
			room.scale_enemy(enemy as Enemy, scale_health_with_floor)
		for data in give_conditions:
			if data != null:
				enemy.apply_condition(data)
		if spawn_effect != null:
			ParticleEmitter.spawn(spawn_effect, enemy3d)
