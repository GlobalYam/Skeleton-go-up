class_name FloatingText
extends Label3D

## Text that behaves like a particle: it shoots up out of a character, brakes hard to a stop with a
## squash and stretch, holds for a moment and fades. Damage numbers, crits, damage the player takes
## and heals all use it, each with its own Style. It lives in the level, so it outlives the node it
## came from. See docs/effects.md
## Use it from code with FloatingText.spawn()

enum Style {
	## A hit on an enemy or prop
	DAMAGE,
	## A critical hit: bigger and orange
	CRIT,
	## Damage the player takes
	HURT,
	## Health gained
	HEAL,
}

## Colour and size of each Style
const STYLES := {
	Style.DAMAGE: {"color": Color(1, 1, 1), "size": 1.0},
	Style.CRIT: {"color": Color(1, 0.62, 0.1), "size": 1.5},
	Style.HURT: {"color": Color(1, 0.25, 0.25), "size": 1.15},
	Style.HEAL: {"color": Color(0.35, 1, 0.45), "size": 1.0},
}

const FONT := preload("res://Assets/2D/fonts/editundo.ttf")

## How far the text shoots up before it stops, in metres
const LAUNCH_HEIGHT := 0.9
## Largest sideways offset across the screen, in metres, picked at random so numbers don't stack
const SPREAD := 0.35
## Seconds to brake to a stop
const LAUNCH_TIME := 0.28
## Seconds it stays still after settling
const HOLD_TIME := 0.3
## Seconds to shrink and fade
const FADE_TIME := 0.25

## Shows text at a character (from its visual centre) or any other node (from its origin)
static func spawn(text_to_show: String, at: Node3D, style := Style.DAMAGE) -> FloatingText:
	if at == null or not at.is_inside_tree():
		return null
	var label := FloatingText.new()
	label.text = text_to_show
	label.modulate = STYLES[style].color
	label._size = STYLES[style].size
	var start := at.global_position
	if at is Character:
		start = (at as Character).get_visual_center()
	ParticleEmitter.level_of(at).add_child(label)
	label.global_position = start
	label._launch()
	return label

# The style's size, the scale the text settles at
var _size := 1.0

func _init() -> void:
	font = FONT
	font_size = 96
	outline_size = 24
	outline_modulate = Color.BLACK
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	# Drawn on top of walls and characters, so it is never hidden
	no_depth_test = true
	render_priority = 3
	outline_render_priority = 2
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST

# Starts the flight from where the text was placed. Not in _ready: that runs on add_child, before
# spawn() has moved the text to the character
func _launch() -> void:
	# Sideways only across the screen, never towards or away from the camera
	var side := Vector3.RIGHT
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		side = camera.global_basis.x
	var target := position + Vector3.UP * LAUNCH_HEIGHT + side * randf_range(-SPREAD, SPREAD)
	var s := _size

	# Starts small and stretched tall as it shoots out
	scale = Vector3(0.6, 1.5, 1.0) * s
	var move := create_tween()
	move.tween_property(self, "position", target, LAUNCH_TIME).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	move.tween_interval(HOLD_TIME)
	# A small drift up while fading
	move.tween_property(self, "position", target + Vector3.UP * 0.25, FADE_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

	var squash := create_tween()
	# Stretch eases out as it slows, then squashes flat where it stops and springs back
	squash.tween_property(self, "scale", Vector3(1.35, 0.7, 1.0) * s, LAUNCH_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	squash.tween_property(self, "scale", Vector3.ONE * s, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	squash.tween_interval(HOLD_TIME - 0.18)
	squash.tween_property(self, "scale", Vector3(0.6, 0.6, 1.0) * s, FADE_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	squash.parallel().tween_property(self, "modulate:a", 0.0, FADE_TIME)
	squash.parallel().tween_property(self, "outline_modulate:a", 0.0, FADE_TIME)
	squash.tween_callback(queue_free)
