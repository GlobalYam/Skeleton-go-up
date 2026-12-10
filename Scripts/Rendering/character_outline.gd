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
		for material in _all_materials():
			material.set_shader_parameter(&"outline_color", color)
## Outline width in game pixels (pixelate blocks)
@export_range(1, 4) var width := 1

const SHADER := preload("res://Scripts/Rendering/character_outline.gdshader")
## For meshes that cut holes by alpha (see cutout_of). Every other mesh keeps the plain SHADER
const CUTOUT_SHADER := preload("res://Scripts/Rendering/character_outline_cutout.gdshader")
const OUTLINED := &"character_outline"
## The dropped coins' material draws its own outline (coin_sprite.gdshader); its width follows this one
const COIN_MATERIAL := preload("res://Scenes/Items/coin_sprite_material.tres")

## Alpha below this is cut away on meshes that cut holes by alpha (Gear_Master.gdshader uses 0.3)
const DEFAULT_ALPHA_CUT := 0.3

static var _material: ShaderMaterial = _make_material()
# Outline materials for meshes that cut holes by alpha, one per texture: Texture2D -> ShaderMaterial
static var _cut_materials := {}
static var _active := false

static func _make_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	return material

## The overlay a mesh should have when nothing else is on it: its outline, or null
static func overlay_for(mesh: GeometryInstance3D) -> Material:
	if _active and mesh != null and mesh.has_meta(OUTLINED):
		return _material_for(mesh)
	return null

## The texture whose alpha cuts holes in a mesh, such as the tuft cards on the knight helmets, and
## the cut-off, as [texture, cut]; [null, 0] for a solid mesh. Overlays drawn over the mesh (the
## outline, Character.flash()) use it to leave out the same pixels: without it they cover the whole
## card. Recognises Gear_Master-style shaders (an albedo_texture parameter and ALPHA in the code)
## and StandardMaterial3D with alpha scissor or hash
static func cutout_of(mesh: GeometryInstance3D) -> Array:
	var instance := mesh as MeshInstance3D
	if instance == null or instance.mesh == null:
		return [null, 0.0]
	var material: Material = instance.material_override
	if material == null and instance.mesh.get_surface_count() > 0:
		material = instance.get_active_material(0)
	var shader_material := material as ShaderMaterial
	if shader_material != null and shader_material.shader != null \
			and shader_material.shader.code.contains("ALPHA"):
		var texture := shader_material.get_shader_parameter(&"albedo_texture") as Texture2D
		if texture != null:
			return [texture, DEFAULT_ALPHA_CUT]
	var base := material as BaseMaterial3D
	if base != null and base.albedo_texture != null and base.transparency in [
			BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, BaseMaterial3D.TRANSPARENCY_ALPHA_HASH]:
		return [base.albedo_texture, base.alpha_scissor_threshold]
	return [null, 0.0]

# The shared outline, or the one for the mesh's cut-out texture
static func _material_for(mesh: GeometryInstance3D) -> ShaderMaterial:
	var cutout := cutout_of(mesh)
	var texture := cutout[0] as Texture2D
	if texture == null:
		return _material
	if not _cut_materials.has(texture):
		var material := ShaderMaterial.new()
		material.shader = CUTOUT_SHADER
		material.set_shader_parameter(&"outline_color", _material.get_shader_parameter(&"outline_color"))
		material.set_shader_parameter(&"width_pixels", _material.get_shader_parameter(&"width_pixels"))
		material.set_shader_parameter(&"alpha_texture", texture)
		material.set_shader_parameter(&"alpha_cut", cutout[1])
		_cut_materials[texture] = material
	return _cut_materials[texture]

static func _all_materials() -> Array:
	return [_material] + _cut_materials.values()

func _ready() -> void:
	for material in _all_materials():
		material.set_shader_parameter(&"outline_color", color)
	COIN_MATERIAL.set_shader_parameter(&"outline_color", color)
	enabled = SettingsManager.outlines
	SettingsManager.outlines_changed.connect(func(on: bool) -> void: enabled = on)
	get_tree().node_added.connect(_on_node_added)
	_apply_to_all()

func _exit_tree() -> void:
	_active = false

func _process(_delta: float) -> void:
	var width_pixels := float(width) * _block_pixels()
	for material in _all_materials():
		material.set_shader_parameter(&"width_pixels", width_pixels)
	COIN_MATERIAL.set_shader_parameter(&"width_pixels", width_pixels if _active else 0.0)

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
			if mesh.has_meta(OUTLINED) and mesh.material_overlay in _all_materials():
				mesh.material_overlay = null

func _on_node_added(node: Node) -> void:
	var mesh := node as MeshInstance3D
	if mesh == null or not _active or not _is_character_mesh(mesh):
		return
	mesh.set_meta(OUTLINED, true)
	# A flash in progress keeps its overlay; it puts the outline back when it ends
	if mesh.material_overlay == null:
		mesh.material_overlay = _material_for(mesh)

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
