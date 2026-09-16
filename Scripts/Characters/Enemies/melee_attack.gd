class_name MeleeAttack
extends EnemyAbility

@export var melee_visual_scene: PackedScene
@export var attack_offset_distance: float = 2.0
@export var damage: float = 10.0


func execute(enemy: Enemy, player: Player) -> void:
	if not melee_visual_scene:
		DebugUI.print("MeleeAttack: no visual scene assigned")
		return
	
	var melee_attack = melee_visual_scene.instantiate()
	var direction_to_player = (player.global_position - enemy.global_position).normalized()
	# Flatten to horizontal
	direction_to_player.y = 0
	direction_to_player = direction_to_player.normalized()
	
	melee_attack.global_position = enemy.global_position + (direction_to_player * attack_offset_distance)
	melee_attack.look_at(player.global_position, Vector3.UP)
	
	get_tree().current_scene.add_child(melee_attack)
	
	# If the visual has an Area3D for damage, we could trigger it here
	# For now just spawn the visual
	DebugUI.print("MeleeAttack executed at " + str(melee_attack.global_position))
