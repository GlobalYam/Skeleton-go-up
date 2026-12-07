class_name GargoyleEnemy
extends Enemy

## A stationary enemy that fires Fireball3D projectiles from its mouth.
## The StateMachine still runs the ordinary enemy states, but the gargoyle uses custom idle,
## combat and windup states: it never navigates, never moves and never needs a floor.
## The shot itself lives here, where Enemy.attack() lives for melee enemies, so the recovery
## state can call it exactly like a weapon attack.
enum FiringMode { TRACK_PLAYER, STATIC_DIRECTION}

## Tracking aims at the player; Static Direction repeatedly fires along the
## gargoyle root's placed +Z direction.
@export var firing_mode: FiringMode = FiringMode.TRACK_PLAYER
@export var fireball_scene: PackedScene = preload("res://Scenes/Dynamics/fireball_3d.tscn")
## Marker3D at the mouth. The model faces local +Z, so place it on the +Z side of the head
@export var muzzle: Marker3D
## Optional light that brightens while the gargoyle is winding up
@export var muzzle_light: OmniLight3D
## Forward speed of a spawned fireball, in metres per second
@export var fireball_speed := 10.0
## Height above the player's origin that shots are aimed at. The player origin is at the feet
@export var aim_height := 0.9
## Furthest horizontal distance the gargoyle will start a shot from
@export var attack_range := 75.0
## Seconds between shots, counted from entering combat; the windup and recovery are added to it
@export var attack_interval := 1.6
## How quickly the statue turns to face the player, in radians per second
@export var turn_speed := 7.0
## Light energy at the end of the windup
@export var charge_energy := 2.5
@export var charge_fade := 0.15

var _charge_tween: Tween
var _static_firing_direction := Vector3(0.0, 0.0, 1.0)

func _ready() -> void:
	super._ready()
	# The gargoyle model faces local +Z. Capture its placed world-facing direction
	# once so later state changes cannot turn static shots toward the player.
	_static_firing_direction = global_basis.z.normalized()

func attack(direction: Vector3) -> void:
	if fireball_scene == null:
		push_warning("Gargoyle %s has no fireball scene" % name)
		return
	if muzzle == null:
		push_warning("Gargoyle %s has no muzzle marker" % name)
		return

	
	var flight_direction: Vector3
	if firing_mode == FiringMode.STATIC_DIRECTION:
		flight_direction = _static_firing_direction
	else:
		# EnemyRecovery passes a direction from the gargoyle to the player. Use
		# the player's chest when available, and the passed direction as fallback.
		var target_position := global_position + direction
		var player := get_tree().get_first_node_in_group("player") as Node3D
		if player:
			target_position = player.global_position + Vector3.UP * aim_height
		flight_direction = target_position - muzzle.global_position
	
	if flight_direction.is_zero_approx():
		flight_direction = global_basis.z

	var fireball := fireball_scene.instantiate() as Fireball3D
	if fireball == null:
		push_error("Gargoyle %s: fireball_scene is not a Fireball3D" % name)
		return

	# Added to the level, not the gargoyle, so a fireball outlives its shooter but is freed with the
	# level on a room change
	GameManager.spawn_parent(self).add_child(fireball)
	fireball.global_position = muzzle.global_position
	fireball.speed = fireball_speed
	fireball.launch(flight_direction, stats.total.attack * (1.0 + stats.total.damage_percent / 100.0), self)
	AudioManager.play_audio_at_location(global_position, weapon_sound, sound_volume_db)

## The gargoyle has no Weapon, so its timing stays on its stat sheet
func get_windup_time() -> float:
	return stats.total.windup_time

func get_recovery_time() -> float:
	return stats.total.recovery_time

## The gargoyle has no Weapon, so its reach is its own attack_range
func get_attack_reach() -> float:
	return attack_range

## Turns the whole statue toward a point on the horizontal plane. The model faces +Z, so the
## model front is used.
func face_toward(target_position: Vector3, delta: float) -> void:
	var flat := target_position - global_position
	flat.y = 0.0
	if flat.is_zero_approx():
		return
	var target_basis := Basis.looking_at(flat, Vector3.UP, true)
	global_basis = global_basis.slerp(target_basis, clampf(turn_speed * delta, 0.0, 1.0))

## True when no world geometry sits between the muzzle and the player's chest. One ray against
## the World layer only, so other enemies and the player's own body do not block the check.
func has_line_of_sight(target: Node3D) -> bool:
	if muzzle == null:
		return true
	var from := muzzle.global_position
	var to := target.global_position + Vector3.UP * aim_height
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

## Called by GargoyleEnemyWindup. The light is optional; the shot works without it.
func set_charging(charging: bool) -> void:
	if muzzle_light == null:
		return
	if _charge_tween:
		_charge_tween.kill()
	_charge_tween = create_tween()
	_charge_tween.tween_property(muzzle_light, "light_energy", charge_energy if charging else 0.0, charge_fade)
