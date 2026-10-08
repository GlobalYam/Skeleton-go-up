class_name Enemy
extends CharacterBody3D

signal killed

@onready var nav_agent = $NavigationAgent3D

@export var stats: SlimeStats
@export var weapon: Weapon
## Damage the enemy shrugs off before a hit staggers it into its hurt state. 0 means every hit staggers
@export var stance: float = 0.0
## Cash the player gets for killing this enemy
@export var cash_reward: int = 1

func _ready() -> void:
	DebugUI.print("Enemy " + name + " initialized")
	# Every enemy needs its own copy, otherwise all enemies of a type share one health pool
	stats = stats.duplicate()
	stats.current_health = stats.total_max_health


func _physics_process(_delta: float) -> void:
	if DebugUI.visible:
		if Input.is_action_just_pressed("interact"):
			killed.emit()
			print("slime death")
			queue_free()
	move_and_slide()

func attack(direction: Vector3):
	weapon.attack(direction)
