class_name SpawnAttackEffect
extends ConditionEffect

## Spawns an attack round the character that has the condition, such as the Stinky Shirt's pulse.
## Stays where it spawned, unless inherit_velocity is on or it has a speed. Crits only on a target
## that takes crits ("Vulnerable"): on-hit effects belong to the main weapon, unless listed in
## strategies, such as the Pirate shoes' coins

## The least any of these attacks deals, whatever damage, damage_stat and damage_taken_percent add up to
const MIN_DAMAGE := 1.0

@export var damage: float = 1.0
## Adds a percent of one of the holder's stats to the damage, such as 10 of move_speed for the Fire
## Beanie. Empty adds nothing
@export var damage_stat: StringName = &""
@export var damage_stat_percent: float = 0.0
## Width and length in metres. Equal for a circle
@export var size := Vector2(8, 8)
## Seconds the attack stays
@export var lifetime: float = 0.25
## How much it counts towards staggering what it hits. 0 never adds up to a stagger
@export var stance_multiplier: float = 0.0
## Whether it breaks props, such as pots
@export var hits_props := false
@export var expire_on_walls := false
## Keeps moving with the velocity the holder has when it spawns. Off, it stays where it spawned
@export var inherit_velocity := false
## Metres per second it flies at, in a random direction on the ground. 0 keeps it in place
@export var speed: float = 0.0
## Attack strategies this attack has, such as a CashOnHitStrategy. Run like a weapon's
@export var strategies: Array[AttackStrategy] = []
## The attack is the applier's instead of the holder's, so it hits the holder's own side: Curse's
## wave from a dying enemy hits the other enemies. Nothing spawns if the applier is gone
@export var from_applier := false
## Everything it hits gets the condition that spawned it, such as Curse spreading
@export var hits_give_condition := false

## A condition every hit gives, such as Frost from the brown Jacket's wave. Works from a trigger too,
## where hits_give_condition has no condition to pass on
@export var gives_condition: ConditionData
## Seconds gives_condition lasts, 0 for its own duration
@export var gives_duration := 0.0
## Every hit gives copies of the conditions the holder has as the attack spawns, each for the time
## it has left: the Reverberation-blade
@export var copies_holder_conditions := false
## Adds this percent of the last damage the holder took (HealthComponent.LAST_DAMAGE_META), for
## On-hurt retaliation such as the Spiky shield's
@export var damage_taken_percent: float = 0.0

@export_group("Sound")
## Played where the attack spawns, such as the fireball sound for Heat's explosion. UNASSIGNED_SOUND:
## silent
@export var sound := SoundEffect.SOUND_EFFECT_TYPE.UNASSIGNED_SOUND
## A single sound file to play instead, always the same one (a SoundEffect such as FIREBALL may
## pick between several). Used before sound when set
@export var sound_file: AudioStream
## Added to the sound's own volume, in dB: above 0 louder. For sound_file, its volume
@export var sound_volume_db := 0.0

@export_group("Look")
## Empty keeps the attack scene's own swing
@export var swing_frames: SpriteFrames
## Alpha below 1 makes the swing see-through
@export var tint := Color.WHITE

func run(holder: Character, condition: Condition) -> void:
	var source := holder
	if from_applier:
		source = condition.get_applier() if condition != null else null
		if source == null:
			return
	var given: ConditionData = condition.data if hits_give_condition and condition != null else null
	var given_length := -1.0
	if gives_condition != null:
		given = gives_condition
		given_length = gives_duration if gives_duration > 0.0 else -1.0
	# Read now: the next hit taken changes it
	var extra := 0.0
	if damage_taken_percent != 0.0:
		extra = float(holder.get_meta(HealthComponent.LAST_DAMAGE_META, 0.0)) * damage_taken_percent / 100.0
	# Deferred: a hit can count conditions down, and hitboxes can't be added during its physics
	# callback. Where it spawns is taken now: a dying holder may be gone by then
	_spawn.call_deferred(source, holder.global_position, given, given_length, extra,
			_copies_of(holder))

