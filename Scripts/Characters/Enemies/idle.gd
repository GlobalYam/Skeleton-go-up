class_name EnemyIdle
extends State

@export var enemy: CharacterBody3D
@export var anim_player: AnimationPlayer
@export var move_speed: float = 10

var move_direction: Vector3
var wander_time: float
var idle_time: float
var player: Player


func randomize_wander():
	move_direction = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0).normalized()
	wander_time = randf_range(1, 3)
	idle_time = randf_range(1, 3)


func enter():
	randomize_wander()
	player = get_tree().get_first_node_in_group("player")


func update(delta: float):
	if wander_time > 0:
		wander_time -= delta
	elif idle_time > 0:
		idle_time -= delta
		move_direction = Vector3.ZERO
	else:
		randomize_wander()


func physics_update(delta: float):
	if enemy and idle_time > 0:
		enemy.velocity = move_direction * move_speed
	if enemy.velocity.length() > 0:
		anim_player.play("wander")
	else:
		anim_player.play("RESET")

	if not player:
		return
	var direction = player.global_position - enemy.global_position

	if direction.length() < 100:
		state_transitioned.emit(self, "follow")
