class_name ParticleEmitter
extends GPUParticles3D

## A particle effect that can follow a node and emit from an area round it, such as a burst of
## crackles round a dying enemy. All of Godot's particle settings stay on the node as usual; this
## adds the mode, the following and the emission area. See docs/effects.md
## Use it from code with ParticleEmitter.spawn(), or place it in a scene as a child (it then moves
## with its parent and needs no follow_target)

enum Mode {
	## Emits until stopped, like a trail or an aura
	CONTINUOUS,
	## Fires once (one shot), like an explosion
	BURST,
}
enum AreaShape {
	## Every particle starts at one point
	POINT,
	## Particles start in a ball of area_radius round the emitter
	SPHERE,
	## Particles start on a flat circle of area_radius round the emitter, such as round the feet
	RING,
}

@export var mode := Mode.CONTINUOUS
## A node to follow, offset by offset. Empty: the emitter stays where it is
@export var follow_target: Node3D
## Where the emitter sits relative to follow_target's origin (or to where it is spawned)
@export var offset := Vector3.ZERO

@export_group("Area")
@export var area_shape := AreaShape.SPHERE
## Radius of the emission area in metres. Character.die() sets it from the character's area_radius
@export var area_radius := 1.0
## How far inside the radius particles may start: 0 only on the edge, 1 anywhere inside.
## A sphere is either its surface (0) or the whole ball (above 0)
@export_range(0.0, 1.0) var area_randomness := 1.0
@export_group("")

@export_group("Tuning")
## Replaces the scene's own colour, so one preset can be used in several colours. Fully transparent
## keeps the scene's own
@export var tint := Color.TRANSPARENT
## Multiplies how fast the particles fly, such as 2 for a wider burst
@export var speed := 1.0
## Starts by itself. Off, it waits for play(), such as a burst placed in a scene for later
@export var autostart := true
@export_group("")

## Frees the emitter once a burst has played out, or once a followed node is gone and the last
## particles have faded
@export var free_when_done := true

# Whether follow_target was ever set, so losing it later stops the emitter
var _was_following := false
# The scene's own process material, before apply_area()
var _source_material: ParticleProcessMaterial

# Process materials made by apply_area(), shared by every emitter with the same scene material and
# the same area, tint and speed: [source, tint, speed, shape, radius, randomness] -> material. A
# coin's sparkle or a death burst is then one material however many play, instead of a copy each
static var _shared_materials := {}

# Emitters made by spawn() that are still alive, against SettingsManager.max_emitters()
static var _live := 0

func _ready() -> void:
	apply_area()
	if mode == Mode.BURST:
		one_shot = true
		finished.connect(_on_finished)
	emitting = false
	if autostart:
		play()
	# Only a followed node needs the emitter moved every frame (set before it enters the tree)
	set_physics_process(follow_target != null)

## Starts emitting, or fires a burst (again)
func play() -> void:
	if mode == Mode.BURST:
		restart()
	else:
		emitting = true

## No new particles; the ones already out play on
func stop() -> void:
	emitting = false

func _physics_process(_delta: float) -> void:
	if is_instance_valid(follow_target):
		_was_following = true
		global_position = follow_target.global_position + offset
	elif _was_following:
		# The followed node is gone: no new particles, the last ones play out
		_was_following = false
		emitting = false
		set_physics_process(false)
		if free_when_done:
			get_tree().create_timer(lifetime / speed_scale).timeout.connect(queue_free)

## Puts the area, tint and speed on a copy of the process material, so emitters made from one scene
## never change each other. Emitters with the same scene and settings share one copy, so don't change
## the process material of a spawned emitter in place: set the exports and call this again, or
## give it a duplicate of its own (as AttackTrailStrategy does)
func apply_area() -> void:
	# Always from the scene's own, so applying it again does not multiply the speed twice
	if _source_material == null:
		_source_material = process_material as ParticleProcessMaterial
	if _source_material == null:
		return
	var key := [_source_material, tint, speed, area_shape, area_radius, area_randomness]
	if _shared_materials.has(key):
		process_material = _shared_materials[key]
		return
	var material := _source_material.duplicate() as ParticleProcessMaterial
	if tint.a > 0.0:
		material.color = tint
	for param in [ParticleProcessMaterial.PARAM_INITIAL_LINEAR_VELOCITY,
			ParticleProcessMaterial.PARAM_RADIAL_VELOCITY]:
		# Both read first: setting a min above the max raises the max
		var slowest := material.get_param_min(param) * speed
		var fastest := material.get_param_max(param) * speed
		material.set_param_min(param, slowest)
		material.set_param_max(param, fastest)
	match area_shape:
		AreaShape.POINT:
			material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
		AreaShape.SPHERE:
			material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE \
				if area_randomness > 0.0 else ParticleProcessMaterial.EMISSION_SHAPE_SPHERE_SURFACE
			material.emission_sphere_radius = area_radius
		AreaShape.RING:
			material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
			material.emission_ring_axis = Vector3.UP
			material.emission_ring_height = 0.0
			material.emission_ring_radius = area_radius
			material.emission_ring_inner_radius = area_radius * (1.0 - area_randomness)
	_shared_materials[key] = material
	process_material = material

## Spawns a ParticleEmitter scene at a node, in the level, so the effect outlives the node and is
## still freed with the room. radius below 0 keeps the scene's own area_radius. With follow, the
## emitter moves with the node until it is gone. Null if the scene's root is not a ParticleEmitter
static func spawn(scene: PackedScene, at: Node3D, radius := -1.0, follow := false) -> ParticleEmitter:
	if scene == null or at == null:
		return null
	# Past the cap (lower with the Low effects setting) the effect is skipped, so a big fight can't
	# pile up particles
	if _live >= SettingsManager.max_emitters():
		return null
	var node := scene.instantiate()
	var emitter := node as ParticleEmitter
	if emitter == null:
		push_warning("ParticleEmitter.spawn: the scene's root needs the ParticleEmitter script")
		node.free()
		return null
	if radius >= 0.0:
		emitter.area_radius = radius
	if SettingsManager.low_effects:
		emitter.amount_ratio = SettingsManager.LOW_PARTICLE_RATIO
	_live += 1
	emitter.tree_exiting.connect(func() -> void: _live -= 1, CONNECT_ONE_SHOT)
	if follow:
		emitter.follow_target = at
	level_of(at).add_child(emitter)
	emitter.global_position = at.global_position + emitter.offset
	return emitter

## Where effects spawned at a node belong: the level, so they outlive the node and are freed with the
## room.
## GameManager.spawn_parent(), without naming GameManager: it preloads rooms, chests and enemies, so any
## of those with an emitter in its scene would make this script depend on itself and not compile
static func level_of(node: Node) -> Node:
	var tree := node.get_tree()
	var game_manager := tree.get_first_node_in_group("game_manager")
	if game_manager != null:
		return game_manager.spawn_parent(node)
	return tree.current_scene if tree.current_scene else tree.root

func _on_finished() -> void:
	if free_when_done:
		queue_free()
