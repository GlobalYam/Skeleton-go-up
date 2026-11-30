extends Node3D
class_name DamageNumberComponent

@onready var label: Label3D = $Label3D

@export var label_x: float = -0.75
@export var label_y: float = 0.75
@export var label_z: float = 0.0

var timer: float = 0.0
var old_amount: float = 0

func _ready() -> void:
	label.position.y = get_parent().scale.y + 2.5


func _process(delta: float) -> void:
	label.rotation = Vector3(label_x, label_y, label_z)
	label.rotation -= get_parent().rotation
	if timer > 0:
		timer -= delta
	else:
		label.text = ""
		pass


func _on_health_component_hit(amount: float) -> void:
	
	if timer > 0:
		amount += old_amount
	old_amount = amount
	timer = 1
	label.text = str(roundi(amount))
