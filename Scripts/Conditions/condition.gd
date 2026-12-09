class_name Condition
extends RefCounted

## One running ConditionData on one character. Also its source in the StatsComponent, so every
## stack is its own. Made and run by ConditionComponent

var data: ConditionData
## Seconds that have passed, counted down ones included
var elapsed := 0.0
## Seconds it lasts in all, extended ones included
var duration := 0.0
## Seconds it lasts when it starts over, set by whatever gave it
var base_duration := 0.0
## Ticks done so far
var ticks := 0
## Whether it has been taken off its holder
var ended := false
## The data's visual on the holder, null without one
var visual: Node3D

# Read through get_applier(): it may be gone
var _applier: Character

## length: seconds it lasts, below 0 for the data's own duration
func _init(from: ConditionData, applier: Character = null, length := -1.0) -> void:
	data = from
	_applier = applier
	base_duration = data.duration if length < 0.0 else length
	restart()

## Starts the time over from the beginning, lasting base_duration. Nothing is carried over
func restart() -> void:
	elapsed = 0.0
	ticks = 0
	duration = maxf(base_duration, ConditionData.MIN_DURATION)

## The character that applied it, null if it is gone. A condition outlives its applier
func get_applier() -> Character:
	return Character.if_valid(_applier)

func get_time_left() -> float:
	return maxf(duration - elapsed, 0.0)

func is_up() -> bool:
	return elapsed >= duration

## Whether the next tick has been passed. Ticks only land before the end
func is_tick_due() -> bool:
	if data.tick_interval <= 0.0:
		return false
	var next_tick := (ticks + 1) * data.tick_interval
	return next_tick <= elapsed and next_tick < duration and not is_equal_approx(next_tick, duration)
