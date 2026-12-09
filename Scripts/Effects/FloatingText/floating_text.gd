class_name FloatingText
extends CanvasGroup

## One floating number or bark, drawn on the screen (UI canvas) and placed each frame over a point in
## the world. It pops on the hit frame, then moves like a small particle (speed, gravity, drag) and
## shrinks and fades at the end. Never hidden by walls. How it looks and moves comes from its
## FloatingTextStyle. Pooled and placed by the FloatingTexts autoload. See docs/effects.md
## Use it from code with FloatingText.spawn(), FloatingTexts.spawn_number() or FloatingTexts.say()

signal finished(node: FloatingText)

enum Style {
	## A hit on an enemy or prop
	DAMAGE,
	## A critical hit: bigger, orange, shakes
	CRIT,
	## Damage the player takes
	HURT,
	## Health gained
	HEAL,
	## A short line said by a character, which follows them
	BARK,
}

## A copy of the UI's editundo font imported without smoothing, for floating text only
const FONT := preload("res://Resources/FloatingText/editundo_crisp.ttf")
## The font's own pixel grid: at this size one font pixel is one canvas unit
const FONT_SIZE := 16
## Outline and shadow, one font pixel each, drawn on the group
const OUTLINE_SHADER := preload("res://Scripts/Effects/FloatingText/floating_text_outline.gdshader")
## The [pop] letter effect, shared by every label
static var _pop_effect := RTPopIn.new()

## Shows text at a character (from its visual centre) or any other node (from its origin)
static func spawn(text_to_show: String, at: Node3D, style := Style.DAMAGE) -> FloatingText:
	return FloatingTexts.spawn_text(text_to_show, at, style)

## The number shown, for merging (FloatingTexts.spawn_number)
var amount := 0
## Which target and style this number merges with, empty when it doesn't
var merge_key := ""
## Offset that keeps quick hits on the same target apart, canvas units
var stack_offset := Vector2.ZERO
## Seconds since the last pop
var age := 0.0

var _label := RichTextLabel.new()
var _material := ShaderMaterial.new()
var _style: FloatingTextStyle
var _anchor := Vector3.ZERO
var _follow: Node3D = null
var _following := false
var _life := 1.0
var _vel := Vector2.ZERO
var _offset := Vector2.ZERO
# Settled scale: a whole number of screen pixels per font pixel
var _base_scale := 1.0
var _size_mult := 1.0
var _tilt_sign := 1.0
var _last_usec := 0

func _init() -> void:
	_label.bbcode_enabled = true
	_label.fit_content = false
	_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_label.scroll_active = false
	_label.clip_contents = false
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.custom_effects = [_pop_effect]
	_label.add_theme_font_override("normal_font", FONT)
	_label.add_theme_font_size_override("normal_font_size", FONT_SIZE)
	# The colour comes from modulate (the outline shader tints the fill only)
	_label.add_theme_color_override("default_color", Color.WHITE)
	_material.shader = OUTLINE_SHADER
	material = _material
	add_child(_label)
	# Room for the outline, the shake and the pop's overshoot
	fit_margin = 16.0
	clear_margin = 16.0
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false
	set_process(false)

## Starts showing text at a world point. follow: a node to stay on (barks), with style.world_offset.
## size_mult: bigger or smaller than the style. life: seconds on screen, -1 for the style's
func setup(text: String, style: FloatingTextStyle, anchor: Vector3, follow: Node3D = null, size_mult := 1.0, life := -1.0) -> void:
	_style = style
	_anchor = anchor
	_follow = follow
	_following = follow != null
	_size_mult = size_mult
	_life = life if life > 0.0 else style.lifetime
	_base_scale = _snapped_scale(style.pixel_size * size_mult)
	z_index = style.z
	_material.set_shader_parameter("outline_color", style.outline_color)
	_set_text(text)
	age = 0.0
	_offset = Vector2.ZERO
	stack_offset = Vector2.ZERO
	var side := randf_range(-1.0, 1.0)
	_tilt_sign = signf(side) if side != 0.0 else 1.0
	_vel = Vector2(side * style.side_speed, -randf_range(style.launch_speed_min, style.launch_speed_max))
	_last_usec = Time.get_ticks_usec()
	visible = true
	set_process(true)
	_update(0.0)

## Merging: shows the new number and pops it again where it is, a little bigger
func bump(new_text: String, grow := 1.06) -> void:
	_set_text(new_text)
	age = 0.0
	_vel = Vector2(0.0, -_style.launch_speed_min * 0.3)
	_size_mult = minf(_size_mult * grow, 1.8)
	_base_scale = _snapped_scale(_style.pixel_size * _size_mult)

## Starts the fade now, unless it is already fading
func end_soon() -> void:
	_life = minf(_life, age + _style.fade_time)

# A whole number of screen pixels per font pixel, as a scale of the canvas
func _snapped_scale(canvas_px: float) -> float:
	var per_screen := _screen_per_canvas()
	return maxf(1.0, roundf(canvas_px * per_screen)) / per_screen

# Screen pixels per canvas unit (1.667 at 1080p with the 1152x648 canvas)
func _screen_per_canvas() -> float:
	var vp := get_viewport()
	if vp == null:
		return 1.0
	return float(vp.size.y) / maxf(vp.get_visible_rect().size.y, 1.0)

