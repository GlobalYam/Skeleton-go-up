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

@export_group("Crumble")
## The ruined statue left in its place when it is killed or its room is cleared
@export var broken_model: PackedScene = preload("res://Assets/3D/import/Gargoyle/gargoyle_broken.glb")
## The statue's model: the broken model is put where it is, at its size. Empty uses the child
## named gargoyle_static
@export var model: Node3D
## Seconds the statue takes to dissolve away over the broken model
@export var crumble_time := 0.8
## The colour of the glowing edge as it dissolves. Dust grey, not the default ember
@export var crumble_color := Color(0.75, 0.7, 0.62)
## Sound of the crumble; the team's sound goes here
@export var crumble_sound: SoundEffect.SOUND_EFFECT_TYPE = SoundEffect.SOUND_EFFECT_TYPE.UNASSIGNED_SOUND

var _crumbled := false
# The broken model's materials, one per [statue material, texture], shared by every gargoyle
static var _ruin_materials := {}
var _charge_tween: Tween
var _static_firing_direction := Vector3(0.0, 0.0, 1.0)

func _ready() -> void:
	# Stands on a pedestal, off the navmesh and possibly off the floor: never "stuck"
	removed_when_stuck = false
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

## Killed: the statue crumbles at once (the death effect and coins come from EnemyDeath)
func dissolve_away(_delay: float, _time: float, _color: Color) -> void:
	crumble(true)

## Room cleared: the statue crumbles, with a dust burst of its own
func despawn() -> void:
	crumble(true)

## Swaps the statue for its ruined version: the broken model is put inside it, a blocker with the
## statue's shape keeps the spot solid, and the statue dissolves away over it. See docs/enemies.md
func crumble(with_dust: bool) -> void:
	if _crumbled:
		return
	_crumbled = true
	# No more shots, hits or blocking: the broken model's blocker takes over
	if state_machine:
		state_machine.process_mode = Node.PROCESS_MODE_DISABLED
	# Enemy._physics_process keeps calling move_and_slide(), which would push the statue out of the
	# broken model's blocker (the World layer is in its mask) and slide it sideways as it dissolves
	set_physics_process(false)
	collision_layer = 0
	collision_mask = 0
	set_charging(false)
	if with_dust:
		spawn_death_effect()
	if crumble_sound != SoundEffect.SOUND_EFFECT_TYPE.UNASSIGNED_SOUND:
		AudioManager.play_audio_at_location(global_position, crumble_sound, sound_volume_db)
	_place_broken_model()
	Dissolve.run(self, crumble_time, crumble_color).tween_callback(queue_free)

func _place_broken_model() -> void:
	if broken_model == null:
		return
	var level := GameManager.spawn_parent(self)
	var broken := broken_model.instantiate() as Node3D
	level.add_child(broken)
	var statue := model if model else get_node_or_null("gargoyle_static") as Node3D
	broken.global_transform = statue.global_transform if statue else global_transform
	_match_statue_material(broken, statue)
	# Solid like the statue was, on the World layer
	var shape_node := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape_node != null and shape_node.shape != null:
		var blocker := StaticBody3D.new()
		blocker.collision_layer = 1
		blocker.collision_mask = 0
		var shape := CollisionShape3D.new()
		shape.shape = shape_node.shape
		blocker.add_child(shape)
		level.add_child(blocker)
		blocker.global_transform = global_transform
		shape.transform = shape_node.transform

# The broken model imports with a plain material and is lit differently from the statue. Its meshes
# get a copy of the statue's material (gargoyle.tres: toon shading, no culling) with their own texture
func _match_statue_material(broken: Node3D, statue: Node3D) -> void:
	if statue == null:
		return
	var statue_meshes := statue.find_children("*", "MeshInstance3D", true, false)
	if statue_meshes.is_empty():
		return
	var statue_mesh := statue_meshes[0] as MeshInstance3D
	if statue_mesh.mesh == null:
		return
	var statue_material := statue_mesh.get_active_material(0) as BaseMaterial3D
	if statue_material == null:
		return
	for node in broken.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for surface in mesh.mesh.get_surface_count():
			var own := mesh.get_active_material(surface) as BaseMaterial3D
			var texture := own.albedo_texture if own else null
			var key := [statue_material, texture]
			if not _ruin_materials.has(key):
				var material := statue_material.duplicate() as BaseMaterial3D
				if texture != null:
					material.albedo_texture = texture
				_ruin_materials[key] = material
			mesh.set_surface_override_material(surface, _ruin_materials[key])

## Called by GargoyleEnemyWindup. The light is optional; the shot works without it.
func set_charging(charging: bool) -> void:
	if muzzle_light == null:
		return
	if _charge_tween:
		_charge_tween.kill()
	_charge_tween = create_tween()
	_charge_tween.tween_property(muzzle_light, "light_energy", charge_energy if charging else 0.0, charge_fade)
