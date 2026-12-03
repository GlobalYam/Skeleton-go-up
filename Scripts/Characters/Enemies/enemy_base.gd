class_name Enemy
extends Character

signal killed

@onready var nav_agent = $NavigationAgent3D

## Whether this enemy is part of the count that must reach zero to clear its room
@export var counts_toward_room_clear: bool = true
## If not counted, remove this enemy when the counted enemies clear the room
@export var despawn_when_room_cleared: bool = false

@export var weapon: Weapon
## Elite enemies get a combat token first: while any elite is in the room and a token is free, at
## least one elite holds one (see BaseRoom._hand_out_tokens)
@export var is_elite: bool = false

@export_group("Audio")

@export var windup_sound: SoundEffect.SOUND_EFFECT_TYPE = SoundEffect.SOUND_EFFECT_TYPE.UNASSIGNED_SOUND
@export var death_sound: SoundEffect.SOUND_EFFECT_TYPE = SoundEffect.SOUND_EFFECT_TYPE.UNASSIGNED_SOUND
@export var weapon_sound: SoundEffect.SOUND_EFFECT_TYPE = SoundEffect.SOUND_EFFECT_TYPE.UNASSIGNED_SOUND

@export_group("Positioning")
## Beyond this flat distance from the player, the combat states send the enemy to EnemyCombatPosition,
## so it never spends long off-screen
@export var position_outer_range := 18.0
## EnemyCombatPosition walks the enemy back until it is within this flat distance of the player
@export var position_inner_range := 12.0
## The player is too close within this share of the enemy's attack reach
@export_range(0.0, 1.0, 0.01) var too_close_share := 0.5
## How likely the enemy is to stay when the player is too close, rolled after each of its attacks and
## staggers: 1 never retreats, 0 always does (EnemyCombatRetreat)
@export_range(0.0, 1.0, 0.05) var bravery := 1.0

## Whether this enemy holds one of its room's combat tokens (BaseRoom.combat_tokens). Holders chase
## the player straight on in EnemyCombat; the others circle and position in EnemyCombatIdle/Pursue
var has_token := false

## Points tried by choose_point_in_range before it falls back to the straight line
const POINT_TRIES := 8
## How far snapping a point onto the navmesh may move it before it counts as off the ground
const MAX_SNAP_DISTANCE := 0.5

func _ready() -> void:
	DebugUI.print("Enemy " + name + " initialized")
	health.fill()

func _physics_process(_delta: float) -> void:
	# Draws the path to where the enemy is going while the debug menu is open
	nav_agent.debug_enabled = DebugUI.visible
	_update_range_rings()
	if DebugUI.visible:
		if Input.is_action_just_pressed("interact"):
			killed.emit()
			queue_free()
	move_and_slide()

## Debug only: rings around the player showing this enemy's inner (green) and outer (red)
## positioning ranges while the debug menu is open. Made the first time the menu opens
var _range_rings: MeshInstance3D

func _update_range_rings() -> void:
	if not DebugUI.visible:
		if _range_rings:
			_range_rings.visible = false
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	if _range_rings == null:
		_range_rings = MeshInstance3D.new()
		# Not moved or turned with the enemy: placed on the player every frame
		_range_rings.top_level = true
		_range_rings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_range_rings)
	# Rebuilt every frame, so changing the ranges in the remote inspector shows at once
	var mesh := ImmediateMesh.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.no_depth_test = true
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, material)
	_add_ring(mesh, position_inner_range, Color.GREEN)
	_add_ring(mesh, position_outer_range, Color.RED)
	mesh.surface_end()
	_range_rings.mesh = mesh
	_range_rings.global_position = player.global_position + Vector3.UP * 0.1
	_range_rings.visible = true

func _add_ring(mesh: ImmediateMesh, radius: float, color: Color) -> void:
	const SEGMENTS := 64
	for i in SEGMENTS:
		var a := TAU * i / SEGMENTS
		var b := TAU * (i + 1) / SEGMENTS
		mesh.surface_set_color(color)
		mesh.surface_add_vertex(Vector3(cos(a), 0.0, sin(a)) * radius)
		mesh.surface_set_color(color)
		mesh.surface_add_vertex(Vector3(cos(b), 0.0, sin(b)) * radius)

