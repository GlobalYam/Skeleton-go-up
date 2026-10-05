class_name Door3D
extends Area3D

@onready var icon_sprite: Sprite3D = $Sprite3D
@export var is_hub_door: bool = false
var is_final_door: bool = false
@export var starting_room_data: RoomData
@onready var hub_room: RoomData



var target_room_data: RoomData
var is_active: bool = false

func _ready() -> void:
	if is_hub_door:
		setup_door(starting_room_data)
	if RunManager.current_depth == RunManager.max_depth:
		is_final_door = true
		
		

func setup_door(data: RoomData) -> void:
	target_room_data = data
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
	is_active = false
	print("Who is spawning these rooms: ", self)
	RunManager.current_depth += 1
	RunManager.request_room_change(target_room_data)
	DebugUI.print(str(RunManager.current_depth) + ":Depth Body to body ")
	queue_free()


func _on_timer_timeout() -> void:
	is_active = true
