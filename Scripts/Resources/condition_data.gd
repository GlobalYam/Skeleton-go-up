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
## Seconds it lasts
@export var duration: float = 5.0
@export var stacking := Stacking.STACK
## Held while the condition lasts, such as a stat bonus
@export var strategies: Array[Strategy] = []

@export_group("Effects")
## Seconds between ticks, 0 for none. A tick never lands on the end: 5 seconds with a tick every
## second ticks 4 times, then expires
@export var tick_interval: float = 0.0
## What every tick does
@export var on_tick: Array[ConditionEffect] = []
## What happens when the time is up
@export var on_expire: Array[ConditionEffect] = []

@export_group("Look")
## A scene shown on the character while it has the condition, at its feet. Its root is a Node3D
@export var visual: PackedScene
## Puts the visual in the middle of the character's model instead, and a ParticleEmitter emits from
## the character's area_radius (its Death group) instead of the scene's own
@export var visual_fits_body := false

## Whether the other counts as the same condition
func is_same_condition(other: ConditionData) -> bool:
	if other == null:
		return false
	return other == self or (not condition_name.is_empty() and other.condition_name == condition_name)
