extends CanvasLayer

## Autoload "FloatingTexts": pools, stacks and places all floating text (FloatingText) on one canvas
## layer above the 3D world and below the HUD. Text keeps going when the node it came from is freed.
## See docs/effects.md

## Most texts on screen at once; past it the oldest one is reused
const MAX_ACTIVE := 64
## Hits on the same target within this many milliseconds of the last one get the next stacking slot
const STACK_WINDOW_MS := 400
## Canvas units per stacking slot: sideways cycle and climb
const STACK_STEP := Vector2(14, -14)

## The style of each FloatingText.Style
const STYLES := {
	FloatingText.Style.DAMAGE: preload("res://Resources/FloatingText/damage.tres"),
	FloatingText.Style.CRIT: preload("res://Resources/FloatingText/crit.tres"),
	FloatingText.Style.HURT: preload("res://Resources/FloatingText/hurt.tres"),
	FloatingText.Style.HEAL: preload("res://Resources/FloatingText/heal.tres"),
	FloatingText.Style.BARK: preload("res://Resources/FloatingText/bark.tres"),
}

## A typical hit that isn't a crit: numbers this size show at the style's size, bigger hits bigger
@export var reference_damage := 3.0

## Speed of all floating text, for looking at the pop slowly (the sandbox's slow motion). Keep at 1
var time_mult := 1.0

var _pool: Array[FloatingText] = []
var _active: Array[FloatingText] = []
# Target instance id -> {"n": slot, "ms": time of the last hit}
var _recent := {}
# "target id:style" -> the number that more of the same adds to
var _merge := {}
# Speaker instance id -> their bark on screen
var _barks := {}

func _ready() -> void:
	# Above the 3D world, below the HUD (layer 0) and every menu
	layer = -1
	# Stops with the game when it is paused
	process_mode = Node.PROCESS_MODE_PAUSABLE

## Shows text at a character (from its visual centre) or any other node (from its origin)
func spawn_text(text: String, at: Node3D, style := FloatingText.Style.DAMAGE) -> FloatingText:
	if at == null or not at.is_inside_tree():
		return null
	var n := _take()
	n.setup(text, STYLES[style], _anchor_of(at))
	n.stack_offset = _stack_slot(at)
	return n

## Shows a number at a character (from its visual centre) or any other node: bigger for bigger
## amounts, and added to the last one if the style merges (heal ticks) and it is still recent
func spawn_number(value: int, at: Node3D, style := FloatingText.Style.DAMAGE) -> FloatingText:
	if at == null or not at.is_inside_tree():
		return null
	var s: FloatingTextStyle = STYLES[style]
	var key := "%d:%d" % [at.get_instance_id(), style]
	if s.merge_window > 0.0 and _merge.has(key):
		var m: FloatingText = _merge[key]
		if _active.has(m) and m.merge_key == key and m.age < s.merge_window:
			m.amount += value
			m.bump(str(m.amount))
			return m
	var size_mult := clampf(1.0 + s.magnitude_gain * log(maxf(value, 1) / reference_damage) / log(10.0), 0.85, 1.6)
	var n := _take()
	n.setup(str(value), s, _anchor_of(at), null, size_mult)
	n.amount = value
	n.stack_offset = _stack_slot(at)
	if s.merge_window > 0.0:
		n.merge_key = key
		_merge[key] = n
	return n

## A short line said by a character: over their head (the bark style's world_offset), following
## them, letters hopping in one by one. A new line replaces the speaker's last one. If the speaker
## is freed, the line stays where they were and fades. min_time: seconds it stays at least (0: as
## long as the text needs to be read)
func say(text: String, speaker: Node3D, min_time := 0.0) -> FloatingText:
	if speaker == null or not speaker.is_inside_tree():
		return null
	var id := speaker.get_instance_id()
	if _barks.has(id):
		_release(_barks[id])
	var s: FloatingTextStyle = STYLES[FloatingText.Style.BARK]
	var life := maxf(clampf(1.0 + 0.055 * text.length(), 1.4, 4.0), min_time)
	var n := _take()
	n.setup(text, s, speaker.global_position + s.world_offset, speaker, 1.0, life)
	n.merge_key = "bark:%d" % id
	_barks[id] = n
	return n

func _anchor_of(at: Node3D) -> Vector3:
	if at is Character:
		return (at as Character).get_visual_center()
	return at.global_position

# Quick hits on one target spread sideways and climb, instead of landing on each other
func _stack_slot(at: Node3D) -> Vector2:
	var id := at.get_instance_id()
	var now := Time.get_ticks_msec()
	var n := 0
	if _recent.has(id) and now - int(_recent[id].ms) < STACK_WINDOW_MS:
		n = int(_recent[id].n) + 1
	_recent[id] = {"n": n, "ms": now}
	# Forget targets that stopped being hit, so the list doesn't keep every target ever hit
	if _recent.size() > MAX_ACTIVE:
		for old: int in _recent.keys():
			if now - int(_recent[old].ms) >= STACK_WINDOW_MS:
				_recent.erase(old)
	return Vector2(((n % 3) - 1) * STACK_STEP.x, (n % 6) * STACK_STEP.y)

func _take() -> FloatingText:
	if _active.size() >= MAX_ACTIVE:
		_release(_active[0])
	var n: FloatingText = _pool.pop_back() if not _pool.is_empty() else _new_node()
	_active.append(n)
	# The newest draws on top of others with the same z
	move_child(n, -1)
	return n

func _new_node() -> FloatingText:
	var n := FloatingText.new()
	n.finished.connect(_release)
	add_child(n)
	return n

func _release(n: FloatingText) -> void:
	if not _active.has(n):
		return
	_active.erase(n)
	n.visible = false
	n.set_process(false)
	if _merge.get(n.merge_key) == n:
		_merge.erase(n.merge_key)
	if n.merge_key.begins_with("bark:"):
		_barks.erase(int(n.merge_key.trim_prefix("bark:")))
	n.merge_key = ""
	_pool.append(n)
