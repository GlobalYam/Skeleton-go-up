class_name TriggerEffectStrategy
extends AttackStrategy
## Does something every time its trigger happens to the holder: gives a condition, to the holder or
## (apply_to_target) to the other one involved, and runs effects on the holder. The general form of
## OnHitConditionStrategy, for the triggers in Trigger. Hits, crits and attacks run through the
## attack; the others are fired by Character.fire_trigger(). See docs/conditions.md
## The effects run without a condition of their own: ApplyConditionEffect then credits the holder

enum Trigger {
	## Every body an attack of the holder hits
	ON_HIT,
	## Every critical hit of the holder's attacks
	ON_CRIT,
	## Every attack the holder's weapon spawns
	ON_ATTACK,
	## Every dash the player starts
	ON_DASH,
	## Every hit the holder takes, damage from conditions such as Bleed included. other is who dealt
	## it (for a condition, who gave it), null if unknown or gone
	ON_HURT,
	## Every time the player gains cash: once per gain, however much (a coin, or every coin collected
	## at once when leaving a room)
	ON_CASH,
	## Every character the holder kills, bleeds included. other is the one killed, which still has its
	## conditions
	ON_KILL,
}

@export var trigger := Trigger.ON_HIT
## How likely each trigger is to do anything, 1 for every time
@export_range(0.0, 1.0, 0.01) var chance := 1.0
## Given to the holder, or with apply_to_target to the one hit (or who hurt the holder)
@export var condition: ConditionData
## Seconds the condition lasts, 0 for the condition's own duration
@export var duration := 0.0
@export var apply_to_target := false
## Run on the holder, such as a heal, a count down or an attack spawned round it
@export var effects: Array[ConditionEffect] = []
## Run on the other one involved (the one hit, killed or who hurt the holder), such as counting
## its "Curse" down. Nothing runs when there is none
@export var effects_on_other: Array[ConditionEffect] = []

@export_group("Only if")
## Fires only if the holder has a condition of this name. Empty: always
@export var only_if: ConditionData
## Checks the other one involved instead of the holder
@export var only_if_on_other := false
## Fires only if it does NOT have the condition, for an "else" next to a strategy without this
@export var only_if_missing := false

func on_spawn(attack: Attack) -> void:
	if trigger == Trigger.ON_ATTACK:
		fire(attack.get_source(), null)

func modify_hit_damage(attack: Attack, target: Node3D, damage: float) -> float:
	if trigger == Trigger.ON_HIT or (trigger == Trigger.ON_CRIT and attack.is_crit_hit):
		fire(attack.get_source(), target as Character)
	return damage

## Rolls the chance, then gives the condition and runs the effects
func fire(holder: Character, other: Character) -> void:
	if holder == null or not _passes_check(holder, other) or randf() > chance:
		return
	if condition != null:
		var receiver := other if apply_to_target else holder
		if receiver != null:
			receiver.apply_condition(condition, holder, duration if duration > 0.0 else -1.0)
	for effect in effects:
		if effect != null:
			effect.run(holder, null)
	if other != null:
		for effect in effects_on_other:
			if effect != null:
				effect.run_on_other(other, holder)

## Whether the only_if check lets it fire. Checked before the condition is given, so two
## strategies with the same check, one with only_if_missing, make an if/else
func _passes_check(holder: Character, other: Character) -> bool:
	if only_if == null:
		return true
	var checked := other if only_if_on_other else holder
	var has := checked != null and checked.has_condition(only_if)
	return has != only_if_missing
