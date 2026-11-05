@tool
class_name DoorPortal
extends Area3D

## A doorway out of a room: a flat plane, placed by hand in the room scene under Doors.
## The plane is visible in the editor so it can be placed and sized, and hidden in game unless the
## debug menu is open. It does nothing until the room is cleared and BaseRoom calls setup_door()
## with the room it leads to. Banners placed as its children show that room's type (see RoomBanner).
## The origin is the bottom middle of the plane, which faces the door's Z axis.

## Width and height of the doorway in meters. Use this rather than scaling the door, because
## scaling would also stretch the banners under it
@export var size := Vector2(4, 4):
	set(value):
		size = value
		_apply_size()
## How far the trigger reaches in front of and behind the plane, in meters
@export var depth := 1.0:
	set(value):
		depth = value
		_apply_size()

## The hub's door: starts a run instead of leading to a room, and is active from the start
@export var is_hub_door: bool = false
@export var door_bars: DoorBars
@export var door_visible: bool = true
@export var door_asset: Node3D

var target_room_data: RoomData
var is_active: bool = false
var is_floor_exit: bool = false

func _ready() -> void:
	_apply_size()
	if Engine.is_editor_hint():
		return
	_show_plane()
	DebugUI.visibility_changed.connect(_show_plane)
	if is_hub_door:
		is_active = true
		door_bars.visible = false
	if not door_visible:
		door_asset.visible = false

## Sizes the plane and the trigger. Scales the child nodes, so the door's own scale stays 1
func _apply_size() -> void:
	var plane := get_node_or_null("Plane") as MeshInstance3D
	var shape := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if plane == null or shape == null:
		return
	var center := Vector3(0, size.y / 2.0, 0)
	plane.transform = Transform3D(Basis.from_scale(Vector3(size.x, size.y, 1)), center)
	shape.transform = Transform3D(Basis.from_scale(Vector3(size.x, size.y, depth)), center)

func _show_plane() -> void:
	$Plane.visible = DebugUI.visible

## Called by BaseRoom when the room is cleared. From then on, walking into the door
## goes to the given room
func setup_door(data: RoomData, floor_exit: bool = false) -> void:
	target_room_data = data
	is_floor_exit = floor_exit
	is_active = true
	
	if door_bars:
		if door_bars.has_method("door_opened"):
			door_bars.door_opened()
		else:
			door_bars.visible = false

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		enter()

## Goes to the room behind the door (from the hub: starts a run). Does nothing while inactive
func enter() -> void:
	if not is_active:
		return
	if is_hub_door:
		RunManager.start_new_run()
		return
	if target_room_data == null:
		push_error("DoorPortal: no target room.")
		return

	is_active = false

	if is_floor_exit:
		RunManager.increase_floor()
	else:
		RunManager.current_depth += 1

	RunManager.request_room_change(target_room_data)
