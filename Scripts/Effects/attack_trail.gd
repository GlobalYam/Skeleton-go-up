class_name AttackTrail
extends GPUParticles3D

## A particle trail that follows a target and stays behind after it is gone: it stops emitting,
## lets the last particles play out, then frees itself.

## The target to follow. Set by AttackTrailStrategy
var target: Node3D
## Where the trail sits relative to the target's origin
var offset := Vector3.ZERO

func _physics_process(_delta: float) -> void:
	if is_instance_valid(target):
		global_position = target.global_position + offset
		return
	# The target is gone: no new particles
	emitting = false
	set_physics_process(false)
	get_tree().create_timer(lifetime / speed_scale).timeout.connect(queue_free)
