class_name Enemy
extends CharacterBody3D

signal killed

@onready var nav_agent = $NavigationAgent3D

@export var stats: SlimeStats
@export var weapon: Weapon

func _ready() -> void:
	DebugUI.print("Enemy " + name + " initialized")
	stats.current_health += stats.total_max_health


func _physics_process(_delta: float) -> void:
	if DebugUI.visible:
		if Input.is_action_just_pressed("interact"):
			killed.emit()
			print("slime death")
			queue_free()
	move_and_slide()

func attack(direction: Vector3):
	weapon.attack(direction)
