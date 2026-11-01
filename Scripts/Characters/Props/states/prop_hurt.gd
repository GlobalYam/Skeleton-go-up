extends State
class_name PropHurt

## Seconds the prop is stunned after a hit before it goes back to idle
@export var stun_time := 1.0

var prop: Prop
var stun: float

func enter():
	prop = get_parent().character
	prop.velocity = Vector3.ZERO
	stun = stun_time

func physics_update(_delta: float):
	if stun >= 0:
		stun -= _delta
	else:
		state_transitioned.emit(self, "propidle")
