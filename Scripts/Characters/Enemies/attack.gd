class_name EnemyAttack
extends State

var enemy: CharacterBody3D
var anim_player: AnimationPlayer
var ability_container: AbilityContainer

var ability: EnemyAbility
var player: Player
var attack_timer: float = 0.0
var animation_finished: bool = false


func set_references(p_enemy: CharacterBody3D, p_anim_player: AnimationPlayer, p_ability_container: AbilityContainer) -> void:
	enemy = p_enemy
	anim_player = p_anim_player
	ability_container = p_ability_container


func enter() -> void:
	enemy.velocity = Vector3.ZERO
	player = get_tree().get_first_node_in_group("player")
	ability = ability_container.get_ability()
	animation_finished = false
	
	if ability and player and anim_player and anim_player.has_animation(ability.animation_name):
		anim_player.play(ability.animation_name)
		# Connect to animation_finished signal
		if anim_player.has_signal("animation_finished"):
			anim_player.animation_finished.connect(Callable(self, "_on_animation_finished"))
		DebugUI.print("Enemy Attack started: " + ability.name)
	else:
		# No ability or animation - immediate transition back
		attack_timer = 0.5
		DebugUI.print("Enemy Attack: no ability/animation, quick return")


func _on_animation_finished(anim_name: String) -> void:
	if anim_name == ability.animation_name:
		animation_finished = true
		if anim_player.has_signal("animation_finished"):
			anim_player.animation_finished.disconnect(Callable(self, "_on_animation_finished"))
		if ability and player:
			ability.execute(enemy, player)
		attack_timer = ability.cooldown_timer if ability else 1.0


func exit():
	if anim_player and anim_player.has_signal("animation_finished"):
		var callable = Callable(self, "_on_animation_finished")
		if anim_player.is_connected("animation_finished", callable):
			anim_player.animation_finished.disconnect(callable)


func update(delta: float):
	if animation_finished:
		attack_timer -= delta
		if attack_timer <= 0:
			state_transitioned.emit(self, "follow")
	elif not ability or not player:
		# Fallback if no ability/player
		attack_timer -= delta
		if attack_timer <= 0:
			state_transitioned.emit(self, "follow")
