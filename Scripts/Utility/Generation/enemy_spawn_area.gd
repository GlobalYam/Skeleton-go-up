class_name EnemySpawnArea
extends Area3D

## A box where BaseRoom may spawn enemies. Place it slightly above the floor and scale the node to
## cover the floor enemies may appear on; the editor shows its box. Enemies spawn at a random spot
## inside it and fall to the floor. Only marks space: physics is off.

## A random spot inside the box, in world space. Follows the node's position, rotation and scale
func random_point() -> Vector3:
	var box := ($CollisionShape3D.shape as BoxShape3D).size
	var local := Vector3(randf_range(-0.5, 0.5) * box.x, randf_range(-0.5, 0.5) * box.y, randf_range(-0.5, 0.5) * box.z)
	return $CollisionShape3D.global_transform * local
