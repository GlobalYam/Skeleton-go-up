extends State
class_name EnemyWindup

var player: Player
var enemy: Enemy
var windup_timer: float

func enter():
	enemy = get_parent().character
	player = get_tree().get_first_node_in_group("player")
	windup_timer = 0.0
	AudioManager.play_audio_at_location(enemy.global_position, SoundEffect.SOUND_EFFECT_TYPE.LILGUY_LAUGH)
	SoundEffect.SOUND_EFFECT_TYPE.keys()
	


# The windup only, as long as the enemy's weapon says. The strike itself is made by EnemyRecovery, which this state leads into
func physics_update(_delta: float):
	if !enemy.is_on_floor():
		state_transitioned.emit(self, "enemyidle")
		return
	enemy.velocity = Vector3.ZERO
	if player:
		# Keeps turning toward the player for the whole windup
		enemy.nav_agent.set_target_position(player.global_position)
		enemy.look_at(Vector3(player.global_position.x, enemy.global_position.y, player.global_position.z), Vector3.UP)
	windup_timer += _delta
	if windup_timer >= enemy.get_windup_time():
		state_transitioned.emit(self, "enemyrecovery")