## From an item trigger on the one hit (effects_on_other): the attack is the hitter's, spawned
## round the one hit, which it does not hit, so it reaches the one hit's allies. The
## Reverberation-blade's wave
func run_on_other(other: Character, by: Character) -> void:
	if by == null:
		run(other, null)
		return
	var given: ConditionData = gives_condition
	var given_length := gives_duration if gives_duration > 0.0 else -1.0
	_spawn.call_deferred(by, other.global_position, given, given_length, 0.0, _copies_of(other), other)

# [ConditionData, seconds left] for each condition on the holder, read now: copies_holder_conditions
func _copies_of(holder: Character) -> Array:
	var copies := []
	if not copies_holder_conditions:
		return copies
	var conditions := ConditionComponent.find_on(holder)
	if conditions == null:
		return copies
	for condition in conditions.get_active():
		if condition.data != null and condition.get_time_left() > 0.0:
			copies.append([condition.data, condition.get_time_left()])
	return copies

# Untyped: the source may be gone by now
func _spawn(who: Variant, at: Vector3, given: ConditionData, given_length := -1.0, extra_damage := 0.0,
		copies: Array = [], spared: Variant = null) -> void:
	var holder := Character.if_valid(who)
	if holder == null or not holder.is_inside_tree():
		return
	var attack := Attack.create()
	attack.source = holder
	attack.damage = damage + extra_damage
	if not damage_stat.is_empty() and holder.stats != null:
		attack.damage += float(holder.stats.total.get(damage_stat)) * damage_stat_percent / 100.0
	# Every wave deals at least 1 damage (user, 2026-12-10), such as Frost and Curse waves set to 0
	attack.damage = maxf(attack.damage, MIN_DAMAGE)
	attack.size = size
	attack.lifetime = lifetime
	attack.stance_multiplier = stance_multiplier
	attack.hits_props = hits_props
	attack.expire_on_walls = expire_on_walls
	attack.inherit_velocity = inherit_velocity
	var direction := Vector3.FORWARD
	if speed > 0.0:
		direction = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	attack.strategies.assign(strategies.filter(func(strategy: AttackStrategy) -> bool: return strategy != null))
	if given != null:
		var spread := TriggerEffectStrategy.new()
		spread.condition = given
		spread.duration = maxf(given_length, 0.0)
		spread.apply_to_target = true
		attack.strategies.append(spread)
	for copy in copies:
		var copied := TriggerEffectStrategy.new()
		copied.condition = copy[0]
		copied.duration = copy[1]
		copied.apply_to_target = true
		attack.strategies.append(copied)
	var spared_one := Character.if_valid(spared)
	if spared_one != null:
		attack.hit_bodies.append(spared_one)
	attack.launch(GameManager.spawn_parent(holder), at + Vector3.UP * Attack.DEFAULT_HEIGHT, direction)
	for strategy in attack.strategies:
		strategy.on_spawn(attack)
	if swing_frames != null:
		attack.set_swing_frames(swing_frames)
	attack.swing.modulate = tint
	# The scene's alpha cut draws every pixel fully opaque
	if tint.a < 1.0:
		attack.swing.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	attack.travel(direction * speed)
	if sound_file != null:
		var player := AudioStreamPlayer3D.new()
		player.stream = sound_file
		player.volume_db = sound_volume_db
		player.pitch_scale = randf_range(0.95, 1.05)
		player.bus = &"SFX"
		# The same 3D settings as the audio manager's sounds (sound_effect_settings.gd)
		player.unit_size = 3.0
		player.max_db = 0.0
		player.finished.connect(player.queue_free)
		GameManager.spawn_parent(holder).add_child(player)
		player.global_position = at
		player.play()
	elif sound != SoundEffect.SOUND_EFFECT_TYPE.UNASSIGNED_SOUND:
		AudioManager.play_audio_at_location(at, sound, sound_volume_db)
