class_name DebugRoomPicker
extends CanvasLayer

## Debug tool, opened with L while the debug menu (DebugUI) is open: lists every room in
## RunManager.room_pool by type, with a picture of each, and loads the one clicked as the next room
## of the run without moving depth or floor on (RunManager.debug_load_room). The game is paused
## while it is open. L or the Close button closes it.
##
## The pictures are taken in game: each room scene is made with its scripts removed, so it spawns
## no enemies and plays no sounds, put in a hidden viewport with its own world, photographed from
## the game camera's angle and freed. They are kept until the game closes

const PREVIEW_SIZE := Vector2i(320, 180)
## Same direction as the player's camera offset in skellington.tscn
const VIEW_DIRECTION := Vector3(16, 28, 16)
const TYPE_ORDER: Array[RoomData.RoomType] = [
	RoomData.RoomType.COMBAT,
	RoomData.RoomType.ELITE,
	RoomData.RoomType.BOSS,
	RoomData.RoomType.TREASURE,
	RoomData.RoomType.SHOP,
	RoomData.RoomType.DEBUG,
]

## Room scene path -> preview texture, kept between openings
static var _previews: Dictionary = {}

var _was_paused: bool = false
var _buttons: Dictionary = {} # RoomData -> Button
var _list: VBoxContainer
var _viewport: SubViewport
var _camera: Camera3D
var _building: bool = false

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_L:
		get_viewport().set_input_as_handled()
		close()

func open() -> void:
	if visible:
		return
	_was_paused = get_tree().paused
	get_tree().paused = true
	visible = true
	_fill_list()
	_make_missing_previews()

func close() -> void:
	visible = false
	get_tree().paused = _was_paused

func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = Color(0, 0, 0, 0.85)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	background.add_child(margin)

	var column := VBoxContainer.new()
	margin.add_child(column)

	var header := HBoxContainer.new()
	column.add_child(header)
	var title := Label.new()
	title.text = "Load room (depth %d stays)  -  L to close" % RunManager.current_depth
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.name = "Title"
	header.add_child(title)
	for step in [-1, 1]:
		var floor_button := Button.new()
		floor_button.text = "Floor %+d" % step
		floor_button.pressed.connect(_change_floor.bind(step))
		header.add_child(floor_button)
	var close_button := Button.new()
	close_button.text = "Close"
	close_button.pressed.connect(close)
	header.add_child(close_button)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)

	_viewport = SubViewport.new()
	_viewport.size = PREVIEW_SIZE
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.world_3d = World3D.new()
	_viewport.world_3d.environment = _game_environment()
	add_child(_viewport)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_viewport.add_child(_camera)

## The game's environment (sky, ambient light) without its compositor effects, or a plain one
func _game_environment() -> Environment:
	for node in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		var environment := (node as WorldEnvironment).environment
		if environment != null:
			return environment
	var fallback := Environment.new()
	fallback.background_mode = Environment.BG_COLOR
	fallback.background_color = Color(0.1, 0.1, 0.12)
	fallback.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	fallback.ambient_light_color = Color.WHITE
	fallback.ambient_light_energy = 0.6
	return fallback

func _fill_list() -> void:
	(find_child("Title", true, false) as Label).text = \
		"Load room (depth %d, floor %d stay)  -  L to close" % [RunManager.current_depth, RunManager.current_floor]
	for child in _list.get_children():
		child.queue_free()
	_buttons.clear()
	for type in TYPE_ORDER:
		var rooms: Array = RunManager.room_pool.filter(func(r: RoomData) -> bool:
			return r.room_type == type and r.room_scene != null)
		if rooms.is_empty():
			continue
		rooms.sort_custom(func(a: RoomData, b: RoomData) -> bool: return a.room_name < b.room_name)
		var heading := Label.new()
		heading.text = RoomData.RoomType.keys()[type].capitalize()
		heading.add_theme_font_size_override("font_size", 28)
		_list.add_child(heading)
		var grid := HFlowContainer.new()
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 12)
		_list.add_child(grid)
		for room: RoomData in rooms:
			var button := Button.new()
			button.text = "%s (%s)" % [room.room_name, _size_name(room.room_scene)]
			button.custom_minimum_size = Vector2(PREVIEW_SIZE) + Vector2(16, 40)
			button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			button.expand_icon = true
			button.icon = _previews.get(room.room_scene.resource_path, room.reward_icon)
			button.pressed.connect(_on_room_chosen.bind(room))
			grid.add_child(button)
			_buttons[room] = button

