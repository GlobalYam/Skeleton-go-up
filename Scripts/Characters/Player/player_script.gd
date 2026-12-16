class_name Player
extends Character

signal cash_changed(amount: int)

@onready var player_model: Node3D = %PlayerModel
@onready var equipment_visuals: EquipmentVisuals = player_model.find_child("EquipmentVisuals", true, false) as EquipmentVisuals
@onready var skeleton: Node3D = %PlayerModel
@onready var inventory_manager: InventoryManager = $InventoryManager
@onready var animation: PlayerAnimation = $PlayerAnimation

@export var pickup_scene: PackedScene
@export var camera_3d: Camera3D

#NOTE: This could be used as a class system if we have time at the end,
#each class would have different base stats by giving the StatsComponent a different PlayerStats
# The weapon/attack used by the player
@export var player_weapon: Weapon
## Height above the player's origin that aiming is measured from. Mid-body, so pointing at
## an enemy's feet or head is off by the same small amount
## TODO: aim arrow
@export var aim_height := 1.0
## How far the right stick has to move before it counts as an aim input
@export var aim_stick_deadzone := 0.25

@onready var rings: RingComponent = RingComponent.find_on(self)

var can_attack: bool = true
# The controller's current aim/facing direction. The right stick changes it; while
# neutral it follows movement and otherwise keeps the last facing.
var _controller_aim := Vector3.ZERO
# How hard the right stick is pushed, 0 when it is neutral. The HUD uses this to
# pull the crosshair back onto the player.
var _controller_aim_strength := 0.0

#dash_cooldown temporarily here. Should be moved to stats
var dash_cooldown: float = 0.0

func _ready() -> void:
	inventory_manager.stats_changed.connect(_on_inventory_changed)
	SaveManager.load_game(1)
	_on_inventory_changed()
	# Every new player starts at full health, after the save has set its max
	health.fill()

## The movement input as a world-space direction, zero when nothing is pressed
func get_input() -> Vector3:
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	return _screen_axes_to_world(input_dir)

## Turns the screen-space input axes into the game's fixed isometric world axes.
## x is screen-right and y is screen-down, matching Input.get_vector()
func _screen_axes_to_world(input_dir: Vector2) -> Vector3:
	return (transform.basis * Vector3(input_dir.x + input_dir.y, 0, input_dir.y - input_dir.x)).normalized()

## Turns the model to face the cursor, or the controller's right stick. Called every frame by the
## idle and move states, so the player always looks where it aims, whichever way it walks
func face_aim() -> void:
	face_direction(get_aim_direction())

## Turns the model to face a world-space direction. The dash state faces the way it dashes
func face_direction(direction: Vector3) -> void:
	if direction.is_zero_approx():
		return
	# Keep the controller's last aim in step with the model, including after a dash
	_controller_aim = direction
	# The model's front is +Z, and look_at points -Z at the target, so it looks away from it.
	# Looking from the model's own height keeps it from tilting
	skeleton.look_at(skeleton.global_position - direction, Vector3.UP)

## Walks the player in the input direction. Called by the move state, and by the dash state as it ends.
## Does not turn the model: that is face_aim()
func move() -> void:
	var direction := get_input()
	if direction:
		velocity.x = direction.x * stats.total.move_speed
		velocity.z = direction.z * stats.total.move_speed
	else:
		velocity.x = move_toward(velocity.x, 0, stats.total.move_speed)
		velocity.z = move_toward(velocity.z, 0, stats.total.move_speed)

## Moves the player in a fixed direction at the given speed, ignoring input. Called by the dash state
## every physics frame of a dash (the swoosh plays once, in PlayerDash.enter())
func dash(direction: Vector3, speed: float) -> void:
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed

func _process(delta: float) -> void:
	if dash_cooldown > 0:
		dash_cooldown -= delta

func _physics_process(delta):
	can_attack = player_weapon.can_attack
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()

## When PlayerIntro ends and the player has control. first_start: the hub was entered from the
## main menu, not after a run (the shopkeepers' intro lines)
signal intro_finished(first_start: bool)

## True while PlayerIntro plays: no interacting (the states already block moving and attacking)
var intro_playing := false
## Whether the intro playing (or last played) is the first start from the main menu
var intro_first_start := false

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and not intro_playing:
		%PlayerInteractComponent.interact()
	# R to die is a debug key: only while the debug menu is open
	if event.is_action_pressed("reset") and DebugUI.visible:
		kill()

## Takes all of the player's remaining health, so they die the normal way
func kill() -> void:
	health.kill()

