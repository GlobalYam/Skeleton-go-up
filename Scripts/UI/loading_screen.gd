extends CanvasLayer

## Full-screen loading overlay for starting the game from the main menu.
##
## It loads the game scene, instantiates every visual that gameplay normally creates on demand
## (see `Scripts/Effects/effect_catalog.gd` and the item models in ItemRegistery), then reveals the
## game. This is where particle systems, attacks, coins, enemies and item models get their materials
## and rendering pipelines ready, instead of stuttering on the first kill or drop.
##
## The tree is paused while the overlay is up, so the player cannot act behind it. LoadingScreen
## itself runs with PROCESS_MODE_ALWAYS so its progress bar and coroutine keep going.

## How much of the bar is the scene resource load; the rest is instancing and warming.
const LOAD_PROGRESS_SHARE := 0.5
## How many warmup scenes are instantiated together before one frame is allowed to draw.
const WARM_BATCH_SIZE := 4
const FADE_OUT_SECONDS := 0.25
## The fade to black when the player presses Play, before anything loads
const FADE_IN_SECONDS := 0.6
## The title, status and progress bar panel is hidden for now: only a small "Loading..." in the
## bottom right corner shows (to be looked at again; the bar still gets its values)
const SHOW_PANEL := false

## The scenes that are normally created on demand. Kept in its own script so the list can grow
## without making this file larger; preloaded here so a fresh checkout does not need the editor's
## global class cache.
const CATALOG := preload("res://Scripts/Effects/effect_catalog.gd")

## Also instantiate every distinct item model, so the first chest or pickup does not compile one.
@export var warm_item_models := true

@onready var backdrop: ColorRect = $Backdrop
@onready var center: CenterContainer = $Center
@onready var status_label: Label = %StatusLabel
@onready var progress_bar: ProgressBar = %ProgressBar
@onready var corner_label: Label = $CornerLabel

var _loading := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide_loading()

func is_loading() -> bool:
	return _loading

func show_loading(text := "Loading...") -> void:
	_loading = true
	backdrop.modulate.a = 1.0
	center.modulate.a = 1.0
	corner_label.modulate.a = 1.0
	backdrop.visible = true
	center.visible = SHOW_PANEL
	corner_label.visible = not SHOW_PANEL
	set_progress(0.0, text)

func hide_loading() -> void:
	backdrop.visible = false
	center.visible = false
	corner_label.visible = false
	_loading = false

func set_progress(value: float, text := "") -> void:
	var clamped := clampf(value, 0.0, 1.0)
	progress_bar.value = clamped * 100.0
	if not text.is_empty():
		status_label.text = text

## Loads and starts the game behind the overlay. Returns true once the game is running.
## Call it with await; a false result means the main menu is still the current scene.
func load_game(scene: PackedScene) -> bool:
	if _loading:
		return false
	if scene == null:
		push_error("LoadingScreen: no game scene was given")
		return false

	_loading = true
	get_tree().paused = true
	await _fade_in()
	show_loading("Loading...")

	var packed := scene
	if not scene.resource_path.is_empty():
		packed = await _load_threaded(scene.resource_path)
	if packed == null:
		return _fail("Could not load the game.")

	set_progress(LOAD_PROGRESS_SHARE, "Starting...")
	# Let the overlay draw once and avoid changing scenes while the caller is still being added.
	await get_tree().process_frame
	var err := get_tree().change_scene_to_packed(packed)
	if err != OK:
		return _fail("Could not start the game.")

	# change_scene_to_packed swaps the scene at the end of the frame.
	await get_tree().process_frame
	await get_tree().process_frame

	# Keep the new scene paused even if one of its _ready() methods normally unpauses.
	get_tree().paused = true
	await _warm_up()

	get_tree().paused = false
	await _fade_out()
	hide_loading()
	return true