## The room's size as set on its root node (BaseRoom.room_size), read from the scene without making it.
## The names come from the room's own script: naming BaseRoom here would make a loop of script
## references (BaseRoom -> RunManager -> this) that stops the scripts compiling
func _size_name(scene: PackedScene) -> String:
	var state := scene.get_state()
	var script: Script = null
	var size: Variant = null
	for i in state.get_node_property_count(0):
		match state.get_node_property_name(0, i):
			&"script":
				script = state.get_node_property_value(0, i)
			&"room_size":
				size = state.get_node_property_value(0, i)
	if script == null:
		return "?"
	var sizes: Dictionary = script.get_script_constant_map().get("RoomSize", {})
	if size == null:
		size = sizes.get("MEDIUM", 1)
	return String(sizes.find_key(size)).capitalize()

## Moves the run to another floor (at least 1) for the room loaded next, such as a boss room on a
## big boss floor (BaseRoom.big_boss_every_floors). Enemy scaling follows the floor too
func _change_floor(step: int) -> void:
	RunManager.current_floor = maxi(1, RunManager.current_floor + step)
	_fill_list()
	_make_missing_previews()

func _on_room_chosen(room: RoomData) -> void:
	visible = false
	get_tree().paused = false
	RunManager.debug_load_room(room)

## Takes the pictures not taken yet, one room at a time, putting each on its button as it is done
func _make_missing_previews() -> void:
	if _building:
		return
	_building = true
	for room: RoomData in _buttons.keys():
		if not visible:
			break
		var path := room.room_scene.resource_path
		if not _previews.has(path):
			_previews[path] = await _take_preview(room.room_scene)
		var button := _buttons.get(room) as Button
		if is_instance_valid(button):
			button.icon = _previews[path]
	_building = false

func _take_preview(scene: PackedScene) -> Texture2D:
	var room := scene.instantiate()
	_strip(room)
	room.process_mode = Node.PROCESS_MODE_DISABLED
	_viewport.add_child(room)
	# One frame for meshes made after entering the tree (CSG) to get their size
	await get_tree().process_frame
	_frame_camera(_room_bounds(room))
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var image := _viewport.get_texture().get_image()
	room.queue_free()
	return ImageTexture.create_from_image(image)

## Removes every script (no enemy spawning, no RunManager calls) and stops sounds from autoplaying
func _strip(root: Node) -> void:
	var nodes := root.find_children("*", "", true, false)
	nodes.append(root)
	for node in nodes:
		node.set_script(null)
		if "autoplay" in node:
			node.set("autoplay", false)

## The box around everything visible in the room: meshes, CSG and GridMap cells
func _room_bounds(room: Node) -> AABB:
	var bounds := AABB()
	var found := false
	for node in room.find_children("*", "", true, false):
		var box := AABB()
		if node is MeshInstance3D or node is CSGShape3D or node is MultiMeshInstance3D:
			var visual := node as VisualInstance3D
			if not visual.is_visible_in_tree():
				continue
			box = visual.global_transform * visual.get_aabb()
		elif node is GridMap:
			var grid := node as GridMap
			if not grid.visible:
				continue
			var cells := grid.get_used_cells()
			if cells.is_empty():
				continue
			box = AABB(grid.global_transform * grid.map_to_local(cells[0]), Vector3.ZERO)
			for cell in cells:
				box = box.expand(grid.global_transform * grid.map_to_local(cell))
			box = box.grow(grid.cell_size.length() * 0.5)
		else:
			continue
		if box.size == Vector3.ZERO:
			continue
		bounds = box if not found else bounds.merge(box)
		found = true
	if not found:
		bounds = AABB(Vector3(-10, 0, -10), Vector3(20, 1, 20))
	return bounds

## Points the orthographic camera at the room from the game's angle, just big enough to see it all
func _frame_camera(bounds: AABB) -> void:
	var center := bounds.get_center()
	var reach := bounds.size.length()
	var view := Transform3D(Basis.looking_at(-VIEW_DIRECTION.normalized()), center + VIEW_DIRECTION.normalized() * reach)
	var half := Vector2.ZERO
	for i in 8:
		var corner := view.affine_inverse() * bounds.get_endpoint(i)
		half.x = maxf(half.x, absf(corner.x))
		half.y = maxf(half.y, absf(corner.y))
	var aspect := float(PREVIEW_SIZE.x) / PREVIEW_SIZE.y
	_camera.transform = view
	_camera.size = maxf(half.y * 2.0, half.x * 2.0 / aspect) * 1.05
	_camera.near = 0.05
	_camera.far = reach * 2.5