# Called by the states that are allowed to attack (idle, move)
func attack():
	# Clicks during the weapon's cooldown do nothing, so the swing only plays for a real attack
	if not player_weapon.can_attack:
		return
	DebugUI.print("Attack")
	player_weapon.attack(get_aim_direction())
	animation.play_attack()
	if player_weapon.data.attack_sound != SoundEffect.SOUND_EFFECT_TYPE.UNASSIGNED_SOUND:
		AudioManager.play_audio_at_location(global_position, player_weapon.data.attack_sound,
				player_weapon.data.attack_sound_volume_db)

## The current aim direction: the mouse cursor for keyboard/mouse, or the right stick for a
## controller. A neutral right stick follows movement, then keeps the current facing.
func get_aim_direction() -> Vector3:
	if InputManager.using_controller:
		return _get_controller_aim_direction()
	return _get_mouse_aim_direction(get_viewport().get_mouse_position())

func _get_controller_aim_direction() -> Vector3:
	var stick := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
	_controller_aim_strength = clampf(stick.length(), 0.0, 1.0)
	if _controller_aim_strength >= aim_stick_deadzone:
		var direction := _screen_axes_to_world(stick)
		if not direction.is_zero_approx():
			_controller_aim = direction
	else:
		# Not aiming: default to the movement direction, and keep the last
		# facing only while standing still.
		var movement := get_input()
		if not movement.is_zero_approx():
			_controller_aim = movement
	if _controller_aim.is_zero_approx():
		var model_front := skeleton.global_basis.z
		model_front.y = 0.0
		_controller_aim = model_front.normalized()
	return _controller_aim

## 0 when the right stick is neutral, 1 at full tilt. Used by the HUD crosshair.
func get_aim_strength() -> float:
	return _controller_aim_strength if InputManager.using_controller else 0.0

## World-space direction from the player toward the mouse. Uses the screen offset from
## the player, corrected for the camera's tilt. Only correct for an orthogonal camera
## that looks down at an angle (not straight down)
func _get_mouse_aim_direction(screen_pos: Vector2) -> Vector3:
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
	var direction := (right * offset.x - forward * offset.y / tilt).normalized()
	_controller_aim = direction
	return direction

func _save_stats() -> PlayerStats:
	return stats.base as PlayerStats


func get_cash() -> int:
	var save_stats := _save_stats()
	return maxi(0, save_stats.cash) if save_stats != null else 0


func add_cash(amount: int) -> void:
	AudioManager.play_audio(SoundEffect.SOUND_EFFECT_TYPE.COIN)
	var save_stats := _save_stats()
	if save_stats == null:
		return
	save_stats.cash = maxi(0, save_stats.cash + amount)
	cash_changed.emit(get_cash())
	# Once per gain, however much it is: a coin, every coin collected at once, or a reward
	if amount > 0:
		fire_trigger(TriggerEffectStrategy.Trigger.ON_CASH)


## How many coins a kill drops: the reward times (1 + the cash_gain stat), rounded to whole coins.
## Rewards: 1 for most enemies and props, 2 for elites, 10 x floor for the boss (BaseRoom), so one
## point of gold gain (Ring of Greed) gives 2 from a bat and 4 from an elite. None for a reward of 0,
## so props that drop nothing stay at nothing
func get_kill_coins(reward: int) -> int:
	if reward <= 0:
		return 0
	return maxi(0, roundi(reward * (1.0 + stats.total.cash_gain)))


## Whether a weapon (by item id) is unlocked at the hub's weapon rack
func is_weapon_unlocked(id: String) -> bool:
	var save_stats := _save_stats()
	return save_stats != null and save_stats.unlocked_weapon_ids.has(id)

## Marks a weapon as unlocked for good. The rack spends the cash first
func unlock_weapon(id: String) -> void:
	var save_stats := _save_stats()
	if save_stats != null and not save_stats.unlocked_weapon_ids.has(id):
		save_stats.unlocked_weapon_ids.append(id)

## The item id of the weapon in the main hand, "" when unarmed
func get_held_weapon_id() -> String:
	var held := inventory_manager.get_equipped_item(EquipmentSlot.Type.HAND)
	return held.data.id if held != null and held.data is WeaponItemData else ""

## Holds a weapon from the rack: a fresh copy with no stat roll. The weapon held before is not
## moved to the backpack: unlocked weapons stay on the rack
func take_weapon(data: WeaponItemData) -> bool:
	inventory_manager.remove_equipped(EquipmentSlot.Type.HAND)
	return inventory_manager.equip_item(InventoryItem.new(data), EquipmentSlot.Type.HAND)

