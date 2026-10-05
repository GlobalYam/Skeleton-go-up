class_name Player
extends CharacterBody3D

@onready var skeleton: Node3D = $skeleton
@onready var inventory: InventoryManager = $InventoryManager

#var inventory: Array[EquipmentData] = []
var pause_menu: PauseMenu
var target_pos

@export_category("Player Stats")
#NOTE: This could be used as a class system if we have time at the end, 
#each class would have different base stats by creating new PlayerStat Resources
@export var player_stats: PlayerStats
# The weapon/attack used by the player
@export var player_weapon: Weapon

func _ready() -> void:
	pause_menu = get_tree().get_first_node_in_group("pause_menu")
	inventory.stats_changed.connect(_on_inventory_changed)
	SaveManager.load_game(1)
	_on_inventory_changed()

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

@warning_ignore("unused_parameter")
func _unhandled_input(event: InputEvent) -> void:
	if Input.is_action_just_pressed("interact"):
		%PlayerInteractComponent.interact()
		if DebugUI.visible:
			player_stats.base_max_health += 5
			DebugUI.print(str(player_stats.total_max_health))
	if Input.is_action_just_pressed("pause"):
		if pause_menu != null:
			pause_menu.pause()
	if Input.is_action_just_pressed("reset"):
		get_tree().reload_current_scene()

# Called by the states that are allowed to attack (idle, move)
func attack():
	DebugUI.print("Attack")
	player_weapon.attack()

func _on_inventory_changed():
	inventory.apply_equipment_bonuses(player_stats)

func populate_save_data(target: PlayerStats) -> void:
	if player_stats == null or target == null or target == player_stats:
		print("No save written, something is missing")
		return

	#NOTE: If adding new stats to the player_stats.gd, they need to be added here aswell
	target.base_max_health   = player_stats.base_max_health
	target.base_move_speed   = player_stats.base_move_speed
	target.base_attack       = player_stats.base_attack
	target.base_attack_speed = player_stats.base_attack_speed
	target.base_attack_size  = player_stats.base_attack_size
	target.base_defence      = player_stats.base_defence
	target.base_crit_chance  = player_stats.base_crit_chance
	target.base_crit_multi   = player_stats.base_crit_multi
	target.base_iframes      = player_stats.base_iframes
	target.base_life_steal   = player_stats.base_life_steal
	target.inventory         = player_stats.inventory.duplicate(true)

func load_from_save_data(source: PlayerStats) -> void:
	if source == null:
		print("Save not loaded. No source in load_from_save_data.")
		return
	player_stats = source.duplicate(true) as PlayerStats
	_on_inventory_changed()
