class_name Enemy
extends CharacterBody3D

@export var speed = 5

@onready var nav_agent = $NavigationAgent3D

func _ready() -> void:
	DebugUI.print("Enemy " + name + " initialized")


func _physics_process(_delta: float) -> void:
	move_and_slide()
