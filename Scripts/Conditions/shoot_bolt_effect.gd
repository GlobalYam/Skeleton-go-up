class_name ShootBoltEffect
extends ConditionEffect

## Fires one moving attack from the holder at the player, such as a boss's "Long-range targeted"
## cycle (on_expire). By default it is the wizard's swirl: an Attack with swirl_attack_frames that
## flies along the ground toward where the player is now (it does not home) and is stopped by walls.
## Hits only the player when an enemy fires it. See docs/enemies.md

@export var damage: float = 4.0
## Width and length in metres (5 times the wizard's 1.5 x 1.5)
@export var size := Vector2(7.5, 7.5)
## Seconds it flies before it is gone (the wizard's). With speed this is its range
@export var lifetime: float = 1.0
## Metres per second (3 times the wizard's attack_velocity of 18)
@export var speed: float = 54.0
## How much it counts towards staggering the player
@export var stance_multiplier: float = 1.0
@export var swing_frames: SpriteFrames = preload("res://Resources/AttackSprites/swirl_attack_frames.tres")
## The swirl's colour, unless match_cycle_color takes the cycle's
@export var tint := Color(1, 0.25, 0.25, 1)
## Run from a boss cycle (CycleData), the swirl takes the cycle's ring_color, so it matches the
## ring timer under the boss
@export var match_cycle_color := true
@export var sound := SoundEffect.SOUND_EFFECT_TYPE.UNASSIGNED_SOUND
@export var sound_volume_db := 0.0

func run(holder: Character, condition: Condition) -> void:
	var player := holder.get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var to_player := player.global_position - holder.global_position
	to_player.y = 0.0
	var direction := to_player.normalized() if not to_player.is_zero_approx() else Vector3.FORWARD
	var power := damage
	if holder.stats != null:
		power *= 1.0 + holder.stats.total.damage_percent / 100.0
	# Deferred, like SpawnAttackEffect: a hit can run conditions, and hitboxes can't be added then
	_fire.call_deferred(holder, holder.global_position, direction, power,
			CycleData.color_for(condition, tint) if match_cycle_color else tint)

# Untyped: the holder may be gone by now
func _fire(who: Variant, at: Vector3, direction: Vector3, power: float, color: Color) -> void:
	var holder := Character.if_valid(who)
	if holder == null or not holder.is_inside_tree():
		return
	var attack := Attack.create()
	attack.source = holder
	attack.damage = power
	attack.size = size
	attack.lifetime = lifetime
	attack.stance_multiplier = stance_multiplier
	attack.hits_props = false
	attack.expire_on_walls = true
	attack.inherit_velocity = false
	attack.launch(GameManager.spawn_parent(holder), at + Vector3.UP * Attack.DEFAULT_HEIGHT, direction)
	if swing_frames != null:
		attack.set_swing_frames(swing_frames)
	attack.swing.modulate = color
	# The scene's alpha cut draws every pixel fully opaque
	if color.a < 1.0:
		attack.swing.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	attack.travel(direction * speed)
	if sound != SoundEffect.SOUND_EFFECT_TYPE.UNASSIGNED_SOUND:
		AudioManager.play_audio_at_location(at, sound, sound_volume_db)
