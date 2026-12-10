extends Node
class_name HealthComponent

## Everything about a character's or prop's health: how much it has left, taking damage, healing,
## stagger and death. Max health and stance are read from the StatsComponent next to it.
## See docs/character-plan.md

## After every change to current or max health
signal health_changed(current: float, max_health: float)
## Every hit that got through, for hit feedback
signal hit(amount: float)
## Every hit that got through, with who dealt it: null for a hit from nobody, or from someone since
## removed. For on-hurt effects
signal hurt(amount: float, attacker: Character)
## Enough damage since the last stagger to interrupt the owner. Not sent for a killing hit, which sends died
signal staggered
## Once, when health reaches 0
signal died
## Every heal that added health, with how much it really added (never past max health)
signal healed(amount: float)

## Shown on every heal. Placeholder: a green sparkle burst until the "+" sprite effect is in
const HEAL_EFFECT := preload("res://Scenes/Dynamics/heal_burst.tscn")


## Seconds after a hit that got through during which every other hit is ignored (invincibility
## frames), so a barrage of small attacks can't land all at once. 0: none (enemies). The player
## has it. kill() goes through it
@export var invincibility_time := 0.0

var current_health: float = 0.0
## Whether the latest hit was a critical hit, set before hit is sent, such as for a bigger damage number
var last_hit_crit := false

# Damage taken since the owner was last staggered, see CharacterStats.stance
var _stance_damage: float = 0.0
# Seconds of invincibility left, see invincibility_time
var _invincible := 0.0
# Set by kill(), which goes through conditions that block damage
var _killing := false

@onready var stats: StatsComponent = StatsComponent.find_on(get_parent())
@onready var character: Character = get_parent()

## Meta on the character: the last damage it took, set just before On-hurt fires
const LAST_DAMAGE_META := &"last_damage_taken"

func _ready() -> void:
	stats.changed.connect(_on_stats_changed)

func _physics_process(delta: float) -> void:
	if _invincible > 0.0:
		_invincible -= delta

## Whether hits are being ignored right now, see invincibility_time
func is_invincible() -> bool:
	return _invincible > 0.0

func is_dead() -> bool:
	return current_health <= 0

## Sets health to full. The owner calls it once its max health is known
func fill() -> void:
	current_health = stats.total.max_health
	health_changed.emit(current_health, stats.total.max_health)

## stance_multiplier scales how much the hit counts towards a stagger, such as 5 for a critical hit,
## and stance_bonus is added to that (StanceDamageStrategy). attacker is who dealt it, pass it
## through Character.if_valid() if it may be gone. crit marks a critical hit, only for how it is
## shown. Every hit that is not a killing one fires the owner's on-hurt triggers
func take_damage(amount: float, stance_multiplier: float = 1.0, attacker: Character = null, crit := false, stance_bonus: float = 0.0) -> void:
	if is_dead() or _invincible > 0.0:
		return
	# A condition such as Invulnerable (ConditionData.blocks_damage)
	if not _killing:
		var conditions := ConditionComponent.find_on(character)
		if conditions != null and conditions.blocks_damage():
			return
	last_hit_crit = crit
	# Health only exists as whole numbers: every hit, crits and percentages included, is rounded to
	# the nearest one here, where all damage arrives
	amount = roundf(amount)
	current_health = current_health - amount
	DebugUI.print("Hit for: " + str(amount))
	AudioManager.play_audio_at_location(get_parent().global_position, SoundEffect.SOUND_EFFECT_TYPE.WEAPON_IMPACT)
	health_changed.emit(current_health, stats.total.max_health)
	hit.emit(amount)
	hurt.emit(amount, attacker)
	
	if is_dead():
		# Flash the model RED for a moment when dead
		# Having this BEFORE died.emit makes it so that pot shards do not flash red
		# Prop_death handles its own flash and makes it white for clarity
		character.flash(0.5, Color.RED)
		# Before died: the one killed still has its conditions, for "if the target had Bleed"
		var killer := Character.if_valid(attacker)
		if killer != null and killer != character:
			killer.fire_trigger(TriggerEffectStrategy.Trigger.ON_KILL, character)
		
		died.emit()
		HitStopManager.hit_stop(0.02)
		
		return
	
	_invincible = invincibility_time
	# Hits smaller than the stance add up until they are enough to stagger
	var stance_hit := amount * stance_multiplier + stance_bonus
	_stance_damage += stance_hit
	# Every damage counts, conditions such as Bleed included (they come through here too). The
	# attacker may have been freed this frame. The amount is kept for effects that answer it
	character.set_meta(LAST_DAMAGE_META, amount)
	character.fire_trigger(TriggerEffectStrategy.Trigger.ON_HURT, Character.if_valid(attacker))
	# A hit that adds no stance never staggers, even with stance 0 (the player): the Grunge pants'
	# On-dash self-damage (stance_multiplier 0) would otherwise stagger and cancel every dash (NP-079).
	# A killing hit still kills, above
	if stance_hit > 0.0 and _stance_damage >= stats.total.stance:
		_stance_damage = 0.0
		staggered.emit()
		HitStopManager.hit_stop(0.02)
		
		# Flash the model RED for a moment after a hit
		character.flash(0.25, Color.RED)
	else:
		# Flash the model WHITE for a moment after a hit
		character.flash(0.25, Color.WHITE)

## Takes all remaining health, so the owner dies the normal way (death state, died signal)
func kill() -> void:
	_invincible = 0.0
	_killing = true
	take_damage(current_health)
	_killing = false

## Adds health, never above max. Every heal that adds something plays the heal sound and shows the
## heal effect and the amount as floating text
func heal(amount: float) -> void:
	if is_dead():
		return
	var before := current_health
	current_health = minf(current_health + roundf(amount), stats.total.max_health)
	health_changed.emit(current_health, stats.total.max_health)
	var gained := current_health - before
	if gained > 0:
		healed.emit(gained)
		AudioManager.play_audio_at_location(get_parent().global_position, SoundEffect.SOUND_EFFECT_TYPE.HEAL)
		ParticleEmitter.spawn(HEAL_EFFECT, character)
		FloatingTexts.spawn_number(roundi(gained), character, FloatingText.Style.HEAL)

# The only clamp: losing max health never leaves more health than the new max
func _on_stats_changed() -> void:
	current_health = minf(current_health, stats.total.max_health)
	health_changed.emit(current_health, stats.total.max_health)

## Finds the HealthComponent among a character's direct children, or null if it has none
static func find_on(character: Node) -> HealthComponent:
	for child in character.get_children():
		if child is HealthComponent:
			return child
	return null
