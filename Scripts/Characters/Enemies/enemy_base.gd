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

## Seconds the windup lasts. From the weapon; an enemy without one, such as the gargoyle, overrides it
func get_windup_time() -> float:
	return weapon.data.windup_time

## Seconds the enemy stands still after striking: the weapon's cooldown, so the next windup only
## starts once the weapon can attack again
func get_recovery_time() -> float:
	return weapon.get_cooldown()
