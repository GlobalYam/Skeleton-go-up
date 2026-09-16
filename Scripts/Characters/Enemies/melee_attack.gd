class_name MeleeAttack
extends EnemyAbility

@export var melee_visual_scene: PackedScene
@export var attack_offset_distance: float = 15.0


func execute(enemy: Enemy, player: Player) -> void:
	var melee_attack = melee_visual_scene.instantiate()
	var direction_to_player = (player.global_position - enemy.global_position).normalized()
	melee_attack.global_position = enemy.global_position + (direction_to_player * attack_offset_distance)
	get_tree().current_scene.add_child(melee_attack)
