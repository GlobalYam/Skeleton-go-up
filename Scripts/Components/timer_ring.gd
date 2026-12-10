class_name TimerRing
extends MeshInstance3D

## Shows up to 4 timers as thin arcs on a flat quad, such as round a character's feet
## (timer_ring.gdshader). Each arc is a TimerRingArc: it only shows while its timer runs, fills
## clockwise as it runs out, pulses once when it reaches 0 and fades. With nothing running the
## ring is hidden. It only reads timers, it never changes them.
## The player's attack and dash cooldowns use it (cooldown_ring.tscn). For another use, instance
## timer_ring.tscn and fill in arcs; a timer without a source/property is fed from code with
## set_time_left(), such as a condition's time left. See docs/effects.md

const MAX_ARCS := 4

## The timers shown, outermost usually first. At most MAX_ARCS
@export var arcs: Array[TimerRingArc] = []
## Seconds of the ready pulse, which also fades the arc out
@export var pulse_time := 0.3

var _material: ShaderMaterial
var _states: Array[ArcState] = []

## One arc's display state
class ArcState:
	var total := 0.0
	var last_left := 0.0
	var running := false
	var pulse := 0.0
	## Time left fed from code, for arcs without a source
	var fed_left := 0.0
	## Where the time left is read from, null for a fed arc
	var node: Node

	## Reads the time left and returns [progress, alpha, pulse] for the shader
	func update(left: float, delta: float, min_shown: float, pulse_time: float) -> Array:
		# A timer that grew has just started
		if left > last_left + 0.0001:
			total = left
			running = total >= min_shown
			pulse = 0.0
		last_left = left
		if running and left <= 0.0:
			running = false
			pulse = 1.0
		elif pulse > 0.0:
			pulse = maxf(pulse - delta / pulse_time, 0.0)
		if running:
			return [1.0 - left / total, 1.0, 0.0]
		return [1.0, pulse, pulse]

func _ready() -> void:
	# Not part of the character's body: the hit flash and visual centre skip it
	set_meta(Character.EFFECT_MESH, true)
	_material = (material_override as ShaderMaterial).duplicate()
	material_override = _material
	if arcs.size() > MAX_ARCS:
		push_warning("TimerRing: only the first %d arcs are shown" % MAX_ARCS)
	for arc in arcs.slice(0, MAX_ARCS):
		var state := ArcState.new()
		if arc != null and not arc.source.is_empty() and arc.property != &"":
			state.node = get_node_or_null(arc.source)
			if state.node == null:
				push_warning("TimerRing: no node at %s" % arc.source)
		_states.append(state)
	_material.set_shader_parameter(&"arc_count", _states.size())
	var colors := PackedColorArray()
	var inner := PackedFloat32Array()
	var outer := PackedFloat32Array()
	for i in _states.size():
		var arc := arcs[i] if arcs[i] != null else TimerRingArc.new()
		colors.append(arc.color)
		inner.append(arc.inner)
		outer.append(arc.outer)
	_material.set_shader_parameter(&"arc_color", colors)
	_material.set_shader_parameter(&"arc_inner", inner)
	_material.set_shader_parameter(&"arc_outer", outer)
	visible = false

## Feeds the seconds left to an arc without a source, such as from a condition. Call it whenever
## the time changes (every frame is fine); a value higher than the last starts a new run
func set_time_left(index: int, seconds: float) -> void:
	if index >= 0 and index < _states.size():
		_states[index].fed_left = seconds

## Changes an arc's colour, such as a boss's ring taking each attack cycle's colour
func set_arc_color(index: int, color: Color) -> void:
	if index < 0 or index >= _states.size() or _material == null:
		return
	var colors: PackedColorArray = _material.get_shader_parameter(&"arc_color")
	colors[index] = color
	_material.set_shader_parameter(&"arc_color", colors)

func _process(delta: float) -> void:
	var progress := PackedFloat32Array()
	var alpha := PackedFloat32Array()
	var pulse := PackedFloat32Array()
	var any := false
	for i in _states.size():
		var state := _states[i]
		var left := state.fed_left
		if state.node != null:
			if not is_instance_valid(state.node):
				state.node = null
			else:
				left = float(state.node.get(arcs[i].property))
		var min_shown := arcs[i].min_shown if arcs[i] != null else 0.0
		var values := state.update(left, delta, min_shown, pulse_time)
		progress.append(values[0])
		alpha.append(values[1])
		pulse.append(values[2])
		any = any or values[1] > 0.0
	visible = any
	if not any:
		return
	_material.set_shader_parameter(&"arc_progress", progress)
	_material.set_shader_parameter(&"arc_alpha", alpha)
	_material.set_shader_parameter(&"arc_pulse", pulse)
