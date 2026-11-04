class_name BreakableAsset
extends Node3D

## A model that can shatter. Each asset links its own broken counterpart, so the rest of the prop
## logic only has to call explode()

## Scene whose direct children are the RigidBody3D pieces, each with its mesh first and shape second
@export var broken_model: PackedScene

## Swaps this model for its broken pieces. Higher intensity makes them fly harder
func explode(intensity: float) -> void:
	var broken_model_inst: Node3D = broken_model.instantiate()
	get_parent().add_child(broken_model_inst)
	broken_model_inst.transform = transform

	for piece: RigidBody3D in broken_model_inst.get_children():
		piece.collision_layer = 0
		var piece_mesh: MeshInstance3D = piece.get_child(0)
		var piece_shape: CollisionShape3D = piece.get_child(1)
		# The imported concave shapes fall through mesh colliders such as CSG floors
		piece_shape.shape = piece_mesh.mesh.create_convex_shape()
		piece.apply_central_impulse(piece_mesh.position * intensity)

	queue_free()
