class_name Player
extends CharacterBody3D
@onready var skeleton: Node3D = $skeleton

var inventory: Array[EquipmentData] = []
var pause_menu: PauseMenu
var target_pos
@export_category("Player Stats")
#NOTE: This could be used as a class system if we have time at the end, 
#each class would have different base stats by creating new PlayerStat Resources
@export var player_stats: PlayerStats

func _ready() -> void:
	pause_menu = get_tree().get_first_node_in_group("pause_menu")
	SaveManager.load_game(1)

func get_input():
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var direction := (transform.basis * Vector3(input_dir.x + input_dir.y, 0, input_dir.y - input_dir.x)).normalized()
	var look_dir = velocity
	look_dir.y = 0
	if look_dir.length() >= 0.01:
		target_pos = global_position - look_dir
		skeleton.look_at(target_pos, Vector3.UP)
	if direction:
		velocity.x = direction.x * player_stats.total_move_speed
		velocity.z = direction.z * player_stats.total_move_speed
	else:
		velocity.x = move_toward(velocity.x, 0, player_stats.total_move_speed)
		velocity.z = move_toward(velocity.z, 0, player_stats.total_move_speed)

func _physics_process(delta):
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()

func _unhandled_input(event: InputEvent) -> void:
	if Input.is_action_just_pressed("interact"):
		%PlayerInteractComponent.interact()
		if DebugUI.visible:
			player_stats.base_max_health += 5
			DebugUI.print(str(player_stats.base_max_health))
	if Input.is_action_just_pressed("pause"):
		if pause_menu != null: 
			pause_menu.pause()
	if Input.is_action_just_pressed("reset"):
		get_tree().reload_current_scene()

#func populate_save_data(stats: PlayerStats) -> void:
	#stats = player_stats

func load_from_save_data(stats: PlayerStats) -> void:
	player_stats = stats
