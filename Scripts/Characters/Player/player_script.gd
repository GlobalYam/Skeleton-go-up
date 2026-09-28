class_name Player
extends CharacterBody3D
@onready var skeleton: Node3D = $skeleton

@export var speed: float = 15

var pause_menu: PauseMenu
var target_pos

func _ready() -> void:
	pause_menu = get_tree().get_first_node_in_group("pause_menu")

func get_input():
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var direction := (transform.basis * Vector3(input_dir.x + input_dir.y, 0, input_dir.y - input_dir.x)).normalized()
	var look_dir = velocity
	look_dir.y = 0
	if look_dir.length() >= 0.01:
		target_pos = global_position - look_dir
		skeleton.look_at(target_pos, Vector3.UP)
	if direction:
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0, speed)
		velocity.z = move_toward(velocity.z, 0, speed)

func _physics_process(delta):
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()

func _unhandled_input(event: InputEvent) -> void:
	if Input.is_action_just_pressed("interact"):
		%PlayerInteractComponent.interact()
	if Input.is_action_just_pressed("pause"):
		if pause_menu != null: 
			pause_menu.pause()
