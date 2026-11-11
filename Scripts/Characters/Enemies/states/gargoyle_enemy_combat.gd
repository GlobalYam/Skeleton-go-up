extends State
class_name GargoyleEnemyCombat

## Tracking mode waits for a visible player in range. Static mode starts a shot
## cycle on its cooldown without looking for a target or rotating.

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
	if cooldown > 0.0:
		return
	
	if gargoyle.firing_mode == GargoyleEnemy.FiringMode.STATIC_DIRECTION:
		state_transitioned.emit(self, "enemywindup")
		return
	
	if player == null:
		player = get_tree().get_first_node_in_group("player")
	if player == null:
		return

	gargoyle.face_toward(player.global_position, delta)
	var flat_to_player := player.global_position - gargoyle.global_position
	flat_to_player.y = 0.0
	if flat_to_player.length() > gargoyle.attack_range:
		return
	if not gargoyle.has_line_of_sight(player):
		return

	state_transitioned.emit(self, "enemywindup")
