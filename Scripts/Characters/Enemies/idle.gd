class_name EnemyIdle
extends State

var enemy: CharacterBody3D
var anim_player: AnimationPlayer
var ability_container: AbilityContainer

@export var move_speed: float = 5.0
@export var detect_range: float = 10.0

var move_direction: Vector3 = Vector3.ZERO
var wander_time: float = 0.0
var idle_time: float = 0.0
var player: Player


func set_references(p_enemy: CharacterBody3D, p_anim_player: AnimationPlayer, p_ability_container: AbilityContainer) -> void:
	enemy = p_enemy
	anim_player = p_anim_player
	ability_container = p_ability_container


func randomize_wander():
	move_direction = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	wander_time = randf_range(2, 4)
	idle_time = randf_range(1, 3)


func enter():
	randomize_wander()
	player = get_tree().get_first_node_in_group("player")
	if anim_player and anim_player.has_animation("idle"):
		anim_player.play("idle")
	DebugUI.print("Enemy entered Idle state")


func update(delta: float):
	if wander_time > 0:
		wander_time -= delta
	elif idle_time > 0:
		idle_time -= delta
		move_direction = Vector3.ZERO
	else:
		randomize_wander()


func physics_update(delta: float):
	if not enemy:
		return
	
	# Movement
	if idle_time > 0:
		enemy.velocity.x = move_toward(enemy.velocity.x, 0, move_speed * 2)
		enemy.velocity.z = move_toward(enemy.velocity.z, 0, move_speed * 2)
	else:
		enemy.velocity.x = move_toward(enemy.velocity.x, move_direction.x * move_speed, move_speed)
		enemy.velocity.z = move_toward(enemy.velocity.z, move_direction.z * move_speed, move_speed)
	
	# Animation
	if anim_player:
		if enemy.velocity.length() > 0.1:
			if anim_player.has_animation("walk"):
				anim_player.play("walk")
			elif anim_player.has_animation("wander"):
				anim_player.play("wander")
		else:
			if anim_player.has_animation("idle"):
				anim_player.play("idle")
	
	# Check for player
	if not player:
		player = get_tree().get_first_node_in_group("player")
		return
	
	var direction = player.global_position - enemy.global_position
	# Only check horizontal distance
	var horizontal_dist = Vector2(direction.x, direction.z).length()
	
	if horizontal_dist < detect_range:
		state_transitioned.emit(self, "follow")
