extends State
class_name GargoyleEnemyWindup

## The telegraph before a shot. The gargoyle keeps facing the player for the whole windup and
## lights its muzzle. EnemyRecovery fires on the frame this state ends, so a stagger or death
## during the windup cancels the shot.

var gargoyle: GargoyleEnemy
var player: Node3D
var timer: float

func enter():
	gargoyle = get_parent().character
	gargoyle.velocity = Vector3.ZERO
	player = get_tree().get_first_node_in_group("player")
	timer = 0.0
	gargoyle.set_charging(true)

func exit():
	gargoyle.set_charging(false)

func physics_update(delta: float):
	gargoyle.velocity = Vector3.ZERO
	var is_static := gargoyle.firing_mode == GargoyleEnemy.FiringMode.STATIC_DIRECTION
	
	if not is_static:
		if player == null:
			player = get_tree().get_first_node_in_group("player")
		if player == null:
			state_transitioned.emit(self, "enemyidle")
			return
		gargoyle.face_toward(player.global_position, delta)

	timer += delta
	if timer < gargoyle.stats.total.windup_time:
		return

	if not is_static and not gargoyle.has_line_of_sight(player):
		state_transitioned.emit(self, "enemyidle")
		return

	state_transitioned.emit(self, "enemyrecovery")
