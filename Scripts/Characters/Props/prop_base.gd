class_name Prop
extends Character

## Group of the props that auras and pulses hit like an enemy: the training dummy. The rest, such as
## pots, are only broken by attacks that hit props
const AURA_TARGET_GROUP := &"aura_target"

signal killed

#@onready var nav_agent = $NavigationAgent3D

# Weapons not yet used, disabled currently 
#@export var weapon: Weapon
@export var prop_model: Node3D

func _ready() -> void:
	DebugUI.print("Prop " + name + " initialized")
	health.fill()

func _physics_process(_delta: float) -> void:
	#if DebugUI.visible:
	#	if Input.is_action_just_pressed("interact"):
	#		killed.emit()
	#		queue_free()
	#move_and_slide()
	pass

#func attack(direction: Vector3):
#	if weapon:
#		weapon.attack(direction)
