class_name DamageCircle
extends Node3D

## Lives under its holder while a DamageCircleStrategy is held. Ticks on a Timer and damages
## every node in the "enemy" group inside radius, with no regard for walls.

var radius := 3.0
var damage_per_tick := 1.0
var tick_interval := 0.5
var stance_multiplier := 0.0
var effect_scene: PackedScene
var effect_offset := Vector3(0.0, 0.1, 0.0)
var source: Variant
var strategy: Strategy


func _ready() -> void:
	var timer := Timer.new()
	timer.wait_time = maxf(tick_interval, 0.05)
	timer.timeout.connect(_tick)
	add_child(timer)
	timer.start()

	# A dead holder stops damaging, and its tipped-over body does not tip the visual
	var holder_health := HealthComponent.find_on(get_parent())
	if holder_health != null:
		holder_health.died.connect(queue_free)

	if effect_scene != null:
		var effect := effect_scene.instantiate() as Node3D
		if effect == null:
			push_warning("DamageCircle: effect_scene's root is not a Node3D")
		else:
			effect.position = effect_offset
			# A ParticleEmitter needs its area refreshed after a code change
			if effect is ParticleEmitter:
				var emitter := effect as ParticleEmitter
				emitter.area_radius = radius
				emitter.apply_area()
			_fit_meshes(effect)
			add_child(effect)


## Scales the effect's meshes, such as the ring outline, so they reach out to radius
func _fit_meshes(effect: Node3D) -> void:
	for mesh: MeshInstance3D in effect.find_children("*", "MeshInstance3D", true, false):
		var mesh_radius := mesh.get_aabb().size.x / 2.0
		if mesh_radius > 0.0:
			mesh.scale = Vector3(radius / mesh_radius, 1.0, radius / mesh_radius)


func _tick() -> void:
	if radius <= 0.0:
		return
	var holder := get_parent()
	for node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as Node3D
		if enemy == null or enemy == holder or enemy.is_queued_for_deletion():
			continue
		# Flat distance: a circle on the floor, not a sphere
		var offset := enemy.global_position - global_position
		offset.y = 0.0
		if offset.length() > radius:
			continue
		var health := HealthComponent.find_on(enemy)
		if health != null:
			health.take_damage(damage_per_tick, stance_multiplier)
