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


var current_health: float = 0.0

# Damage taken since the owner was last staggered, see CharacterStats.stance
var _stance_damage: float = 0.0

@onready var stats: StatsComponent = StatsComponent.find_on(get_parent())
@onready var character: Character = get_parent()

func _ready() -> void:
	stats.changed.connect(_on_stats_changed)

func is_dead() -> bool:
	return current_health <= 0

## Sets health to full. The owner calls it once its max health is known
func fill() -> void:
	current_health = stats.total.max_health
	health_changed.emit(current_health, stats.total.max_health)

## stance_multiplier scales how much the hit counts towards a stagger, such as 5 for a critical hit.
## attacker is who dealt it, pass it through Character.if_valid() if it may be gone
func take_damage(amount: float, stance_multiplier: float = 1.0, attacker: Character = null) -> void:
	if is_dead():
		return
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
		
		died.emit()
		HitStopManager.hit_stop(0.02)
		
		return
	
	# Hits smaller than the stance add up until they are enough to stagger
	_stance_damage += amount * stance_multiplier
	if _stance_damage >= stats.total.stance:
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
	take_damage(current_health)

## Adds health, never above max
func heal(amount: float) -> void:
	if is_dead():
		return
	current_health = minf(current_health + roundf(amount), stats.total.max_health)
	health_changed.emit(current_health, stats.total.max_health)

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
