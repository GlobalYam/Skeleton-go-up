class_name BreakableAsset
extends Node3D

## A model that can shatter. Each asset links its own broken counterpart, so the rest of the prop
## logic only has to call explode()

## Scene whose direct children are the RigidBody3D pieces, each with its mesh first and shape second
@export var broken_model: PackedScene

# The pieces' convex shapes per broken scene, one per piece in child order, shared by every pot
# of that kind. Working them out takes about 1.5 ms a pot, so it is done once, when the first pot
# of a kind is ready (with the room), not on every break
static var _piece_shapes := {}

func _ready() -> void:
	_shapes_for(broken_model)

## Swaps this model for its broken pieces. Higher intensity makes them fly harder
func explode(intensity: float) -> void:
	var broken_model_inst: Node3D = broken_model.instantiate()
	var shapes := _shapes_for(broken_model)
	var pieces := broken_model_inst.get_children()
	# Set before the pieces enter the physics world
	for i in pieces.size():
		var piece := pieces[i] as RigidBody3D
		piece.collision_layer = 0
		var piece_shape: CollisionShape3D = piece.get_child(1)
		piece_shape.shape = shapes[i]
	get_parent().add_child(broken_model_inst)
	broken_model_inst.transform = transform

	for piece: RigidBody3D in pieces:
		var piece_mesh: MeshInstance3D = piece.get_child(0)
		piece.apply_central_impulse(piece_mesh.position * intensity)

	queue_free()

# The imported concave shapes fall through mesh colliders such as CSG floors, so every piece gets a
# convex shape made from its mesh
static func _shapes_for(scene: PackedScene) -> Array:
	if scene == null:
		return []
	if not _piece_shapes.has(scene):
		var shapes := []
		var broken := scene.instantiate()
		for piece in broken.get_children():
			var piece_mesh: MeshInstance3D = piece.get_child(0)
			shapes.append(piece_mesh.mesh.create_convex_shape())
		broken.free()
		_piece_shapes[scene] = shapes
	return _piece_shapes[scene]
