extends Node
class_name HealthComponent

## Everything about a character's or prop's health: how much it has left, taking damage, healing,
## stagger and death. Max health and stance are read from the StatsComponent next to it.
## See docs/character-plan.md

## After every change to current or max health
signal health_changed(current: float, max_health: float)
## Every hit that got through, for hit feedback
signal hit(amount: float)
## Enough damage since the last stagger to interrupt the owner. Not sent for a killing hit, which sends died
signal staggered
## Once, when health reaches 0
signal died

var current_health: float = 0.0

# Damage taken since the owner was last staggered, see CharacterStats.stance
var _stance_damage: float = 0.0

@onready var stats: StatsComponent = StatsComponent.find_on(get_parent())

func _ready() -> void:
	stats.changed.connect(_on_stats_changed)

func is_dead() -> bool:
	return current_health <= 0

## Sets health to full. The owner calls it once its max health is known
func fill() -> void:
	current_health = stats.total.max_health
	health_changed.emit(current_health, stats.total.max_health)

func take_damage(amount: float) -> void:
	if is_dead():
		return
	current_health = maxf(current_health - amount, 0.0)
	DebugUI.print("Hit for: " + str(amount))
	health_changed.emit(current_health, stats.total.max_health)
	hit.emit(amount)
	if is_dead():
		died.emit()
		HitStopManager.hit_stop(0.08)
		return
	# Hits smaller than the stance add up until they are enough to stagger
	_stance_damage += amount
	if _stance_damage >= stats.total.stance:
		_stance_damage = 0.0
		staggered.emit()
		HitStopManager.hit_stop(0.08)

## Adds health, never above max
func heal(amount: float) -> void:
	if is_dead():
		return
	current_health = minf(current_health + amount, stats.total.max_health)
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
