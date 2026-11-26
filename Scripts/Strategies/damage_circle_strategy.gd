class_name DamageCircleStrategy
extends Strategy

## Damages every enemy inside a circle around the holder, once every tick_interval seconds.
## The circle is a DamageCircle node under the holder: this resource is shared by every holder,
## so the timer and the visual live on the node.

## Radius in metres, measured on the ground plane
@export_range(0.1, 20.0, 0.1) var radius := 3.0
## Damage each enemy takes per tick
@export_range(0.0, 100.0, 0.1) var damage_per_tick := 1.0
## Seconds between ticks
@export_range(0.05, 10.0, 0.05) var tick_interval := 0.5
## How much a tick counts towards staggering an enemy. 0 stops a fast circle from stun-locking
@export_range(0.0, 10.0, 0.1) var stance_multiplier := 0.0
## Optional visual, placed at the holder's feet. A ParticleEmitter with a Ring area suits it
@export var effect_scene: PackedScene
## How high the visual sits above the holder's origin
@export var effect_offset := Vector3(0.0, 0.1, 0.0)


func on_added(character: Node3D, source: Variant) -> void:
	if character == null:
		return
	var circle := DamageCircle.new()
	circle.name = "DamageCircle"
	circle.radius = radius
	circle.damage_per_tick = damage_per_tick
	circle.tick_interval = tick_interval
	circle.stance_multiplier = stance_multiplier
	circle.effect_scene = effect_scene
	circle.effect_offset = effect_offset
	circle.source = source
	circle.strategy = self
	character.add_child(circle)


func on_removed(character: Node3D, source: Variant) -> void:
	if character == null:
		return
	for child in character.get_children():
		if child is DamageCircle \
				and is_same(child.source, source) \
				and is_same(child.strategy, self):
			child.queue_free()
