class_name Enemy
extends CharacterBody3D

signal killed

func _ready() -> void:
	DebugUI.print("Enemy " + name + " initialized")


func _physics_process(_delta: float) -> void:
	if DebugUI.visible:
		if Input.is_action_just_pressed("interact"):
			killed.emit()
			queue_free()
	move_and_slide()
