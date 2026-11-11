extends State
class_name GargoyleEnemyCombat

## The gargoyle's stationary combat state. It never asks the NavigationAgent for a path and
## never sets a velocity: it faces the player, waits out the shot interval and checks range and
## line of sight. A successful check leads into the windup, which is the only way to shoot.

var gargoyle: GargoyleEnemy
var player: Node3D
var cooldown: float

func enter():
	gargoyle = get_parent().character
	gargoyle.velocity = Vector3.ZERO
	player = get_tree().get_first_node_in_group("player")
	cooldown = gargoyle.attack_interval

func physics_update(delta: float):
	gargoyle.velocity = Vector3.ZERO
	cooldown = maxf(cooldown - delta, 0.0)

	if player == null:
		player = get_tree().get_first_node_in_group("player")
	if player == null:
		return

	gargoyle.face_toward(player.global_position, delta)

	if cooldown > 0.0:
		return

	var flat_to_player := player.global_position - gargoyle.global_position
	flat_to_player.y = 0.0
	if flat_to_player.length() > gargoyle.attack_range:
		return
	if not gargoyle.has_line_of_sight(player):
		return

	state_transitioned.emit(self, "enemywindup")
