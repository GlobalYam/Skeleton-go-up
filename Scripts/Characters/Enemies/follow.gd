class_name EnemyFollow
extends State

var enemy: CharacterBody3D
var anim_player: AnimationPlayer
var ability_container: AbilityContainer

@export var move_speed: float = 8.0
@export var max_follow_range: float = 15.0
@export var min_attack_range: float = 2.0

var player: Player


func set_references(p_enemy: CharacterBody3D, p_anim_player: AnimationPlayer, p_ability_container: AbilityContainer) -> void:
	enemy = p_enemy
	anim_player = p_anim_player
	ability_container = p_ability_container


func enter():
	player = get_tree().get_first_node_in_group("player")
	if anim_player and anim_player.has_animation("walk"):
		anim_player.play("walk")
	DebugUI.print("Enemy entered Follow state")


func exit():
	if anim_player:
		anim_player.stop()


func physics_update(delta: float):
	if not enemy:
		return
	
	if not player:
		player = get_tree().get_first_node_in_group("player")
		if not player:
			state_transitioned.emit(self, "idle")
			return
	
	var direction = player.global_position - enemy.global_position
	var horizontal_dist = Vector2(direction.x, direction.z).length()
	
	# Move towards player if outside attack range
	if horizontal_dist > min_attack_range:
		var move_dir = Vector3(direction.x, 0, direction.z).normalized()
		enemy.velocity.x = move_toward(enemy.velocity.x, move_dir.x * move_speed, move_speed * 2)
		enemy.velocity.z = move_toward(enemy.velocity.z, move_dir.z * move_speed, move_speed * 2)
	else:
		# Stop and transition to attack
		enemy.velocity.x = move_toward(enemy.velocity.x, 0, move_speed * 4)
		enemy.velocity.z = move_toward(enemy.velocity.z, 0, move_speed * 4)
		state_transitioned.emit(self, "attack")
		return
	
	# Check if player is too far - return to idle
	if horizontal_dist > max_follow_range:
		state_transitioned.emit(self, "idle")