func _set_text(text: String) -> void:
	var plain := _style.prefix + text + _style.suffix
	var body := plain.replace("[", "[lb]")
	if _style.letter_stagger > 0.0:
		body = "[pop stagger=%.3f h=%.1f]%s[/pop]" % [_style.letter_stagger, _style.letter_hop, body]
	# Emptied first so letter effects start over when a pooled label gets the same text again
	_label.text = ""
	_label.text = body
	var w := ceilf(FONT.get_string_size(plain, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x)
	var h := FONT.get_height(FONT_SIZE)
	# Even sizes, so the centre falls on a font pixel
	_label.size = Vector2(w + fmod(w, 2.0), h + fmod(h, 2.0))
	# The node's origin is the middle of the text
	_label.position = -_label.size * 0.5

func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	var real_delta := minf((now - _last_usec) / 1000000.0, 0.05) * FloatingTexts.time_mult
	_last_usec = now
	delta *= FloatingTexts.time_mult
	# The pop plays during a hit stop (time scale 0), in real time; the rest waits for the game
	var pop_delta := delta
	if age < _style.pop_in_time + _style.settle_time and Engine.time_scale < 1.0:
		pop_delta = delta / Engine.time_scale if Engine.time_scale > 0.0 else real_delta
	age += pop_delta
	if age >= _life:
		set_process(false)
		finished.emit(self)
		return
	_update(delta)

func _update(delta: float) -> void:
	var s := _style
	# Motion: a small particle
	_vel.y += s.gravity * delta
	_vel *= exp(-s.drag * delta)
	_offset += _vel * delta
	var jitter := Vector2.ZERO
	if s.shake > 0.0 and age < s.shake_time:
		jitter = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * s.shake * (1.0 - age / s.shake_time)

	# Placement over the world point
	if _following:
		if is_instance_valid(_follow) and _follow.is_inside_tree():
			_anchor = _follow.global_position + s.world_offset
		else:
			# The speaker is gone: stay where they were and fade out
			_following = false
			_follow = null
			end_soon()
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.is_position_behind(_anchor):
		visible = false
		return
	visible = true
	# Whole screen pixels, so the font's pixels line up with the screen's
	var per_screen := _screen_per_canvas()
	var bob := Vector2(0.0, -sin(age * s.bob_speed * TAU) * s.bob_amplitude)
	var at := cam.unproject_position(_anchor) + _offset + stack_offset + jitter + bob
	position = (at * per_screen).round() / per_screen

	# Scale, squash and tilt
	var sc := _scale_env(age) * _base_scale
	var sq := _squash_env(age)
	scale = Vector2(sc * (1.0 + sq), sc * (1.0 - sq))
	# Outline as thick as one font pixel on screen, whole screen pixels
	_material.set_shader_parameter("font_px", maxf(1.0, roundf(sc * per_screen)))
	rotation = deg_to_rad(s.tilt_deg) * _tilt_sign * exp(-age * 10.0) * cos(age * 28.0)

	# Colour: flash to the style colour, then fade
	var c := s.flash_color.lerp(s.color, clampf(age / maxf(s.flash_time, 0.001), 0.0, 1.0))
	c.a = _alpha_env(age)
	modulate = c

func _scale_env(t: float) -> float:
	var s := _style
	var fade_start := _life - s.fade_time
	if t >= fade_start:
		return lerpf(1.0, s.end_scale, _ease_in_quad((t - fade_start) / s.fade_time))
	if t < s.pop_in_time:
		return lerpf(s.pop_from, s.pop_peak, _ease_out_quad(t / s.pop_in_time))
	var u := t - s.pop_in_time
	if u < s.settle_time:
		return lerpf(s.pop_peak, 1.0, _spring(u / s.settle_time))
	return 1.0

func _squash_env(t: float) -> float:
	var s := _style
	# Tall while shooting out, easing back to its own shape by the peak. No jumps: a sudden change from
	# tall to wide reads as a snap
	if t < s.pop_in_time:
		return -s.squash * (1.0 - _ease_out_quad(t / s.pop_in_time))
	# Then it swells wide and wobbles out, at the pace of the settle (slower settle, slower wobble)
	var u := t - s.pop_in_time
	var settle := maxf(s.settle_time, 0.05)
	return s.squash * sin(u * TAU / (settle * 0.8)) * exp(-u * 3.0 / settle)

func _alpha_env(t: float) -> float:
	var fade_start := _life - _style.fade_time
	if t < fade_start:
		return 1.0
	return 1.0 - _ease_in_quad((t - fade_start) / _style.fade_time)

static func _ease_out_quad(x: float) -> float:
	return 1.0 - (1.0 - x) * (1.0 - x)

static func _ease_in_quad(x: float) -> float:
	return x * x

# 0 to 1 like a spring let go from rest: leaves the peak gently (no snap), dips about 9% past the
# end and settles by x = 1
static func _spring(x: float) -> float:
	const DECAY := 4.0
	const FREQ := 5.333
	return 1.0 - exp(-DECAY * x) * (cos(FREQ * x) + DECAY / FREQ * sin(FREQ * x))
