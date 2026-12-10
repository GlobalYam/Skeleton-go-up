extends State
class_name PlayerDash

## Physics layer 3, where enemies are. Shape queries do not depend on the player's collision mask,
## which is off toward enemies during the dash
const ENEMY_LAYER := 1 << 2

@onready var skeleton: Node3D = %PlayerModel

## The dash speed is the player's move speed times this
@export var dash_multiplier: float = 3
## Metres every dash covers, whatever the move speed
@export var dash_distance: float = 6
## Seconds from the start of a dash until the next one, at base move speed.
## A higher move speed shortens it, a lower one lengthens it
@export var dash_cooldown: float = 0.5

## How far the dash has gone by its own count, not measured, so dashing into a wall still ends it
var dash_traveled: float
## Distance for this dash, after any DashLengthStrategy on the player
var dash_length: float
## Damage this dash deals to enemies, after any DashDamageStrategy. 0 turns it off
var dash_damage: float = 0.0
var dash_direction: Vector3
var dash_speed: float
var player: Player
## Radians a second the model spins this dash, 0 without a SpinDashStrategy (the dash animation plays)
var spin_speed: float = 0.0

# Enemies already hit by this dash, so one dash damages each enemy once
var _damaged_enemies: Dictionary = {}

## Attacks and enemies do not touch the player while dashing: collision layer 2 and mask 3 are off.
## A longer dash therefore keeps the player invulnerable for longer too
func enter():
	player = get_parent().character
	dash_traveled = 0
	dash_length = _get_dash_length()
	dash_damage = _get_dash_damage()
	_damaged_enemies.clear()
	# Never 0 or less, which would make the dash endless
	var move_speed := maxf(player.stats.total.move_speed, 1.0)
	dash_speed = move_speed * dash_multiplier
	var speed_up_ratio := move_speed / player.stats.base.move_speed
	player.dash_cooldown = _get_dash_cooldown(dash_cooldown / speed_up_ratio)
	
	# The direction and speed are locked for the whole dash
	dash_direction = player.get_input()
	if dash_direction.is_zero_approx():
		# The skeleton model's front is +Z
		dash_direction = Vector3(skeleton.global_basis.z.x, 0, skeleton.global_basis.z.z).normalized()
	player.face_direction(dash_direction)
	# Once per dash: it used to play on every physics frame of it (Player.dash()), stacking up
	AudioManager.play_audio_at_location(player.global_position, SoundEffect.SOUND_EFFECT_TYPE.DASH_SWOOSH)
	spin_speed = _get_spin_speed()
	if spin_speed == 0.0:
		player.animation.set_dashing(true)
	_step(get_physics_process_delta_time())
	player.set_collision_layer_value(2, false)
	player.set_collision_mask_value(3, false)
	_hit_enemies()
	player.fire_trigger(TriggerEffectStrategy.Trigger.ON_DASH)

## Also runs when the dash is cut short, for example by dying
func exit():
	player.animation.set_dashing(false)
	if spin_speed != 0.0:
		player.face_direction(dash_direction)

func physics_update(_delta: float):
	if dash_traveled >= dash_length:
		player.move()
		if player.velocity == Vector3.ZERO:
			state_transitioned.emit(self, "playeridle")
		else:
			state_transitioned.emit(self, "playermove")
	else:
		if spin_speed != 0.0:
			skeleton.rotate_object_local(Vector3.UP, spin_speed * _delta)
		_step(_delta)
		_hit_enemies()

## The exported distance with every DashLengthStrategy on the player applied in order
func _get_dash_length() -> float:
	var length := dash_distance
	for strategy in player.stats.get_strategies():
		if strategy is DashLengthStrategy:
			length = strategy.apply_to_distance(length)
	return maxf(length, 0.1)

## The spin of the first enabled SpinDashStrategy on the player, 0 without one
func _get_spin_speed() -> float:
	for strategy in player.stats.get_strategies():
		if strategy is SpinDashStrategy and strategy.enabled:
			return strategy.spin_speed
	return 0.0

## The cooldown after move speed, with every DashCooldownStrategy on the player applied in order
func _get_dash_cooldown(cooldown: float) -> float:
	for strategy in player.stats.get_strategies():
		if strategy is DashCooldownStrategy:
			cooldown = strategy.apply_to_cooldown(cooldown)
	return maxf(cooldown, 0.0)

## The player's weapon damage with every DashDamageStrategy applied in order. 0 without one
func _get_dash_damage() -> float:
	var damage := 0.0
	var has_strategy := false
	for strategy in player.stats.get_strategies():
		if strategy is not DashDamageStrategy:
			continue
		if not has_strategy:
			damage = player.player_weapon.get_damage() if player.player_weapon != null else 0.0
			has_strategy = true
		damage = strategy.apply_damage(damage)
	return maxf(damage, 0.0)

## Hits enemies overlapping the player's collision shape. A shape query is used because the player's
## collision mask toward enemies is off for the whole dash
func _hit_enemies() -> void:
	if dash_damage <= 0.0:
		return
	var collision := player.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision == null or collision.shape == null:
		return
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = collision.shape
	query.transform = collision.global_transform
	query.collision_mask = ENEMY_LAYER
	query.collide_with_bodies = true
	query.collide_with_areas = false
	query.exclude = [player.get_rid()]
	for hit in player.get_world_3d().direct_space_state.intersect_shape(query):
		var enemy := hit.get("collider") as Character
		if enemy == null or not enemy.is_in_group("enemy"):
			continue
		var id := enemy.get_instance_id()
		if _damaged_enemies.has(id):
			continue
		_damaged_enemies[id] = true
		if enemy.health != null:
			enemy.health.take_damage(dash_damage, 1.0, player)

## Moves the player one frame's worth of the dash. The last step is shortened to end exactly at dash_length
func _step(delta: float) -> void:
	# Hit stop: no time passes, so nothing moves
	if delta <= 0:
		return
	var step_distance := delta * dash_speed
	if dash_traveled + step_distance >= dash_length:
		step_distance = dash_length - dash_traveled
		dash_traveled = dash_length
	else:
		dash_traveled += step_distance
	player.dash(dash_direction, step_distance / delta)
