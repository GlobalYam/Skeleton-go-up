class_name AttackTrailStrategy
extends AttackStrategy

## Gives every attack a particle trail, such as the Can's crackle. An example of an attack strategy
## that only changes the look: it adds a node in on_spawn and leaves the damage alone.
## The trail is added to the level and follows the attack (AttackTrail script on the scene), so it
## lingers after the attack is gone and is still freed with the room

## A particle scene whose root has the AttackTrail script, or is a Continuous ParticleEmitter, with
## Local Coords off, so its particles stay behind as the attack moves. For example crackle_trail.tscn
## or sparkle.tscn in Scenes/Dynamics/
@export var trail_scene: PackedScene
## Where the trail sits relative to the attack's position, which is its centre
@export var offset := Vector3.ZERO

# [scene's process material, colour] -> the tinted copy, see on_spawn()
static var _tinted_materials := {}

func on_spawn(attack: Attack) -> void:
	if trail_scene == null:
		return
	var node := trail_scene.instantiate()
	var trail := node as GPUParticles3D
	if node is AttackTrail:
		node.target = attack
		node.offset = offset
	elif node is ParticleEmitter:
		node.follow_target = attack
		node.offset = offset
	else:
		push_warning("AttackTrailStrategy: trail_scene's root needs the AttackTrail or ParticleEmitter script")
		node.free()
		return
	# Same colour as the swing (the weapon's attack_tint). A copy of the material per colour, so
	# attacks with different tints don't recolour each other's trails, shared by every attack of
	# that colour rather than one per attack
	if trail.process_material is ParticleProcessMaterial:
		var key := [trail.process_material, attack.swing.modulate]
		if not _tinted_materials.has(key):
			var material := trail.process_material.duplicate() as ParticleProcessMaterial
			material.color = attack.swing.modulate
			_tinted_materials[key] = material
		trail.process_material = _tinted_materials[key]
	GameManager.spawn_parent(attack).add_child(trail)
	trail.global_position = attack.global_position + offset