## A random point on the walkable ground from which an attack of the given reach can hit target.
## flank_angle, in degrees, is how far round the target from the enemy's current side the point may
## be: 0 keeps the enemy on the straight line to the target, 90 lets it go out to either side, 180
## anywhere round it. The fractions of reach are how far from the target the point may be. Falls back
## to the straight line if no tried point is on the ground
func choose_point_in_range(target: Node3D, reach: float, flank_angle: float,
		min_reach_fraction := 0.2, max_reach_fraction := 0.6) -> Vector3:
	var map: RID = nav_agent.get_navigation_map()
	var center := target.global_position
	var side := global_position - center
	
	side.y = 0.0
	if side.is_zero_approx():
		side = global_basis.z
	side = side.normalized()

	for i in POINT_TRIES:
		var angle := deg_to_rad(randf_range(-flank_angle, flank_angle))
		var distance := reach * randf_range(min_reach_fraction, max_reach_fraction)
		var point := center + side.rotated(Vector3.UP, angle) * distance
		var ground := NavigationServer3D.map_get_closest_point(map, point)
		if flat_distance(ground, point) <= MAX_SNAP_DISTANCE and flat_distance(ground, center) <= reach:
			return ground
	return NavigationServer3D.map_get_closest_point(map, center)

## A random point anywhere on the walkable ground
func choose_random_point() -> Vector3:
	var map: RID = nav_agent.get_navigation_map()
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return global_position
	return NavigationServer3D.map_get_random_point(map, nav_agent.navigation_layers, true)

## Distance along the ground, ignoring height: the navmesh sits a little above the floor
func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))

## Turns to look at a point on the enemy's own height. Skipped when the point is where the enemy
## stands, which look_at cannot do
func face_point(point: Vector3) -> void:
	var flat := Vector3(point.x, global_position.y, point.z)
	if not flat.is_equal_approx(global_position):
		look_at(flat, Vector3.UP)

## How far this enemy's attack reaches. From the weapon; an enemy without one overrides it
func get_attack_reach() -> float:
	return weapon.get_reach()

## Whether this enemy can use a combat token: it needs both the token state (EnemyCombat) and the
## normal loop (EnemyCombatIdle). The static gargoyle has neither in that form, so it never gets one
func can_take_token() -> bool:
	return state_machine.states.has("enemycombat") and state_machine.states.has("enemycombatidle")

## The combat state to go to when the enemy is ready to fight, after landing, an attack or a stagger:
## EnemyCombatRetreat if it wants to back off, EnemyCombat with a token, otherwise EnemyCombatIdle
func combat_state_name() -> String:
	if _wants_to_retreat():
		return "enemycombatretreat"
	return "enemycombat" if has_token else "enemycombatidle"

# Enemies without the state never do: going to a missing state would leave them standing in idle
func _wants_to_retreat() -> bool:
	var player := get_tree().get_first_node_in_group("player") as Player
	return player != null and state_machine.states.has("enemycombatretreat") \
			and is_too_close(player) and randf() > bravery

## Whether target is within too_close_share of the enemy's reach, measured flat
func is_too_close(target: Node3D) -> bool:
	return flat_distance(global_position, target.global_position) <= get_attack_reach() * too_close_share

## Whether target is further than position_outer_range away, measured flat
func outside_outer_range(target: Node3D) -> bool:
	return flat_distance(global_position, target.global_position) > position_outer_range

## Whether target is within position_inner_range, measured flat
func inside_inner_range(target: Node3D) -> bool:
	return flat_distance(global_position, target.global_position) <= position_inner_range

func target_in_reach(target: Character) -> bool:
	return global_position.distance_to(target.global_position) <= get_attack_reach()

func attack(direction: Vector3):
	play_weapon_sound()
	weapon.attack(direction)

## Seconds the windup lasts. From the weapon; an enemy without one, such as the gargoyle, overrides it
func get_windup_time() -> float:
	return weapon.data.windup_time

func play_windup_sound() -> void:
	if windup_sound != SoundEffect.SOUND_EFFECT_TYPE.UNASSIGNED_SOUND:
		AudioManager.play_audio_at_location(global_position, windup_sound)

func play_death_sound() -> void:
	if death_sound != SoundEffect.SOUND_EFFECT_TYPE.UNASSIGNED_SOUND:
		AudioManager.play_audio_at_location(global_position, death_sound)

func play_weapon_sound() -> void:
	if weapon_sound != SoundEffect.SOUND_EFFECT_TYPE.UNASSIGNED_SOUND:
		AudioManager.play_audio_at_location(global_position, weapon_sound)

## Seconds the enemy stands still after striking: the weapon's cooldown, so the next windup only
## starts once the weapon can attack again
func get_recovery_time() -> float:
	return weapon.get_cooldown()
