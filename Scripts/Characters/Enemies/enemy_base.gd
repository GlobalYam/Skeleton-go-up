class_name Enemy
extends CharacterBody3D


func _ready() -> void:
	DebugUI.print("Enemy " + name + " initialized")


func _physics_process(_delta: float) -> void:
	move_and_slide()
