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

## Frees the emitter once a burst has played out, or once a followed node is gone and the last
## particles have faded
@export var free_when_done := true

# Whether follow_target was ever set, so losing it later stops the emitter
var _was_following := false

func _ready() -> void:
	apply_area()
	if mode == Mode.BURST:
		one_shot = true
		finished.connect(_on_finished)
		restart()
	else:
		emitting = true

func _physics_process(_delta: float) -> void:
	if is_instance_valid(follow_target):
		_was_following = true
		global_position = follow_target.global_position + offset
	elif _was_following:
		# The followed node is gone: no new particles, the last ones play out
		_was_following = false
		emitting = false
		if free_when_done:
			get_tree().create_timer(lifetime / speed_scale).timeout.connect(queue_free)

## Puts the area settings on a copy of the process material, so emitters made from one scene never
## change each other's area. Call it again after changing the area exports in code
func apply_area() -> void:
	var source := process_material as ParticleProcessMaterial
	if source == null:
		return
	var material := source.duplicate() as ParticleProcessMaterial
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
	process_material = material

## Spawns a ParticleEmitter scene at a node, in the level, so the effect outlives the node and is
## still freed with the room. radius below 0 keeps the scene's own area_radius. With follow, the
## emitter moves with the node until it is gone. Null if the scene's root is not a ParticleEmitter
static func spawn(scene: PackedScene, at: Node3D, radius := -1.0, follow := false) -> ParticleEmitter:
	if scene == null or at == null:
		return null
	var node := scene.instantiate()
	var emitter := node as ParticleEmitter
	if emitter == null:
		push_warning("ParticleEmitter.spawn: the scene's root needs the ParticleEmitter script")
		node.free()
		return null
	if radius >= 0.0:
		emitter.area_radius = radius
	if follow:
		emitter.follow_target = at
	GameManager.spawn_parent(at).add_child(emitter)
	emitter.global_position = at.global_position + emitter.offset
	return emitter

func _on_finished() -> void:
	if free_when_done:
		queue_free()
