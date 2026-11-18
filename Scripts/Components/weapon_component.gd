extends Node
class_name Weapon

@export var attack_scene : PackedScene = preload("res://Scenes/Dynamics/Attack.tscn")

@export var attack_distance := 1.5
## Forward speed the attack adds on top of the wielder's velocity
@export var attack_speed := 1.0
@export var cooldown := 0.4
## Colour the attack's swing is tinted with, white leaves it as drawn
@export var attack_tint := Color.WHITE

@onready var source: Character = get_owner()

var can_attack := true

## direction is the world-space direction the wielder wants to attack in, only the horizontal part is used.
## Falls back to the wielder's forward (-Z) if no direction is given
func attack(direction := Vector3.ZERO) -> void:
	if not can_attack:
		return
	can_attack = false
	get_tree().create_timer(cooldown).timeout.connect(func(): can_attack = true)

	var forward := Vector3(direction.x, 0, direction.z)
	if forward.is_zero_approx():
		forward = -source.global_basis.z
		forward.y = 0
	forward = forward.normalized()

	var spawned_attack : Attack = attack_scene.instantiate()
	spawned_attack.source = source
	# Players and enemies both carry their attack stat in stats
	spawned_attack.damage = source.stats.total.attack
	
	# Added to the level, not the wielder, so it stays where it spawned and is freed with the level.
	# Must be in the tree before setting global_position
	GameManager.spawn_parent(self).add_child(spawned_attack)
	spawned_attack.global_position = source.global_position + forward * attack_distance
	spawned_attack.look_at(spawned_attack.global_position + forward, Vector3.UP)
	spawned_attack.swing.modulate = attack_tint

	# Only inherit horizontal velocity, no gravity
	# this is currently pre-collision velocity so hugging walls makes attacks weird, might not really matter
	var inherited_velocity := Vector3(source.velocity.x, 0, source.velocity.z)
	spawned_attack.velocity = inherited_velocity + forward * attack_speed
	DebugUI.print("Attack Confirm")
