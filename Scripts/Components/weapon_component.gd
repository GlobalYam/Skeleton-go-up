extends Node
class_name Weapon

@export var attack_scene : PackedScene = preload("res://Scenes/Dynamics/Attack.tscn")

@export var attack_distance := 1.5
## Forward speed the attack adds on top of the wielder's velocity
@export var attack_speed := 1.0
@export var cooldown := 0.4
## Node whose rotation decides the attack direction, e.g. the character's model. Defaults to the wielder
@export var facing_node : Node3D
## Godot's forward is -Z. Enable if the facing node's front is +Z (like the player's skeleton)
@export var facing_positive_z := false

@onready var source : CharacterBody3D = get_owner()

var can_attack := true

func _ready() -> void:
	var parent = get_parent()
	if facing_node == null:
		facing_node = source

func attack() -> void:
	if not can_attack:
		return
	can_attack = false
	get_tree().create_timer(cooldown).timeout.connect(func(): can_attack = true)

	# kinda bad and hacky currently, hopefully changed in the future
	var forward := facing_node.global_basis.z if facing_positive_z else -facing_node.global_basis.z
	forward.y = 0
	forward = forward.normalized()

	var spawned_attack : Attack = attack_scene.instantiate()
	spawned_attack.source = source
	
	# Added to the level, not the wielder, so it stays where it spawned.
	# Must be in the tree before setting global_position
	get_tree().current_scene.add_child(spawned_attack) 
	spawned_attack.global_position = source.global_position + forward * attack_distance
	spawned_attack.look_at(spawned_attack.global_position + forward, Vector3.UP)

	# Only inherit horizontal velocity, no gravity
	# this is currently pre-collision velocity so hugging walls makes attacks weird, might not really matter
	var inherited_velocity := Vector3(source.velocity.x, 0, source.velocity.z) 
	spawned_attack.velocity = inherited_velocity + forward * attack_speed
	DebugUI.print("Attack Confirm")
