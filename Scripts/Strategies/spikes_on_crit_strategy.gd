class_name SpikesOnCritStrategy
extends AttackStrategy

## On a critical hit, spikes burst out of the enemy hit: count small, fast attacks flying away
## from it, evenly spread at a random angle. They belong to the attacker, so they can hit other
## enemies but never the attacker, and never the enemy they came out of. They stop at walls and
## have no strategies of their own, so a spike can't crit or set off more spikes. The Mace's
## built-in effect (in its WeaponData)

## How many spikes burst out
@export var count: int = 3
## Damage each spike deals
@export var spike_damage: float = 2.0
## Metres per second
@export var speed: float = 12.0
## Seconds each spike flies
@export var lifetime: float = 0.4
## Width and length of each spike in metres
@export var size := Vector2(1.0, 1.5)
@export var tint := Color(1.0, 0.85, 0.6)

func modify_hit_damage(attack: Attack, target: Node3D, damage: float) -> float:
	var source := attack.get_source()
	if attack.is_crit_hit and count > 0 and source != null:
		# Deferred: new hitboxes can't be added during the physics callback that reported this hit.
		# The position is taken now, as a killing crit frees the target before then
		_burst.call_deferred(source, target, target.global_position, GameManager.spawn_parent(target))
	return damage

func _burst(source: Character, target: Node3D, at: Vector3, parent: Node) -> void:
	if not is_instance_valid(parent) or not is_instance_valid(source):
		return
	var start := randf() * TAU
	for i in count:
		var angle := start + TAU * i / count
		var direction := Vector3(sin(angle), 0.0, cos(angle))
		var spike := Attack.create()
		spike.source = source
		spike.damage = spike_damage
		spike.size = size
		spike.lifetime = lifetime
		if is_instance_valid(target):
			spike.hit_bodies.append(target)
		spike.launch(parent, at + direction * 0.5 + Vector3.UP * Attack.DEFAULT_HEIGHT, direction)
		spike.velocity = direction * speed
		spike.swing.modulate = tint
