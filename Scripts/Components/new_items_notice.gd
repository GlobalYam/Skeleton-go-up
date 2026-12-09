class_name NewItemsNotice
extends Node

## Says "New Items available!" over its parent (a shop such as the weapon rack or the ring box)
## each time the player can afford an item there they could not before: when the hub loads, and
## when their cash changes. The parent tells what is affordable with affordable_item_ids(), which
## returns the ids (any strings) of the items the player can buy right now. See docs/dialogue.md

@export var text := "New Items available!"
## Metres above the parent's origin, on top of the speech height (the bark style's world_offset)
@export var height := 0.0
## Seconds the text stays at least
@export var show_time := 10.0

var _point: Node3D
var _known := {}
var _player: Player

func _ready() -> void:
	_point = Node3D.new()
	_point.name = "NoticePoint"
	_point.position = Vector3.UP * height
	get_parent().add_child.call_deferred(_point)
	_start.call_deferred()

func _start() -> void:
	_player = get_tree().get_first_node_in_group("player") as Player
	if _player == null:
		return
	if not _player.is_node_ready():
		await _player.ready
	# A method, not a lambda: the player outlives the hub, and a method's connection ends with
	# this node, a lambda's would be called on it after it is freed
	_player.cash_changed.connect(_on_cash_changed)
	# After the hub has settled, so the text is not lost in the arrival
	get_tree().create_timer(1.5).timeout.connect(check)

func _on_cash_changed(_amount: int) -> void:
	check()

## Says the notice if something has become affordable since the last check
func check() -> void:
	if _player == null or not is_instance_valid(_point) or not _point.is_inside_tree():
		return
	var parent := get_parent()
	if parent == null or not parent.has_method("affordable_item_ids"):
		return
	var now := {}
	var is_new := false
	for id: String in parent.affordable_item_ids(_player):
		now[id] = true
		if not _known.has(id):
			is_new = true
	_known = now
	if is_new:
		FloatingTexts.say(text, _point, show_time)
