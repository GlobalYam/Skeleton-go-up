class_name ItemSpinView
extends SubViewportContainer

## A small 3D view that slowly turns an item's model, for UIs where the player picks one of a
## few items (the weapon rack). Uses the same light, centring and 3/4 camera as ItemRender.
## Set custom_minimum_size to size it

@export var spin_speed_degrees := 45.0

var _viewport: SubViewport
var _pivot: Node3D
var _camera: Camera3D

func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	add_child(_viewport)
	var stage := ItemRender.build_stage(_viewport)
	_pivot = stage[0]
	_camera = stage[1] as Camera3D

## Shows an item's model, or nothing when it has none
func show_item(data: ItemData) -> void:
	for child in _pivot.get_children():
		_pivot.remove_child(child)
		child.queue_free()
	if data == null or data.model == null:
		return
	ItemRender.frame(_camera, ItemRender.add_display_model(data.model, _pivot))

func _process(delta: float) -> void:
	if is_visible_in_tree():
		_pivot.rotate_y(deg_to_rad(spin_speed_degrees) * delta)
