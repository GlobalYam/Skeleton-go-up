extends State
class_name GargoyleEnemyIdle

## A gargoyle never falls or navigates, so this replaces EnemyIdle. It is the state the
## StateMachine starts in and the state EnemyHurt returns to after a stagger. It waits a
## moment, then hands over to the stationary combat state.

@export var idle_time := 0.25

var gargoyle: GargoyleEnemy
var timer: float

func enter():
	gargoyle = get_parent().character
	gargoyle.velocity = Vector3.ZERO
	timer = 0.0

func physics_update(delta: float):
	gargoyle.velocity = Vector3.ZERO
	timer += delta
	if timer >= idle_time:
		state_transitioned.emit(self, "enemycombat")
