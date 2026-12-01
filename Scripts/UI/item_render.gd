class_name ItemRender
extends Node

## Still pictures of item models for the UI: bag slots, the tooltip, the shop and the equipment
## list. Each model is rendered once in a hidden 3D view and the picture is cached. The texture
## is handed out at once and filled in a frame later, so no UI waits for it. Items without a
## model, and headless runs (which do not render), get the hand-made icon instead.
## The stage helpers (build_stage, add_display_model, frame) are shared with ItemSpinView

const SIZE := 128
## 3/4 view: the camera turns this far around the model and looks down this much
const YAW_DEGREES := 35.0
const PITCH_DEGREES := 25.0
## Room around the model, as a share of its size
const MARGIN := 1.05

static var _cache: Dictionary[String, ImageTexture] = {}
static var _renderer: ItemRender

var _queue: Array[Dictionary] = []
var _busy := false
var _viewport: SubViewport
var _pivot: Node3D
var _camera: Camera3D

## The picture for an item: a render of its model, or its icon when it has no model
static func icon_for(data: ItemData) -> Texture2D:
	if data == null:
		return null
	return icon_for_scene(data.model, data.icon)

## The picture of a scene, cached per scene. fallback is returned when there is nothing to render.
## child shows only that child of the scene, for scenes that hold several models such as a ring's
## tiers: past the end it is the last one, -1 shows the whole scene
static func icon_for_scene(scene: PackedScene, fallback: Texture2D = null, child := -1) -> Texture2D:
	if scene == null or DisplayServer.get_name() == "headless":
		return fallback
	var key := scene.resource_path
	if key.is_empty():
		key = str(scene.get_instance_id())
	if child >= 0:
		child = mini(child, _child_count(scene) - 1)
		key += "#%d" % child
	if _cache.has(key):
		return _cache[key]

	var texture := ImageTexture.create_from_image(
		Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8))
	_cache[key] = texture
	var renderer := _get_renderer()
	renderer._queue.append({"scene": scene, "texture": texture, "child": child})
	renderer._start()
	return texture

# How many children a scene's root has, read without instantiating it
static func _child_count(scene: PackedScene) -> int:
	var state := scene.get_state()
	var count := 0
	for i in state.get_node_count():
		# The root's path is ".", its children's are "./name"
		if state.get_node_path(i).get_name_count() == 2:
			count += 1
	return count

# Removes every child but one, which is shown even if the scene hides it
static func _keep_child(model: Node3D, index: int) -> void:
	var keep := model.get_child(index)
	for node in model.get_children():
		if node != keep:
			model.remove_child(node)
			node.free()
	if keep is Node3D:
		(keep as Node3D).show()

static func _get_renderer() -> ItemRender:
	if _renderer == null or not is_instance_valid(_renderer):
		_renderer = ItemRender.new()
		_renderer.name = "ItemRender"
		var tree := Engine.get_main_loop() as SceneTree
		tree.root.add_child.call_deferred(_renderer)
	return _renderer

func _init() -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(SIZE, SIZE)
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	var stage := build_stage(_viewport)
	_pivot = stage[0]
	_camera = stage[1] as Camera3D

func _ready() -> void:
	_start()

func _start() -> void:
	if not _busy and is_inside_tree() and not _queue.is_empty():
		_run()

## A render can come out wrong: in game, the weapon equipped at start rendered from inside its
## handle. So the view keeps drawing for up to FRAMES_PER_TRY frames until two frames match, and
## a model still empty after that goes to the back of the queue, up to MAX_TRIES times
const FRAMES_PER_TRY := 30
const MAX_TRIES := 5

func _run() -> void:
	_busy = true
	while not _queue.is_empty():
		var job: Dictionary = _queue.pop_front()
		var radius := add_display_model(job["scene"], _pivot, job["child"])
		frame(_camera, radius)
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		# Keep drawing until two frames in a row match. In game, the first frame drawn after
		# the camera moves can still show the camera's old place (inside the model)
		var image: Image = null
		var previous: Image = null
		for i in FRAMES_PER_TRY:
			await RenderingServer.frame_post_draw
			image = _viewport.get_texture().get_image()
			if radius <= 0.0:
				break
			if not _is_empty(image) and previous != null and image.get_data() == previous.get_data():
				break
			previous = image
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		for child in _pivot.get_children():
			child.free()

		if not _is_empty(image):
			(job["texture"] as ImageTexture).set_image(image)
			continue
		var scene := job["scene"] as PackedScene
		var tries: int = job.get("tries", 0) + 1
		if radius > 0.0 and tries < MAX_TRIES:
			job["tries"] = tries
			_queue.append(job)
		elif radius > 0.0:
			push_warning("ItemRender: %s still renders empty after %d tries" % [scene.resource_path, tries])
	_busy = false

static func _is_empty(image: Image) -> bool:
	return image == null or image.is_empty() or image.get_used_rect().size == Vector2i.ZERO

## Adds light, a camera and an empty pivot to a viewport. Returns [pivot, camera]
static func build_stage(viewport: SubViewport) -> Array[Node3D]:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = 0.6
	var world := WorldEnvironment.new()
	world.environment = environment
	viewport.add_child(world)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
	viewport.add_child(light)

	var pivot := Node3D.new()
	viewport.add_child(pivot)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	viewport.add_child(camera)
	return [pivot, camera]

## Instantiates a scene under pivot with its mesh centre on the pivot, and without gameplay
## areas. child keeps only that child of the scene and shows it, -1 keeps everything.
## Returns the radius around the centre, for frame()
static func add_display_model(scene: PackedScene, pivot: Node3D, child := -1) -> float:
	if scene == null:
		return 0.0
	var model := scene.instantiate() as Node3D
	if model == null:
		return 0.0
	if child >= 0 and child < model.get_child_count():
		_keep_child(model, child)
	for node in model.find_children("*", "CollisionObject3D", true, false):
		node.get_parent().remove_child(node)
		node.free()
	var bounds := EquipmentVisuals.authored_bounds(model)
	model.position = -bounds.get_center()
	pivot.add_child(model)
	return bounds.size.length() * 0.5

## Points a camera at target from the 3/4 view, fitting a sphere of radius. The camera becomes
## orthographic. target is in the camera's parent space (the pivot's position)
static func frame(camera: Camera3D, radius: float, target := Vector3.ZERO) -> void:
	radius = maxf(radius, 0.01)
	var direction := (Basis(Vector3.UP, deg_to_rad(YAW_DEGREES))
		* Basis(Vector3.RIGHT, deg_to_rad(-PITCH_DEGREES))) * Vector3.BACK
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.transform = Transform3D(Basis.looking_at(-direction, Vector3.UP),
		target + direction * radius * 4.0)
	camera.size = radius * 2.0 * MARGIN
	camera.near = radius * 0.1
	camera.far = radius * 10.0
