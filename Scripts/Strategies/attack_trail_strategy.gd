class_name AttackTrailStrategy
extends AttackStrategy

## Gives every attack a particle trail, such as the Can's crackle. An example of an attack strategy
## that only changes the look: it adds a node in on_spawn and leaves the damage alone.
## The trail is added to the level and follows the attack (AttackTrail script on the scene), so it
## lingers after the attack is gone and is still freed with the room

## A particle scene whose root has the AttackTrail script and Local Coords off, so its particles
## stay behind as the attack moves. For example Scenes/Dynamics/crackle_trail.tscn
@export var trail_scene: PackedScene
## Where the trail sits relative to the attack's origin, which is at the wielder's feet.
## The swing sprite is 1 m up
@export var offset := Vector3(0.0, 1.0, 0.0)

func on_spawn(attack: Attack) -> void:
	if trail_scene == null:
		return
	var node := trail_scene.instantiate()
	var trail := node as AttackTrail
	if trail == null:
		push_warning("AttackTrailStrategy: trail_scene's root needs the AttackTrail script")
		node.free()
		return
	trail.target = attack
	trail.offset = offset
	# Same colour as the swing (the weapon's attack_tint). A copy of the material, so attacks
	# with different tints don't recolour each other's trails
	if trail.process_material is ParticleProcessMaterial:
		var material := trail.process_material.duplicate() as ParticleProcessMaterial
		material.color = attack.swing.modulate
		trail.process_material = material
	GameManager.spawn_parent(attack).add_child(trail)
	trail.global_position = attack.global_position + offset