func _load_threaded(path: String) -> PackedScene:
	if ResourceLoader.has_cached(path):
		return ResourceLoader.load(path) as PackedScene

	var err := ResourceLoader.load_threaded_request(path)
	if err != OK:
		push_error("LoadingScreen: could not start loading %s (error %d)" % [path, err])
		return null

	var progress: Array = []
	while true:
		var status := ResourceLoader.load_threaded_get_status(path, progress)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			return ResourceLoader.load_threaded_get(path) as PackedScene
		if status == ResourceLoader.THREAD_LOAD_FAILED \
				or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			push_error("LoadingScreen: failed to load " + path)
			return null
		var value := 0.0 if progress.is_empty() else float(progress[0])
		set_progress(value * LOAD_PROGRESS_SHARE, "Loading...")
		await get_tree().process_frame
	return null

## Instantiates the catalog and the item models together under a hidden, non-processing node, so
## Godot sees every mesh, material and particle system before normal play begins. Batching keeps
## the memory spike small and lets the progress bar keep updating.
func _warm_up() -> void:
	var game := get_tree().current_scene
	if game == null:
		return

	# The hit flash's cut-out material is made in code on the first hit, see Character.flash()
	Character.warm_flash()

	var warm_root := Node3D.new()
	warm_root.name = "LoadingScreenWarmup"
	warm_root.visible = false
	warm_root.process_mode = Node.PROCESS_MODE_DISABLED
	game.add_child(warm_root)

	var scenes: Array[PackedScene] = []
	for path in CATALOG.SCENE_PATHS:
		var packed := load(path) as PackedScene
		if packed == null:
			push_warning("LoadingScreen: could not load " + path)
			continue
		scenes.append(packed)
	if warm_item_models:
		scenes.append_array(_item_model_scenes())

	var total := scenes.size()
	if total == 0:
		warm_root.queue_free()
		return

	var warmed := 0
	while warmed < total:
		var batch: Array[Node] = []
		var batch_end := mini(warmed + WARM_BATCH_SIZE, total)
		for i in range(warmed, batch_end):
			var node := scenes[i].instantiate()
			if node == null:
				continue
			warm_root.add_child(node)
			if node is GPUParticles3D:
				var particles := node as GPUParticles3D
				particles.emitting = true
				if particles.one_shot:
					particles.restart()
			batch.append(node)
		warmed = batch_end
		var share := float(warmed) / float(total)
		set_progress(
				LOAD_PROGRESS_SHARE + (1.0 - LOAD_PROGRESS_SHARE) * share,
				"Preparing effects...")
		await get_tree().process_frame
		for node in batch:
			node.queue_free()

	warm_root.queue_free()
	await get_tree().process_frame

## One PackedScene per distinct model the item registry can spawn, including visual profiles.
## Loading the ItemData already loaded the PackedScene; this instantiates it once for its materials.
func _item_model_scenes() -> Array[PackedScene]:
	var scenes: Array[PackedScene] = []
	var seen := {}
	for item in ItemRegistery.get_all():
		if item == null:
			continue
		_add_scene(item.model, scenes, seen)
		var profile: Variant = item.get("visual_profile")
		if profile != null:
			_add_scene(profile.get("visual_scene"), scenes, seen)
	return scenes

func _add_scene(scene: Variant, scenes: Array[PackedScene], seen: Dictionary) -> void:
	var packed := scene as PackedScene
	if packed == null:
		return
	var key := packed.resource_path
	if key.is_empty():
		key = str(packed.get_instance_id())
	if seen.has(key):
		return
	seen[key] = true
	scenes.append(packed)

## Black over the main menu, before the overlay's text shows
func _fade_in() -> void:
	backdrop.modulate.a = 0.0
	backdrop.visible = true
	center.visible = false
	var tween := create_tween()
	tween.tween_property(backdrop, "modulate:a", 1.0, FADE_IN_SECONDS)
	await tween.finished

## Only the text fades: the screen stays black, and the game fades in from black itself (the
## player's intro puts its own black screen under this one)
func _fade_out() -> void:
	var tween := create_tween().set_parallel(true)
	tween.tween_property(center, "modulate:a", 0.0, FADE_OUT_SECONDS)
	tween.tween_property(corner_label, "modulate:a", 0.0, FADE_OUT_SECONDS)
	await tween.finished

func _fail(message: String) -> bool:
	push_error("LoadingScreen: " + message)
	set_progress(1.0, message)
	get_tree().paused = false
	hide_loading()
	return false
