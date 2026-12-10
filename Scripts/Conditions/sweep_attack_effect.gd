class_name SweepAttackEffect
extends ConditionEffect

## A boss's sweep (on_tick of a cycle such as "Sweep-attack"): every tick swings one attack at reach
## round the holder, each a few degrees on from the last, so the swings walk round it in a ring. The
## first starts on the side away from the player. The angle comes from the condition's tick count,
## so the effect keeps no state of its own. Hits only the player. See docs/enemies.md

## The start direction is kept on the condition under this name
const START_META := &"sweep_start_angle"

@export var damage: float = 3.0
## Width and length of each swing in metres, like a weapon's attack_size (the halberd: 3 x 6)
@export var size := Vector2(3, 6)
## Metres from the holder's middle to the middle of each swing, like a weapon's attack_distance.
## Grows with the holder's body_size
@export var distance := 2.0
## Seconds one full ring takes. With the cycle's tick_interval this gives the degrees between swings
@export var sweep_time := 5.0
## Degrees from the direction to the player where the first swing lands: 180 is straight away
@export var start_offset := 180.0
## Turns clockwise seen from above when on, anticlockwise when off
@export var clockwise := true
## Seconds each swing stays
@export var lifetime := 0.25
## How much each swing counts towards staggering the player
@export var stance_multiplier := 1.0
## The swings' colour, unless match_cycle_color takes the cycle's. White keeps the swing's own
@export var tint := Color.WHITE
## Run from a boss cycle (CycleData), the swings take the cycle's ring_color, so they match the
## ring timer under the boss
@export var match_cycle_color := true
@export var sound := SoundEffect.SOUND_EFFECT_TYPE.UNASSIGNED_SOUND
@export var sound_volume_db := 0.0

func run(holder: Character, condition: Condition) -> void:
	if condition == null:
		return
	if not condition.has_meta(START_META):
		condition.set_meta(START_META, _angle_to_player(holder) + deg_to_rad(start_offset))
	var tick_interval := maxf(condition.data.tick_interval, 0.01)
	var step := TAU * tick_interval / maxf(sweep_time, 0.01)
	if clockwise:
		step = -step
	# ticks counts the swings already done, so the first lands on the start angle
	var angle: float = condition.get_meta(START_META) + step * (condition.ticks - 1)
	var direction := Vector3.FORWARD.rotated(Vector3.UP, angle)
	var reach := distance * (holder.stats.total.body_size if holder.stats != null else 1.0)
	var power := damage
	if holder.stats != null:
		power *= 1.0 + holder.stats.total.damage_percent / 100.0
	# Deferred, like SpawnAttackEffect: a hit can run conditions, and hitboxes can't be added then
	_swing.call_deferred(holder, holder.global_position + direction * reach, direction, power,
			CycleData.color_for(condition, tint) if match_cycle_color else tint)

# The angle round the up axis that faces the player from the holder; straight ahead without one
func _angle_to_player(holder: Character) -> float:
	var player := holder.get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return holder.global_rotation.y
	var to_player := player.global_position - holder.global_position
	return Vector3.FORWARD.signed_angle_to(Vector3(to_player.x, 0.0, to_player.z), Vector3.UP)

# Untyped: the holder may be gone by now
func _swing(who: Variant, at: Vector3, direction: Vector3, power: float, color: Color) -> void:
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
	attack.expire_on_walls = false
	attack.inherit_velocity = false
	attack.launch(GameManager.spawn_parent(holder), at + Vector3.UP * Attack.DEFAULT_HEIGHT, direction)
	attack.swing.modulate = color
	# The scene's alpha cut draws every pixel fully opaque
	if color.a < 1.0:
		attack.swing.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	attack.travel(Vector3.ZERO)
	if sound != SoundEffect.SOUND_EFFECT_TYPE.UNASSIGNED_SOUND:
		AudioManager.play_audio_at_location(at, sound, sound_volume_db)
