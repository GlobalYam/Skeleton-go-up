class_name FloatBob
extends Node3D

## Bobs gently up and down, for things that hover, such as the boss's skulls. Put the model under
## this node. Each one starts at a random point of the bob, so a group doesn't move in step

## Metres up and down from where it is placed, in this node's parent's space
@export var amplitude := 0.05
## Seconds for one full bob
@export var period := 1.6

var _start := Vector3.ZERO
var _time := 0.0

func _ready() -> void:
	_start = position
	_time = randf() * period

func _process(delta: float) -> void:
	_time += delta
	position = _start + Vector3.UP * sin(TAU * _time / maxf(period, 0.01)) * amplitude
