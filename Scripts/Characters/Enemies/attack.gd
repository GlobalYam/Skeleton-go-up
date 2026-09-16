class_name EnemyAttack
extends State

@export var enemy: Enemy
@export var anim_player: AnimationPlayer
@export var ability_container: AbilityContainer

var ability: EnemyAbility
var player: Player
var attack_timer: float = 1.0


func enter():
	enemy.velocity = Vector3.ZERO
	player = get_tree().get_first_node_in_group("player")
	ability = ability_container.get_ability()
	if ability and player:
		if anim_player.has_animation(ability.animation_name):
			anim_player.play(ability.animation_name)
		await anim_player.animation_finished
		DebugUI.print(ability.name)
		ability.execute(enemy, player)

		attack_timer = 1.0
	else:
		attack_timer = 0.0


func update(delta: float):
	attack_timer -= delta
	if attack_timer <= 0:
		attack_timer = 1
		state_transitioned.emit(self, "follow")
