extends State
class_name  PropIdle

## Starting point for a prop's behavious

var prop: Prop
var player: Player

func enter():
	prop = get_parent().character
	player = get_tree().get_first_node_in_group("player")

func physics_update(_delta: float):
	if not prop.is_on_floor():
		prop.velocity += prop.get_gravity() * _delta
	else:
		prop.velocity = Vector3.ZERO
