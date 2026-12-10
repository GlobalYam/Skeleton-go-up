class_name ConditionData
extends Resource

## A condition: something a character has for a while, such as a buff, a slow, a bleed or an aura.
## It can hold strategies while it lasts, do something every tick, and do something when it expires.
## Applied with Character.apply_condition(), run by ConditionComponent. See docs/conditions.md
## Keeps no state: one .tres is shared by every character that has it. The running one is a Condition

enum Stacking {
	## Every application is its own, with its own timer
	STACK,
	## The one already running starts over
	REFRESH,
	## Nothing happens while one is already running
	IGNORE,
}

## The shortest a condition can be, so one that keeps refreshing can't expire endlessly in one frame
const MIN_DURATION := 0.05

## What the condition is: conditions with the same name count as the same one for stacking and
## keeping, whatever item they came from. Empty: only the same resource counts as the same
@export var condition_name: String = ""
## What it does, shown wherever an item's text names it in quotes: "-2 move-speed." The name and
## (Stacks) or (Does not stack) are added from condition_name and stacking, see get_definition()
@export_multiline var description: String = ""
## Seconds it lasts, unless whatever gives it sets its own (TriggerEffectStrategy.duration)
@export var duration: float = 5.0
@export var stacking := Stacking.STACK
## Held while the condition lasts, such as a stat bonus
@export var strategies: Array[Strategy] = []
## While the holder has it, every hit is ignored as in invincibility frames (HealthComponent).
## kill() still goes through
@export var blocks_damage := false

@export_group("Effects")
## Seconds between ticks, 0 for none. A tick never lands on the end: 5 seconds with a tick every
## second ticks 4 times, then expires
@export var tick_interval: float = 0.0
## What every tick does
@export var on_tick: Array[ConditionEffect] = []
## What happens when the time is up
@export var on_expire: Array[ConditionEffect] = []
## What happens when the holder dies while it has the condition, such as Curse spreading. Runs once
## however many stacks there are, also when the condition's own damage kills
@export var on_death: Array[ConditionEffect] = []

@export_group("Look")
## The colour of the condition's name in item text (inventory and chest), where hovering it shows
## what the condition does. Pick one that reads on both the light chest cards and the dark inventory
@export var text_color := Color(0.85, 0.55, 0.1)
## A scene shown on the character while it has the condition, at its feet. Its root is a Node3D
@export var visual: PackedScene
## Puts the visual in the middle of the character's model instead, and a ParticleEmitter emits from
## the character's area_radius (its Death group) instead of the scene's own
@export var visual_fits_body := false

## The line shown under an item's text that names it: Name: description (Stacks)
func get_definition() -> String:
	var stacks := "(Stacks)" if stacking == Stacking.STACK else "(Does not stack)"
	return "%s: %s %s" % [condition_name, description.strip_edges(), stacks]

## Whether the other counts as the same condition
func is_same_condition(other: ConditionData) -> bool:
	if other == null:
		return false
	return other == self or (not condition_name.is_empty() and other.condition_name == condition_name)
