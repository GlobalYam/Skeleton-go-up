class_name Enemy
extends CharacterBody3D

signal killed

@onready var nav_agent = $NavigationAgent3D

@onready var stats: StatsComponent = StatsComponent.find_on(self)
@onready var health: HealthComponent = HealthComponent.find_on(self)
@export var weapon: Weapon
## Cash the player gets for killing this enemy
@export var cash_reward: int = 1

func _ready() -> void:
	DebugUI.print("Enemy " + name + " initialized")
	health.fill()


func _physics_process(_delta: float) -> void:
	if DebugUI.visible:
		if Input.is_action_just_pressed("interact"):
			killed.emit()
			queue_free()
	move_and_slide()

func attack(direction: Vector3):
	weapon.attack(direction)
