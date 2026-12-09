class_name CharacterOutline
extends Node

## Experimental: a one-game-pixel outline round every character (the player, enemies, the
## shopkeepers) and prop. Their meshes get an overlay that draws the back faces pushed out by one
## pixelate block (see PixelateEffect). Meshes added later (worn items, enemies of a new room) are
## found as they enter the tree. Character.flash() keeps it. On or off is the "Character Outlines"
## setting (SettingsManager.outlines); enabled follows it

@export var enabled := true:
	set(value):
		enabled = value
		if is_inside_tree():
			_apply_to_all()
@export var color := Color.BLACK:
	set(value):
		color = value
		_material.set_shader_parameter(&"outline_color", color)
## Outline width in game pixels (pixelate blocks)
@export_range(1, 4) var width := 1

const SHADER := preload("res://Scripts/Rendering/character_outline.gdshader")
const OUTLINED := &"character_outline"

static var _material: ShaderMaterial = _make_material()
static var _active := false

static func _make_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	return material

## The overlay a mesh should have when nothing else is on it: the outline, or null
static func overlay_for(mesh: GeometryInstance3D) -> Material:
	if _active and mesh != null and mesh.has_meta(OUTLINED):
		return _material
	return null

func _ready() -> void:
	_material.set_shader_parameter(&"outline_color", color)
	enabled = SettingsManager.outlines
	SettingsManager.outlines_changed.connect(func(on: bool) -> void: enabled = on)
	get_tree().node_added.connect(_on_node_added)
	_apply_to_all()

func _exit_tree() -> void:
	_active = false

func _process(_delta: float) -> void:
	_material.set_shader_parameter(&"width_pixels", float(width) * _block_pixels())

## One pixelate block in screen pixels, as PixelateEffect works it out
func _block_pixels() -> float:
	var viewport := get_viewport()
	var height := render_height(viewport)
	var pixel_size := 1
	for compositor in [_camera_compositor(viewport), _environment_compositor()]:
		if compositor == null:
			continue
		for effect in compositor.compositor_effects:
			if effect is PixelateEffect and effect.enabled:
				pixel_size = effect.pixel_size
	return maxf(1.0, roundf(pixel_size * height / 1080.0))

## The height the 3D image is drawn at, in real screen pixels, which is what PixelateEffect and the
## outline shader (VIEWPORT_SIZE) work in. Not get_visible_rect(): with the canvas_items stretch mode
## that is the UI's 1152x648-based canvas, not the window
static func render_height(viewport: Viewport) -> float:
	var window := viewport as Window
	if window != null:
		return float(window.size.y)
	var sub := viewport as SubViewport
	if sub != null:
		return float(sub.size.y)
	return viewport.get_visible_rect().size.y

func _camera_compositor(viewport: Viewport) -> Compositor:
	var camera := viewport.get_camera_3d()
	return camera.compositor if camera != null else null

func _environment_compositor() -> Compositor:
	var world_environment := get_tree().get_first_node_in_group(&"_world_environment")
	if world_environment == null:
		for node in get_tree().root.find_children("*", "WorldEnvironment", true, false):
			world_environment = node
			node.add_to_group(&"_world_environment")
			break
	return world_environment.compositor if world_environment != null else null

func _apply_to_all() -> void:
	_active = enabled
	for node in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		_on_node_added(node)
	if not enabled:
		for node in get_tree().root.find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			if mesh.has_meta(OUTLINED) and mesh.material_overlay == _material:
				mesh.material_overlay = null

func _on_node_added(node: Node) -> void:
	var mesh := node as MeshInstance3D
	if mesh == null or not _active or not _is_character_mesh(mesh):
		return
	mesh.set_meta(OUTLINED, true)
	# A flash in progress keeps its overlay; it puts the outline back when it ends
	if mesh.material_overlay == null:
		mesh.material_overlay = _material

## Drawn in the game's own view (not the inventory preview), and either any mesh of a prop, or a
## mesh under the skeleton of the player, an enemy or a shopkeeper (so the player's camera overlay
## and the like are left out)
func _is_character_mesh(mesh: MeshInstance3D) -> bool:
	if mesh.get_viewport() != get_tree().root:
		return false
	var under_skeleton := false
	var current := mesh.get_parent()
	while current != null:
		if current is Skeleton3D:
			under_skeleton = true
		if current is Prop:
			return true
		if current is Player or current is Enemy or current is Shopkeeper or current is RingShop:
			return under_skeleton
		current = current.get_parent()
	return false
