class_name Player
extends CharacterBody3D

signal cash_changed(amount: int)

@onready var player_model: Node3D = %PlayerModel

@export var pickup_scene: PackedScene
@export var camera_3d: Camera3D

@export_category("Player Stats")
#NOTE: This could be used as a class system if we have time at the end, 
#each class would have different base stats by creating new PlayerStat Resources
@export var stats: PlayerStats
# The weapon/attack used by the player
@export var player_weapon: Weapon
## Height above the player's origin that the mouse is aimed from. Mid-body, so pointing at
## an enemy's feet or head is off by the same small amount
## TODO: aim arrow
@export var aim_height := 1.0

@onready var skeleton: Node3D = %PlayerModel
@onready var inventory_manager: InventoryManager = $InventoryManager
@onready var strategy_component: StrategyComponent = $StrategyComponent

var target_pos
var cash: int = 0

var can_attack: bool = true

func _ready() -> void:
	inventory_manager.stats_changed.connect(_on_inventory_changed)
	SaveManager.load_game(1)
	_on_inventory_changed()
	# The stats resource survives a scene reload, so health is set, not added to
	stats.current_health = stats.total_max_health

## The movement input as a world-space direction, zero when nothing is pressed
func get_input() -> Vector3:
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	return (transform.basis * Vector3(input_dir.x + input_dir.y, 0, input_dir.y - input_dir.x)).normalized()

## Walks the player in the input direction. Called by the move state, and by the dash state as it ends
func move() -> void:
	var direction := get_input()
	var look_dir = velocity
	look_dir.y = 0
	if look_dir.length() >= 0.01:
		# Look from the skeleton's own height so the model turns without tilting
		target_pos = skeleton.global_position - look_dir
		skeleton.look_at(target_pos, Vector3.UP)
	if direction:
		velocity.x = direction.x * stats.total_move_speed
		velocity.z = direction.z * stats.total_move_speed
	else:
		velocity.x = move_toward(velocity.x, 0, stats.total_move_speed)
		velocity.z = move_toward(velocity.z, 0, stats.total_move_speed)

## Moves the player in a fixed direction at the given speed, ignoring input. Called by the dash state
func dash(direction: Vector3, speed: float) -> void:
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed

func _physics_process(delta):
	can_attack = player_weapon.can_attack
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		%PlayerInteractComponent.interact()
	if event.is_action_pressed("reset"):
		kill()

## Takes all of the player's remaining health, so they die the normal way
func kill() -> void:
	if stats.current_health > 0:
		$HealthComponent.take_damage(stats.current_health)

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

func add_cash(amount: int) -> void:
	cash += amount
	cash_changed.emit(cash)

#Inventory funtions
func drop_item(item: InventoryItem) -> void:
	var slot = _slot_containing(item)
	if slot != EquipmentSlot.Type.NONE:
		inventory_manager.unequip_slot(slot)
	
	if not inventory_manager.remove_item(item):
		return
	
	var pickup := pickup_scene.instantiate() as ItemPickup
	pickup.item_data = item.data
	get_tree().current_scene.add_child(pickup)
	pickup.global_position = global_position + Vector3.FORWARD * 1.5

func _slot_containing(item: InventoryItem) -> EquipmentSlot.Type:
	for slot in inventory_manager.equipment:
		if inventory_manager.equipment[slot] == item:
			return slot
	return EquipmentSlot.Type.NONE

## Keeps the strategy component in step with what is worn: an item taken off loses its strategies,
## a newly worn item adds its own after everything already held, so strategies follow equip order.
## The stats are rebuilt once at the end, so a swap never clamps health to an in-between max
func _on_inventory_changed() -> void:
	var worn := inventory_manager.get_equipped_items()
	for source in strategy_component.get_sources(StrategyComponent.Group.RUN):
		if not source in worn:
			strategy_component.remove_source(source)
	for item in worn:
		if not strategy_component.has_source(item):
			strategy_component.add_source(item, item.data.strategies, StrategyComponent.Group.RUN)
	_rebuild_stats()

## Rebuilds the stats from base with every held stat strategy. Losing max health never leaves
## more health than the new max
func _rebuild_stats() -> void:
	strategy_component.rebuild_stats(stats)
	stats.current_health = minf(stats.current_health, stats.total_max_health)

#Save and load functions
func populate_save_data(target: PlayerStats) -> void:
	if stats == null or target == null or target == stats:
		print("No save written, something is missing")
		return

	#NOTE: If adding new stats to the player_stats.gd, they need to be added here aswell
	target.base_max_health   = stats.base_max_health
	target.base_move_speed   = stats.base_move_speed
	target.base_attack       = stats.base_attack
	target.base_attack_speed = stats.base_attack_speed
	target.base_attack_size  = stats.base_attack_size
	target.base_defence      = stats.base_defence
	target.base_crit_chance  = stats.base_crit_chance
	target.base_crit_multi   = stats.base_crit_multi
	target.base_iframes      = stats.base_iframes
	target.base_life_steal   = stats.base_life_steal
	target.equipped_ids      = inventory_manager.export_equipped_ids()
	target.storage_ids      = inventory_manager.export_storage_ids()

func load_from_save_data(source: PlayerStats) -> void:
	if source == null:
		print("Save not loaded. No source in load_from_save_data.")
		return
	stats = source.duplicate() as PlayerStats
	inventory_manager.restore_from_ids(source.equipped_ids, source.storage_ids)
	_on_inventory_changed()
