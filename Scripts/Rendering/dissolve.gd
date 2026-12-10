class_name Dissolve

## Dissolves a model: its meshes are eaten away in blocks from the feet up, with a glowing edge.
## Used by an enemy's death (EnemyDeath) and meant for anything that should vanish rather than pop
## out, such as a swap of models hidden behind it. The meshes' own materials are swapped for a
## shared dissolve material that draws the same texture, so start it only when the model is done
## with: it is not put back. See docs/effects.md

const SHADER := preload("res://Scripts/Rendering/dissolve.gdshader")
const DEFAULT_EDGE_COLOR := Color(1.0, 0.55, 0.15)

# One material per [texture, colour, edge colour], shared by every model
static var _materials := {}

## Waits delay seconds, then dissolves every visible mesh under root over duration seconds. The
## tween belongs to root, so it stops if root is freed; add a callback to it to free root at the
## end. Meshes whose material the shader can't copy (half-transparent ones such as the ghost's, or
## unknown shaders) fade out instead
## Meshes in skip are left alone, for example ones the caller hides itself
static func run(root: Node3D, duration: float = 1.0, edge_color: Color = DEFAULT_EDGE_COLOR,
		delay: float = 0.0, skip: Array = []) -> Tween:
	var tween := root.create_tween()
	if delay > 0.0:
		tween.tween_interval(delay)
	var meshes: Array[GeometryInstance3D] = []
	tween.tween_callback(func() -> void:
		meshes.assign(_start(root, edge_color, skip)))
	tween.tween_method(func(progress: float) -> void:
		for mesh in meshes:
			if not is_instance_valid(mesh):
				continue
			if mesh.has_meta(&"dissolve_fade"):
				mesh.transparency = progress
			else:
				mesh.set_instance_shader_parameter(&"progress", progress), 0.0, 1.0, duration)
	return tween

# Swaps the materials and returns the meshes to drive
static func _start(root: Node3D, edge_color: Color, skip: Array) -> Array[GeometryInstance3D]:
	if root is Character:
		(root as Character).stop_flash()
	var meshes: Array[GeometryInstance3D] = []
	var bounds := AABB()
	var found := false
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null or not mesh.is_visible_in_tree() or mesh.has_meta(Character.EFFECT_MESH) \
				or mesh in skip:
			continue
		# Only the root's own world: the player's inventory preview is in a SubViewport
		if mesh.get_viewport() != root.get_viewport():
			continue
		var box := mesh.global_transform * mesh.get_aabb()
		bounds = box if not found else bounds.merge(box)
		found = true
		meshes.append(mesh)
	for mesh: MeshInstance3D in meshes:
		# The outline would stay as a whole silhouette
		mesh.material_overlay = null
		var swapped := true
		var surface_materials: Array[Material] = []
		for surface in mesh.mesh.get_surface_count():
			var material := _dissolve_material_for(mesh.get_active_material(surface), edge_color)
			if material == null:
				swapped = false
				break
			surface_materials.append(material)
		if not swapped:
			mesh.set_meta(&"dissolve_fade", true)
			continue
		mesh.material_override = null
		for surface in surface_materials.size():
			mesh.set_surface_override_material(surface, surface_materials[surface])
		mesh.set_instance_shader_parameter(&"progress", 0.0)
		mesh.set_instance_shader_parameter(&"bottom", bounds.position.y)
		mesh.set_instance_shader_parameter(&"top", bounds.end.y)
	return meshes

# The shared dissolve material drawing what this material draws, or null if it can't be copied
static func _dissolve_material_for(material: Material, edge_color: Color) -> ShaderMaterial:
	var texture: Texture2D = null
	var color := Color.WHITE
	var shader_material := material as ShaderMaterial
	var base := material as BaseMaterial3D
	if shader_material != null:
		texture = shader_material.get_shader_parameter(&"albedo_texture") as Texture2D
		if texture == null:
			return null
	elif base != null:
		if base.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA \
				or base.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
			return null
		texture = base.albedo_texture
		color = base.albedo_color
	else:
		return null
	var key := [texture, color, edge_color]
	if not _materials.has(key):
		var dissolve := ShaderMaterial.new()
		dissolve.shader = SHADER
		dissolve.set_shader_parameter(&"albedo_texture", texture)
		dissolve.set_shader_parameter(&"use_texture", texture != null)
		dissolve.set_shader_parameter(&"albedo_color", color)
		dissolve.set_shader_parameter(&"edge_color", edge_color)
		_materials[key] = dissolve
	return _materials[key]