## Empties the main hand, back to the bare-handed attack. The weapon stays on the rack
func put_away_weapon() -> void:
	inventory_manager.remove_equipped(EquipmentSlot.Type.HAND)


func spend_cash(amount: int) -> bool:
	if amount < 0 or get_cash() < amount:
		return false
	var save_stats := _save_stats()
	if save_stats == null:
		return false
	save_stats.cash -= amount
	cash_changed.emit(get_cash())
	return true

#Inventory funtions
func acquire_item(item: InventoryItem) -> Dictionary:
	if inventory_manager == null:
		return {"ok": false, "reason": "No inventory."}

	var result := inventory_manager.acquire_item(item)
	if result.get("ok", false):
		var old_item := result.get("old_item") as InventoryItem
		if old_item != null:
			drop_item_instance(old_item)
	return result


func drop_item(item: InventoryItem) -> void:
	if item == null:
		return
	
	# A worn hat comes off on its own, wherever it is in the stack
	if inventory_manager.remove_hat(item):
		drop_item_instance(item)
		return

	var slot := _slot_containing(item)
	if slot != EquipmentSlot.Type.NONE:
		var removed := inventory_manager.remove_equipped(slot)
		if removed != null:
			drop_item_instance(removed)
		return
	
	if inventory_manager.remove_item(item):
		drop_item_instance(item)


func drop_item_instance(item: InventoryItem) -> void:
	if item == null or pickup_scene == null:
		return

	var pickup := pickup_scene.instantiate() as ItemPickup
	if pickup == null:
		return
	pickup.setup_from_inventory_item(item)

	GameManager.spawn_parent(self).add_child(pickup)
	pickup.global_position = global_position + Vector3.FORWARD * 1.5

func _slot_containing(item: InventoryItem) -> EquipmentSlot.Type:
	for slot in inventory_manager.equipment:
		if inventory_manager.equipment[slot] == item:
			return slot
	return EquipmentSlot.Type.NONE

## Keeps the strategy component in step with what is worn: an item taken off loses its strategies,
## a newly worn item adds its own after everything already held, so strategies follow equip order.
## The stats are rebuilt once at the end, so a swap never clamps health to an in-between max
## (HealthComponent clamps on every rebuild)
func _on_inventory_changed() -> void:
	var worn := inventory_manager.get_equipped_items()
	for source in stats.get_sources(StatsComponent.Group.RUN):
		if not source in worn:
			stats.remove_source(source)
	for item in worn:
		if not stats.has_source(item):
			stats.add_source(item, item.get_strategies(), StatsComponent.Group.RUN)
	stats.rebuild()
	# The main hand only ever holds a weapon item; an empty hand is the unarmed attack
	var held := inventory_manager.get_equipped_item(EquipmentSlot.Type.HAND)
	var held_data := (held.data as WeaponItemData) if held != null else null
	player_weapon.set_weapon(held_data.weapon if held_data != null else null)
	if equipment_visuals != null:
		equipment_visuals.refresh_from_inventory(inventory_manager)

#Save and load functions
func populate_save_data(target: PlayerStats) -> void:
	if stats == null or target == null or target == stats.base:
		print("No save written, something is missing")
		return

	# Every stat, so a new stat in CharacterStats is saved without changes here
	target.copy_from(stats.base)
	target.cash = get_cash()
	target.single_equipment_ids = inventory_manager.export_single_equipment_ids()
	target.item_rolls = inventory_manager.export_equipped_rolls()
	target.ring_levels = rings.levels.duplicate()
	target.equipped_rings = rings.slots.duplicate()
	target.unlocked_weapon_ids = _save_stats().unlocked_weapon_ids.duplicate()

func load_from_save_data(source: PlayerStats) -> void:
	if source == null:
		print("Save not loaded. No source in load_from_save_data.")
		return
	stats.base = source.duplicate(true) as PlayerStats
	cash_changed.emit(get_cash())
	inventory_manager.restore_from_save(source)
	rings.restore(source.ring_levels, source.equipped_rings)
	rings.apply()
	_on_inventory_changed()
	# A save from before the weapon rack: the weapon already held counts as unlocked
	var held_id := get_held_weapon_id()
	if held_id != "":
		unlock_weapon(held_id)
	for id in source.recovery_pickup_ids:
		var data := ItemRegistery.get_item(id)
		if data != null:
			drop_item_instance(InventoryItem.new(data))
	source.recovery_pickup_ids.clear()
