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

# How far the fill reaches into the next cell's left bracket so the red edge
# meets the black bracket instead of leaving a background stripe.
const FILL_EDGE_OVERLAP := 6.0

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
## Bone icon drawn at both ends of the bar. Set to null for a plain bar.
@export var bone_texture: Texture2D:
	set(v): bone_texture = v; _rebuild()
## Broken version used on the right end when not at full HP, and on both ends
## when the owner is dying.
@export var broken_bone_texture: Texture2D:
	set(v): broken_bone_texture = v; _rebuild()
## Tight crop of bone_texture. The default matches Healt_points_full_bone.png.
@export var bone_region := Rect2(16, 3, 30, 57):
	set(v): bone_region = v; _rebuild()
## Height of a bone as a fraction of the bar height.
@export_range(0.25, 1.0) var bone_height_ratio := 0.8:
	set(v): bone_height_ratio = v; _rebuild()
## Space between each bone and the first/last segment.
@export var bone_gap := 2.0:
	set(v): bone_gap = v; _rebuild()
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
var _left_end := 0.0
var _right_end := 0.0
var _left_bone: TextureRect
var _right_bone: TextureRect
var _full_bone: AtlasTexture
var _broken_bone: AtlasTexture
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

	_full_bone = _make_bone_atlas(bone_texture)
	_broken_bone = _make_bone_atlas(broken_bone_texture) if broken_bone_texture else _full_bone

	var bone_w := _bone_width()
	var end_w := bone_w + bone_gap if bone_texture else 0.0
	_left_end = end_w
	_right_end = end_w
	_seg_area = maxf(size.x - _left_end - _right_end, 0.0)
	var count := ceili(max_hp / hp_per_segment)

	if bone_texture == null:
		var plain_w := size.x / maxf(count, 1.0)
		for i in count:
			var x0 := roundf(i * plain_w)
			var x1 := minf(roundf((i + 1) * plain_w), size.x)
			if x1 - x0 < 1.0:
				continue
			if fill_texture:
				_add(_fill_row, _make_piece(fill_texture, x0, x1 - x0))
			if frame_texture:
				_add(_frame_row, _make_piece(frame_texture, x0, x1 - x0))
		_fill_clip.position = Vector2.ZERO
		_fill_row.position = Vector2.ZERO
		_update_fill()
		return

	if count <= 2:
		# No middle cells: the two bone caps are the whole bar.
		if fill_texture:
			_add(_fill_row, _make_fill_piece(fill_texture, bone_w * 0.5, size.x - bone_w))
	else:
		if fill_texture:
			_add(_fill_row, _make_fill_piece(fill_texture, bone_w * 0.5, _left_end - bone_w * 0.5))
			_add(_fill_row, _make_fill_piece(fill_texture, size.x - _right_end, _right_end - bone_w * 0.5))

		var middle := count - 2
		var cell_w := _seg_area / maxf(middle, 1.0)
		for i in middle:
			var x0 := _left_end + roundf(i * cell_w)
			var x1 := minf(_left_end + roundf((i + 1) * cell_w), size.x - _right_end)
			if x1 - x0 < 1.0:
				continue
			if fill_texture:
				_add(_fill_row, _make_piece(fill_texture, x0, x1 - x0))
			if frame_texture:
				_add(_frame_row, _make_piece(frame_texture, x0, x1 - x0))

	if bone_texture:
		_left_bone = _add_bone(0.0, bone_w, _full_bone)
		_right_bone = _add_bone(size.x - bone_w, bone_w, _full_bone)
	else:
		_left_bone = null
		_right_bone = null

	# The fill starts at the left bone's centre and the row is shifted by the
	# same amount, so the red can run into the bone without a gap.
	var start := bone_w * 0.5 if bone_texture else 0.0
	_fill_clip.position = Vector2(start, 0.0)
	_fill_row.position = Vector2(-start, 0.0)
	_update_fill()


func _bone_width() -> float:
	if bone_texture == null or bone_region.size.y <= 0.0:
		return 0.0
	return size.y * bone_height_ratio * bone_region.size.x / bone_region.size.y


func _make_bone_atlas(tex: Texture2D) -> AtlasTexture:
	if tex == null:
		return null
	var crop := AtlasTexture.new()
	crop.atlas = tex
	crop.region = bone_region
	return crop


func _add_bone(x: float, w: float, tex: Texture2D) -> TextureRect:
	var h := size.y * bone_height_ratio
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.position = Vector2(x, (size.y - h) * 0.5)
	t.size = Vector2(w, h)
	_add(_frame_row, t)
	return t


func _make_fill_piece(tex: Texture2D, x: float, w: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.position = Vector2(x, 0)
	t.size = Vector2(w, size.y)
	return t


func _make_piece(tex: Texture2D, x: float, w: float) -> NinePatchRect:
	var p := NinePatchRect.new()
	p.texture = tex
	p.patch_margin_left = cap_left
	p.patch_margin_right = cap_right
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.position = Vector2(x, 0)
	p.size = Vector2(w, size.y)
	return p


func _update_color() -> void:
	if _material:
		_material.set_shader_parameter("tint", fill_color)
		_material.set_shader_parameter("threshold", recolor_threshold)


func _update_fill() -> void:
	if not is_inside_tree():
		return
	_ensure_layers()
	var count := ceili(max_hp / hp_per_segment)
	var width := 0.0
	if bone_texture == null:
		width = size.x * clampf(_shown_hp / max_hp, 0.0, 1.0)
	elif count <= 2:
		var bone_w := _bone_width()
		width = (size.x - bone_w) * clampf(_shown_hp / maxf(count, 1.0), 0.0, 1.0)
	elif _shown_hp > 0.0:
		var cap_red := _left_end - _bone_width() * 0.5
		var middle := count - 2
		var cell_w := _seg_area / maxf(middle, 1.0)
		if _shown_hp <= 1.0:
			width = cap_red * _shown_hp
			if _shown_hp >= 1.0:
				width += FILL_EDGE_OVERLAP
		elif _shown_hp < count - 1:
			width = cap_red + (_shown_hp - 1.0) * cell_w + FILL_EDGE_OVERLAP
		elif _shown_hp <= count - 1:
			width = cap_red + _seg_area
		else:
			width = cap_red + _seg_area + cap_red * (_shown_hp - (count - 1.0))
		width = minf(width, size.x - _bone_width())
	_fill_clip.size = Vector2(maxf(0.0, width), size.y)
	_update_bones()


## The right bone is whole only at full health; the left joins it when dying.
func _update_bones() -> void:
	if _left_bone == null or _right_bone == null:
		return
	var left_tex := _broken_bone if hp <= 0.0 else _full_bone
	var right_tex := _broken_bone if hp < max_hp else _full_bone
	if _left_bone.texture != left_tex:
		_left_bone.texture = left_tex
	if _right_bone.texture != right_tex:
		_right_bone.texture = right_tex
