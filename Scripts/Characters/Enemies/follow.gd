class_name EnemyFollow
extends State

@export var enemy: CharacterBody3D
@export var anim_player: AnimationPlayer
@export var move_speed: float = 30
@export var max_follow_range: int = 125
@export var min_attack_range: int = 50

var player: Player


func enter():
	player = get_tree().get_first_node_in_group("player")
	anim_player.play("wander")


func exit():
	anim_player.stop()


func physics_update(delta: float):
	if not player:
		state_transitioned.emit(self, "idle")
		return
		
	var direction = player.global_position - enemy.global_position

	if direction.length() > min_attack_range:
		enemy.velocity = direction.normalized() * move_speed
	else:
		state_transitioned.emit(self, "attack")

	if direction.length() > max_follow_range:
		state_transitioned.emit(self, "idle")
