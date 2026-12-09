class_name PlayerInteractComponent
extends Area3D

@onready var game_ui: GameUI = $"../GameUI"

var _targets: Array[InteractComponent] = []
var _current: InteractComponent


func _ready() -> void:
	if game_ui != null \
			and not game_ui.modal_closed.is_connected(_refresh_target):
		game_ui.modal_closed.connect(_refresh_target)
	_refresh_target()


func _process(_delta: float) -> void:
	_refresh_target()


func _on_area_entered(area: Area3D) -> void:
	var target := area as InteractComponent
	if target == null:
		return
	if not _targets.has(target):
		_targets.append(target)
	_refresh_target()


func _on_area_exited(area: Area3D) -> void:
	var target := area as InteractComponent
	if target == null:
		return
	_targets.erase(target)
	if target == _current:
		_set_current(null)
	_refresh_target()


func interact() -> void:
	if game_ui != null and game_ui.is_modal_open():
		return
	if _current == null:
		return

	var target := _current
	# Not _set_current(null): pressing is not walking away, so the target keeps its state
	_current = null
	game_ui.hide_interaction_prompt()
	target.interact()
	call_deferred("_refresh_target")


func _refresh_target() -> void:
	if game_ui == null:
		return

	if game_ui.is_modal_open():
		_set_current(null)
		return

	var best: InteractComponent
	var best_priority := -999999
	var best_distance := INF

	for target in _targets:
		if not is_instance_valid(target) or target.is_queued_for_deletion():
			continue

		var prompt := target.get_interaction_prompt()
		if prompt.is_empty():
			continue

		var distance := global_position.distance_squared_to(target.global_position)
		var priority := target.get_interaction_priority()
		if priority > best_priority \
				or (priority == best_priority and distance < best_distance):
			best = target
			best_priority = priority
			best_distance = distance

	if best == _current:
		return
	_set_current(best)


func _set_current(target: InteractComponent) -> void:
	# The one left behind may fold back up (a dropped item goes back to its small prompt)
	if _current != null and _current != target and is_instance_valid(_current):
		var left := _current.get_parent()
		if left != null and left.has_method("on_interaction_lost"):
			left.on_interaction_lost()
	_current = target
	if target == null:
		game_ui.hide_interaction_prompt()
		return

	game_ui.show_interaction_prompt(
		target.get_interaction_prompt(),
		target.get_interaction_data()
	)
