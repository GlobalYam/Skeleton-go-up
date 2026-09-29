class_name Player
extends CharacterBody3D
@onready var skeleton: Node3D = $skeleton

@export var health: float = 10.0
@export var max_health: float = 10.0
@export var stamina: float = 100.0
@export var max_stamina: float = 100.0
@export var move_speed: float = 10.0
@export var attack: float = 1.0
@export var attack_speed: float = 10.0
@export var defence: float = 1.0
@export var crit_chance: float = 10.0
@export var crit_multi: float = 1.5
var inventory: Array[EquipmentData] = []
var pause_menu: PauseMenu
var target_pos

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
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
	else:
		velocity.x = move_toward(velocity.x, 0, move_speed)
		velocity.z = move_toward(velocity.z, 0, move_speed)

func _physics_process(delta):
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()

func _unhandled_input(event: InputEvent) -> void:
	if Input.is_action_just_pressed("interact"):
		%PlayerInteractComponent.interact()
		max_health += 3
		DebugUI.print(str(max_health))
	if Input.is_action_just_pressed("pause"):
		if pause_menu != null: 
			pause_menu.pause()
	if Input.is_action_just_pressed("reset"):
		get_tree().reload_current_scene()
func populate_save_data(data: PlayerStats) -> void:
	data.base_max_health = max_health
	data.base_move_speed = move_speed
	data.base_attack_speed = attack_speed
	data.base_attack = attack
	data.base_defence = defence
	data.base_crit_chance = crit_chance
	data.base_crit_multi = crit_multi
	data.inventory = inventory.duplicate()

func load_from_save_data(data: PlayerStats) -> void:
	max_health = data.base_max_health
	move_speed = data.base_move_speed
	attack_speed = data.base_attack_speed
	attack = data.base_attack
	defence = data.base_defence
	crit_chance = data.base_crit_chance
	crit_multi = data.base_crit_multi
	inventory = data.inventory.duplicate()
