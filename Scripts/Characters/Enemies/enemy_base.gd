class_name Enemy
extends CharacterBody3D

@export var speed = 5


func _ready() -> void:
	DebugUI.print("Enemy " + name + " initialized")


func _physics_process(_delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * _delta
	move_and_slide()
