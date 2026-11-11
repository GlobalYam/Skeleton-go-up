class_name Enemy
extends Character

signal killed

@onready var nav_agent = $NavigationAgent3D
## Whether this enemy is part of the count that must reach zero to clear its room
@export var counts_toward_room_clear: bool = true
## If not counted, remove this enemy when the counted enemies clear the room
@export var despawn_when_room_cleared: bool = false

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
