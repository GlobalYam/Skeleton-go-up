extends Node3D

## Test scene for floating text: the game camera's angle, a near target A, a far target B, two more
## targets and a walking speaker. Keys: 1-4 damage / crit / hurt / heal on A, Space (hold) 12 hits a
## second on A, M heal ticks on A, H a crit on A with a hit stop, B a bark on the walker, T slow motion for the text, R reloads the
## styles. When recorded with Movie Maker it plays a fixed sequence instead. See docs/effects.md

const BARKS := ["Hey!", "Over here!", "Bones!", "You'll pay for that!", "[Ouch]"]

var _cam: Camera3D
var _a: Node3D
var _b: Node3D
var _c: Node3D
var _d: Node3D
var _walker: Node3D
var _t := 0.0
var _auto_fire := 0.0
var _heal_ticks := 0
var _heal_timer := 0.0
var _autoplay := false
var _script_step := 0
var _watched: FloatingText
var _watch_frames := 0

func _ready() -> void:
	_autoplay = Engine.get_write_movie_path() != ""
	_cam = Camera3D.new()
	_cam.fov = 33.0
	add_child(_cam)
	_cam.position = Vector3(16, 28, 16)
	_cam.look_at(Vector3.ZERO)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-50, 30, 0)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	ground.mesh = plane
	add_child(ground)
	_a = _box(Vector3(0, 1, 0))
	_b = _box(Vector3(-9, 1, -9))
	_c = _box(Vector3(4, 1, -3))
	_d = _box(Vector3(-4, 1, 3))
	_walker = _box(Vector3(5, 1, 4))

func _box(at: Vector3) -> Node3D:
	var box := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1, 2, 1)
	box.mesh = mesh
	add_child(box)
	box.position = at
	return box

func _process(delta: float) -> void:
	_t += delta
	if is_instance_valid(_walker):
		_walker.position.x = 5.0 + sin(_t * 1.5) * 4.0
	if _autoplay:
		_play_script()
	else:
		_keys(delta)
	if _heal_ticks > 0:
		_heal_timer -= delta
		if _heal_timer <= 0.0:
			_heal_timer = 0.1
			_heal_ticks -= 1
			FloatingTexts.spawn_number(randi_range(1, 3), _a, FloatingText.Style.HEAL)
	_watch()

func _keys(delta: float) -> void:
	if Input.is_key_pressed(KEY_SPACE):
		_auto_fire -= delta
		if _auto_fire <= 0.0:
			_auto_fire = 1.0 / 12.0
			_hit(_a, FloatingText.Style.DAMAGE)
	else:
		_auto_fire = 0.0

func _unhandled_key_input(event: InputEvent) -> void:
	if _autoplay or not event.is_pressed() or event.is_echo():
		return
	match (event as InputEventKey).keycode:
		KEY_1: _hit(_a, FloatingText.Style.DAMAGE)
		KEY_2: _hit(_a, FloatingText.Style.CRIT)
		KEY_3: _hit(_a, FloatingText.Style.HURT)
		KEY_4: _hit(_a, FloatingText.Style.HEAL)
		KEY_M: _heal_ticks = 10
		KEY_H: _hit_with_stop()
		KEY_B: _bark()
		KEY_T: FloatingTexts.time_mult = 0.2 if FloatingTexts.time_mult == 1.0 else 1.0
		KEY_R: _reload_styles()

func _hit(at: Node3D, style: FloatingText.Style, amount := -1) -> void:
	if amount < 0:
		amount = randi_range(1, 30)
	_watched = FloatingTexts.spawn_number(amount, at, style)
	_watch_frames = 8

# A crit followed by a hit stop like HitStopManager's (time scale 0): the pop should still play
func _hit_with_stop(seconds := 0.2) -> void:
	_hit(_a, FloatingText.Style.CRIT, 9)
	_watch_frames = 12
	Engine.time_scale = 0.0
	await get_tree().create_timer(seconds, true, false, true).timeout
	Engine.time_scale = 1.0

func _bark() -> void:
	if is_instance_valid(_walker):
		FloatingTexts.say(BARKS.pick_random(), _walker)

func _reload_styles() -> void:
	for style: FloatingTextStyle in FloatingTexts.STYLES.values():
		ResourceLoader.load(style.resource_path, "", ResourceLoader.CACHE_MODE_REPLACE)
	print("FloatingText sandbox: styles reloaded")

# Prints the first frames of the newest text, to check when the pop peaks
func _watch() -> void:
	if _watch_frames <= 0 or not is_instance_valid(_watched):
		return
	_watch_frames -= 1
	print("SANDBOX watch age=%.3f scale=%s" % [_watched.age, _watched.scale])

# The recorded sequence, at Movie Maker's fixed frame rate
func _play_script() -> void:
	var steps := [
		[0.2, func() -> void:
			_hit(_a, FloatingText.Style.DAMAGE, 3)
			_hit(_b, FloatingText.Style.CRIT, 7)
			_hit(_c, FloatingText.Style.HURT, 4)
			_hit(_d, FloatingText.Style.HEAL, 2)
			FloatingTexts.say("Over here!", _walker)],
		[0.9, func() -> void: FloatingTexts.say("[Hey] you!", _walker)],
		[1.0, func() -> void: _hit_with_stop()],
		[1.5, func() -> void: _auto_fire = 1.0],
		[1.6, func() -> void: _walker.queue_free()],
		[2.5, func() -> void: _auto_fire = 0.0],
		[3.2, func() -> void:
			FloatingTexts.time_mult = 0.2
			_hit(_a, FloatingText.Style.CRIT, 12)],
		[4.4, func() -> void: FloatingTexts.time_mult = 1.0],
		[4.6, func() -> void:
			_hit(_d, FloatingText.Style.DAMAGE, 1)
			_hit(_a, FloatingText.Style.DAMAGE, 3)
			_hit(_c, FloatingText.Style.DAMAGE, 10)
			_hit(_b, FloatingText.Style.DAMAGE, 99)],
		[5.6, func() -> void: _heal_ticks = 10],
	]
	while _script_step < steps.size() and _t >= steps[_script_step][0]:
		steps[_script_step][1].call()
		_script_step += 1
	# About 10 hits a second at 30 frames a second
	if _auto_fire > 0.0 and Engine.get_process_frames() % 3 == 0:
		_hit(_a, FloatingText.Style.DAMAGE, randi_range(1, 6))
