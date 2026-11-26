@tool
class_name SegmentedHealthBar
extends Control

const RECOLOR_SHADER := """
shader_type canvas_item;
uniform vec4 tint : source_color = vec4(1.0, 0.0, 0.0, 1.0);
uniform float threshold = 0.25;
varying vec4 vcol;

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}
vec3 hsv2rgb(vec3 c) {
	vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
	return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}
void vertex() { vcol = COLOR; }
void fragment() {
	vec4 px = texture(TEXTURE, UV);
	vec3 hsv = rgb2hsv(px.rgb);
	if (hsv.y > threshold) {
		vec3 t = rgb2hsv(tint.rgb);
		px.rgb = hsv2rgb(vec3(t.x, t.y, hsv.z * t.z));
	}
	COLOR = px * vcol;
}
"""

@export var max_hp: float = 1000.0:
	set(v):
		max_hp = maxf(v, 1.0)
		hp = minf(hp, max_hp)
		_shown_hp = minf(_shown_hp, max_hp)
		_rebuild()
@export var hp: float = 1000.0:
	set(v):
		hp = clampf(v, 0.0, max_hp)
		if _shown_hp < 0.0 or drain_time <= 0.0:
			_shown_hp = hp   # first load: no animation
		_speed = absf(hp - _shown_hp) / maxf(drain_time, 0.001)
		_update_fill()
@export var hp_per_segment: float = 100.0:
	set(v):
		hp_per_segment = maxf(v, 1.0)
		_rebuild()
## Seconds the bar takes to slide to a new HP value (0 = instant)
@export var drain_time: float = 0.35

@export_group("Look")
## Recolours every colourful pixel of the bar. Dark/grey pixels (outline, ticks) stay.
@export var fill_color: Color = Color.RED:
	set(v):
		fill_color = v
		_update_color()
## How colourful a pixel must be to get recoloured. Raise it if outlines get tinted.
@export_range(0.0, 1.0) var recolor_threshold: float = 0.25:
	set(v):
		recolor_threshold = v
		_update_color()
@export var fill_texture: Texture2D:
	set(v): fill_texture = v; _rebuild()
@export var frame_texture: Texture2D:
	set(v): frame_texture = v; _rebuild()
## Rounded end piece, placed AFTER the segments. Only filled at full HP.
@export var fill_end_texture: Texture2D:
	set(v): fill_end_texture = v; _rebuild()
@export var frame_end_texture: Texture2D:
	set(v): frame_end_texture = v; _rebuild()
## Pixels on each side of a segment that never stretch (ticks / edge lines)
@export var cap_left: int = 4:
	set(v): cap_left = v; _rebuild()
@export var cap_right: int = 4:
	set(v): cap_right = v; _rebuild()

var _fill_clip: Control
var _fill_row: Control
var _frame_row: Control
var _material: ShaderMaterial
var _seg_area := 0.0
var _shown_hp := -1.0   # what the bar currently displays (animates toward hp)
var _speed := 0.0


func _ready() -> void:
	_shown_hp = hp
	_rebuild()


func _process(delta: float) -> void:
	if _shown_hp == hp:
		return
	_shown_hp = move_toward(_shown_hp, hp, _speed * delta)
	_update_fill()


func _ensure_layers() -> void:
	if _fill_clip:
		return
	var sh := Shader.new()
	sh.code = RECOLOR_SHADER
	_material = ShaderMaterial.new()
	_material.shader = sh

	_fill_clip = _make_layer(self)
	_fill_clip.clip_contents = true
	_fill_row = _make_layer(_fill_clip)
	_frame_row = _make_layer(self)
	_fill_row.material = _material
	_frame_row.material = _material
	if not resized.is_connected(_rebuild):
		resized.connect(_rebuild)
	_update_color()


func _make_layer(parent: Node) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c, false, Node.INTERNAL_MODE_FRONT)
	return c


func _add(parent: Node, child: CanvasItem) -> void:
	child.use_parent_material = true   # gets the recolour shader
	parent.add_child(child, false, Node.INTERNAL_MODE_FRONT)


func _rebuild() -> void:
	if not is_inside_tree():
		return
	_ensure_layers()
	for row in [_fill_row, _frame_row]:
		row.size = size
		for c in row.get_children(true):
			row.remove_child(c)
			c.queue_free()

	var end_w := _end_cap_width()
	_seg_area = maxf(size.x - end_w, 0.0)

	var seg_w := _seg_area * hp_per_segment / max_hp
	var count := ceili(max_hp / hp_per_segment)
	for i in count:
		var x0 := roundf(i * seg_w)
		var x1 := minf(roundf((i + 1) * seg_w), _seg_area)
		if x1 - x0 < 1.0:
			continue
		if fill_texture:
			_add(_fill_row, _make_piece(fill_texture, x0, x1 - x0))
		if frame_texture:
			_add(_frame_row, _make_piece(frame_texture, x0, x1 - x0))

	if fill_end_texture:
		_add(_fill_row, _make_cap(fill_end_texture, _seg_area, end_w))
	if frame_end_texture:
		_add(_frame_row, _make_cap(frame_end_texture, _seg_area, end_w))

	_update_fill()


func _end_cap_width() -> float:
	var tex := frame_end_texture if frame_end_texture else fill_end_texture
	if tex == null or tex.get_height() == 0:
		return 0.0
	return roundf(tex.get_width() * size.y / tex.get_height())


func _make_piece(tex: Texture2D, x: float, w: float) -> NinePatchRect:
	var p := NinePatchRect.new()
	p.texture = tex
	p.patch_margin_left = cap_left
	p.patch_margin_right = cap_right
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.position = Vector2(x, 0)
	p.size = Vector2(w, size.y)
	return p


func _make_cap(tex: Texture2D, x: float, w: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.position = Vector2(x, 0)
	t.size = Vector2(w, size.y)
	return t


func _update_color() -> void:
	if _material:
		_material.set_shader_parameter("tint", fill_color)
		_material.set_shader_parameter("threshold", recolor_threshold)


func _update_fill() -> void:
	if not is_inside_tree():
		return
	_ensure_layers()
	var w := size.x if _shown_hp >= max_hp else roundf(_seg_area * _shown_hp / max_hp)
	_fill_clip.size = Vector2(w, size.y)
