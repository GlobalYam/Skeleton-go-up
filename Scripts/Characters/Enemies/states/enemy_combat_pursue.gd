extends State
class_name EnemyCombatPursue

## Picks a point near the player it can attack from and moves to it. 
## Attacks the player when within reach
## Return to cobat idle when at goalpoint

## The angle of the goal relative to enemy and player in degrees. 
## See Enemy.choose_point_in_range
@export var flank_angle := 90.0

## Stuck timer: how long the enemy can stay stuck (not moving) until it gives up
@export var stuck_time_max = 0.2 
@onready var stuck_time_current = stuck_time_max

var player: Player
var enemy: Enemy

func enter():
	enemy = get_parent().character
	player = get_tree().get_first_node_in_group("player")
	stuck_time_current = stuck_time_max
	if player:
		enemy.nav_agent.set_target_position(
			enemy.choose_point_in_range(player, enemy.get_attack_reach(), flank_angle))

func physics_update(_delta: float):
	if !enemy.is_on_floor():
		state_transitioned.emit(self, "enemyidle")
		return
	enemy.velocity = Vector3.ZERO
	
	# Without player, wait in idle until one is found
	if player == null:
		state_transitioned.emit(self, "enemycombatidle")
		return

	# If the player comes within attack reach, stop and attack
	if enemy.target_in_reach(player):
		state_transitioned.emit(self, "enemywindup")
		return
	
	# Check if stuck, if stuck for long enough, 
	var real_velocity := enemy.get_real_velocity();
	var speed := real_velocity.length();
	if speed < enemy.stats.total.move_speed * 0.2:
		stuck_time_current -= _delta
		if stuck_time_current <= 0:
			state_transitioned.emit(self, "enemycombatidle")
			return
	else:
		# reset when movement is back to regular
		stuck_time_current = stuck_time_max
	
	# When done, go to idle
	if enemy.nav_agent.is_navigation_finished():
		state_transitioned.emit(self, "enemycombatidle")
		return
	var next_nav_point: Vector3 = enemy.nav_agent.get_next_path_position()
	enemy.face_point(next_nav_point)
	enemy.velocity = (next_nav_point - enemy.global_position).normalized() * enemy.stats.total.move_speed
