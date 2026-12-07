class_name DoorPortal
extends Area3D

## A doorway out of a room, placed by hand in the room scene under Doors. Scale the DoorPortal node
## to resize the door: DoorAsset, DoorBars, the trigger (CollisionShape3D) and the debug Plane are
## children and scale with it. The trigger and Plane are sized in door_portal.tscn to the door
## asset's opening; refit them there if the asset's opening changes. The plane is hidden in game
## unless the debug menu is open. The door does nothing until the room is cleared and BaseRoom calls
## setup_door() with the room it leads to. Banners under it show that room's type (see RoomBanner).
## Until then Blocker, a wall (layer World) the size of the trigger, keeps the player and enemies out
## of the doorway; it goes away when the door opens, as the planks drop.

## The hub's door: starts a run instead of leading to a room, and is active from the start
@export var is_hub_door: bool = false
@export var door_bars: DoorBars
@export var door_visible: bool = true
@export var door_asset: Node3D
## The locked door's wall shape, switched off when the door opens
@export var blocker: CollisionShape3D

var target_room_data: RoomData
var is_active: bool = false
var is_floor_exit: bool = false

func _ready() -> void:
	_show_plane()
	DebugUI.visibility_changed.connect(_show_plane)
	if is_hub_door:
		is_active = true
		door_bars.visible = false
		_unblock()
	if not door_visible:
		door_asset.visible = false

func _show_plane() -> void:
	$Plane.visible = DebugUI.visible

## Called by BaseRoom when the room is cleared. From then on, walking into the door
## goes to the given room
func setup_door(data: RoomData, floor_exit: bool = false) -> void:
	target_room_data = data
	is_floor_exit = floor_exit
	is_active = true
	_unblock()
	
	if door_bars:
		if door_bars.has_method("door_opened"):
			door_bars.door_opened()
		else:
			door_bars.visible = false

## Deferred: rooms clear from an enemy's death, inside a physics callback, where shapes can't change
func _unblock() -> void:
	if blocker:
		blocker.set_deferred("disabled", true)

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		enter(body)

## Goes to the room behind the door (from the hub: starts a run). Does nothing while inactive
func enter(body: Player) -> void:
	if not is_active:
		return
	if is_hub_door:
		body.health.fill()
		RunManager.start_new_run()
		return
	if target_room_data == null:
		push_error("DoorPortal: no target room.")
		return

	is_active = false

	RunManager.advance_depth(target_room_data, is_floor_exit)

	RunManager.request_room_change(target_room_data)
