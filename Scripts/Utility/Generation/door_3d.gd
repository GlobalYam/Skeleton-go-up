class_name Door3D
extends Area3D

@onready var icon_sprite: Sprite3D = $Sprite3D
@onready var hub_room: RoomData

@export var is_hub_door: bool = false
@export var starting_room_data: RoomData

var target_room_data: RoomData
var is_active: bool = false
var is_floor_exit: bool = false

func _ready() -> void:
	if is_hub_door:
		setup_door(starting_room_data)

func setup_door(data: RoomData, floor_exit: bool = false) -> void:
	target_room_data = data
	is_floor_exit = floor_exit
	
	if data and icon_sprite and data.reward_icon:
		icon_sprite.texture = data.reward_icon
		icon_sprite.visible = true
	elif icon_sprite:
		icon_sprite.visible = false

func _on_body_entered(body: Node3D) -> void:
	if not is_active or not body.is_in_group("player"):
		return
	if is_hub_door:
		RunManager.start_new_run()
		return
	if target_room_data == null:
		push_error("Door3D: no target room.")
	
	is_active = false
	
	if is_floor_exit:
		RunManager.increase_floor()
	else:
		RunManager.current_depth += 1
	
	RunManager.request_room_change(target_room_data)
	queue_free()

func _on_timer_timeout() -> void:
	is_active = true
