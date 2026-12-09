class_name TimerRingArc
extends Resource

## One arc of a TimerRing: which timer it shows and how it looks. See docs/effects.md

## The node holding the timer, relative to the TimerRing, such as ".." for its parent or
## "../WeaponComponent". Empty: the timer is fed from code with TimerRing.set_time_left()
@export var source: NodePath
## The property on source holding the seconds left, such as "cooldown_left". Counts down to 0; a
## jump up starts a new run, and its size is the arc's full length
@export var property: StringName
@export var color := Color(1, 1, 1, 0.85)
## Inner and outer radius, as a share of the ring's half width (1 is the edge of the quad)
@export_range(0.0, 1.0) var inner := 0.82
@export_range(0.0, 1.0) var outer := 0.92
## Runs shorter than this never show, so a fast weapon doesn't flicker
@export var min_shown := 0.3
