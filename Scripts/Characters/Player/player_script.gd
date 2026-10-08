class_name Player
extends CharacterBody3D

@onready var skeleton: Node3D = $skeleton
@onready var inventory_manager: InventoryManager = $InventoryManager

var target_pos

@export_category("Player Stats")
#NOTE: This could be used as a class system if we have time at the end, 
#each class would have different base stats by creating new PlayerStat Resources
@export var player_stats: PlayerStats
# The weapon/attack used by the player
@export var player_weapon: Weapon
## Height above the player's origin that the mouse is aimed from. Mid-body, so pointing at
## an enemy's feet or head is off by the same small amount
@export var aim_height := 1.0

func _ready() -> void:
	inventory_manager.stats_changed.connect(_on_inventory_changed)
	SaveManager.load_game(1)
	_on_inventory_changed()
	player_stats.current_health += player_stats.total_max_health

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
	if event.is_action_pressed("interact"):
		%PlayerInteractComponent.interact()
		if DebugUI.visible:
			player_stats.base_max_health += 1
			DebugUI.print(str(player_stats.total_max_health))
	if Input.is_action_just_pressed("reset"):
		get_tree().reload_current_scene()

# Called by the states that are allowed to attack (idle, move)
func attack():
	DebugUI.print("Attack")
	player_weapon.attack(get_aim_direction())

## World-space direction from the player toward screen_pos, by default the mouse cursor.
## Uses the screen offset from the player, corrected for the camera's tilt.
## Only correct for an orthogonal camera that looks down at an angle (not straight down)
func get_aim_direction(screen_pos := get_viewport().get_mouse_position()) -> Vector3:
	# The skeleton model's front is +Z, used when there is nothing to aim at
	var model_front := skeleton.global_basis.z
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return model_front
	# Measured from the player
	var offset := screen_pos - camera.unproject_position(global_position + Vector3.UP * aim_height)
	if offset.is_zero_approx():
		return model_front
	var right := camera.global_basis.x
	var forward := -camera.global_basis.z
	forward.y = 0
	forward = forward.normalized()
	# The camera's tilt squashes the vertical screen axis by this factor (sin of its pitch)
	var tilt := camera.global_basis.z.y
	return (right * offset.x - forward * offset.y / tilt).normalized()

func _on_inventory_changed():
	inventory_manager.apply_equipment_bonuses(player_stats)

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
	target.inventory         = inventory_manager.export_inventory()

func load_from_save_data(source: PlayerStats) -> void:
	if source == null:
		print("Save not loaded. No source in load_from_save_data.")
		return
	player_stats = source.duplicate(true) as PlayerStats
	inventory_manager.restore_inventory(source.inventory)
	_on_inventory_changed()
