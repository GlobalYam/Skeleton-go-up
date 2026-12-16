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
## Shows current / max health as text above the enemy while the debug menu is open. On for the
## big boss (BaseRoom._make_big_boss)
@export var show_debug_health: bool = false
## What this enemy becomes when a boss room spawns it as its boss (BaseRoom.boss_enemy_scene): bigger,
## a dark aura, attack cycles. Elsewhere it is an ordinary enemy. Empty: never a boss variant
@export var boss_variant: BossData

@export_group("Audio")

@export var windup_sound: SoundEffect.SOUND_EFFECT_TYPE = SoundEffect.SOUND_EFFECT_TYPE.UNASSIGNED_SOUND
@export var death_sound: SoundEffect.SOUND_EFFECT_TYPE = SoundEffect.SOUND_EFFECT_TYPE.UNASSIGNED_SOUND
@export var weapon_sound: SoundEffect.SOUND_EFFECT_TYPE = SoundEffect.SOUND_EFFECT_TYPE.UNASSIGNED_SOUND
## Added to the volume of all three sounds above, in dB. Negative is quieter (the boss room's pillar
## gargoyles use -20)
@export_range(-40.0, 6.0, 0.5) var sound_volume_db := 0.0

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

@export_group("Stuck")
## Removed (counted as killed, no coins) after stuck_time seconds off the ground or away from the
## walkable area (the navmesh), as when a crowd pushes it into a wall or out of the room. Only for
## enemies that count toward the room clear, so a stuck one can't block the room. Off for the
## stationary gargoyle, which never needs a floor
@export var removed_when_stuck := true
## Seconds an enemy may be stuck before it is removed
@export var stuck_time := 3.0
## How far (flat metres) from the nearest navmesh point still counts as on the walkable area
@export var stuck_navmesh_distance := 1.0

## Whether this enemy holds one of its room's combat tokens (BaseRoom.combat_tokens). Holders chase
## the player straight on in EnemyCombat; the others circle and position in EnemyCombatIdle/Pursue
var has_token := false

## Points tried by choose_point_in_range before it falls back to the straight line
const POINT_TRIES := 8
## How far snapping a point onto the navmesh may move it before it counts as off the ground
const MAX_SNAP_DISTANCE := 0.5

func _ready() -> void:
	DebugUI.print("Enemy " + name + " initialized")
	stats.stance_follows_max_health = true
	stats.rebuild()
	health.fill()
	for part_name in BODY_PARTS:
		var part := get_node_or_null(part_name) as Node3D
		if part != null:
			_body_parts[part] = part.transform
	var shape := get_node_or_null(^"CollisionShape3D") as CollisionShape3D
	if shape != null and shape.shape != null:
		_feet_y = (shape.transform * shape.shape.get_debug_mesh().get_aabb()).position.y
	stats.changed.connect(_apply_body_size)
	_apply_body_size()

## The parts that grow with the body_size stat: what the enemy looks like and what it collides with.
## Every enemy scene has both at its top level
const BODY_PARTS: Array[NodePath] = [^"Model", ^"CollisionShape3D"]
## Each body part's transform as placed in the scene, at body size 1
var _body_parts := {}
## Height of the bottom of the collision shape above the origin (negative: below it). The body
## grows from here, so a bigger enemy still stands on the floor
var _feet_y := 0.0

## Scales the body parts by the body_size stat from the feet, so a lifted model (the bat) stays
## lifted in proportion. Runs again whenever the stats change
func _apply_body_size() -> void:
	var size := stats.total.body_size
	var feet := Vector3(0.0, _feet_y, 0.0)
	for part: Node3D in _body_parts:
		var placed: Transform3D = _body_parts[part]
		part.transform = Transform3D(placed.basis * size, feet + (placed.origin - feet) * size)

func _physics_process(_delta: float) -> void:
	# Draws the path to where the enemy is going while the debug menu is open
	nav_agent.debug_enabled = DebugUI.visible
	_update_range_rings()
	_update_debug_health()
	if DebugUI.visible:
		if Input.is_action_just_pressed("interact"):
			killed.emit()
			queue_free()
	move_and_slide()
	_check_stuck(_delta)

## Seconds this enemy has been stuck in a row, see removed_when_stuck
var _stuck_for := 0.0

## Counts how long the enemy is off the floor or off the navmesh, and removes it once that passes
## stuck_time: tells the room it is gone, as the debug kill does, without coins or on-kill effects
func _check_stuck(delta: float) -> void:
	if not removed_when_stuck or not counts_toward_room_clear or (health != null and health.is_dead()):
		return
	if is_on_floor() and _near_navmesh():
		_stuck_for = 0.0
		return
	_stuck_for += delta
	if _stuck_for >= stuck_time:
		RunManager.breadcrumb("Stuck enemy removed: %s at %s" % [name, global_position])
		removed_when_stuck = false
		killed.emit()
		queue_free()

## Whether the enemy stands within stuck_navmesh_distance (flat) of its navmesh. True when there is
## no navmesh yet (such as the hub), so nothing is removed there
func _near_navmesh() -> bool:
	var map: RID = nav_agent.get_navigation_map()
	if not map.is_valid() or NavigationServer3D.map_get_iteration_id(map) == 0 \
			or NavigationServer3D.map_get_regions(map).is_empty():
		return true
	var closest := NavigationServer3D.map_get_closest_point(map, global_position)
	var offset := closest - global_position
	offset.y = 0.0
	return offset.length() <= stuck_navmesh_distance

## Debug only: the text show_debug_health puts above the enemy. Made the first time it is shown
var _health_label: Label3D

func _update_debug_health() -> void:
	if not show_debug_health or not DebugUI.visible:
		if _health_label:
			_health_label.visible = false
		return
	if _health_label == null:
		_health_label = Label3D.new()
		_health_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_health_label.no_depth_test = true
		_health_label.pixel_size = 0.01
		_health_label.font_size = 48
		_health_label.outline_size = 12
		add_child(_health_label)
	_health_label.visible = true
	_health_label.text = "%d / %d" % [health.current_health, stats.total.max_health]
	# Just above the top of the collision shape, which grows with body_size
	var shape := get_node_or_null(^"CollisionShape3D") as CollisionShape3D
	if shape != null and shape.shape != null:
		_health_label.position.y = (shape.transform * shape.shape.get_debug_mesh().get_aabb()).end.y + 0.5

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

## How far this enemy's attack reaches. From the weapon; an enemy without one overrides it, or
## reaches 0 (the boss's skulls, which only wander)
func get_attack_reach() -> float:
	return weapon.get_reach() if weapon != null else 0.0

## Whether this enemy can use a combat token: it needs both the token state (EnemyCombat) and the
## normal loop (EnemyCombatIdle). The static gargoyle has neither in that form, so it never gets one
func can_take_token() -> bool:
	return state_machine.states.has("enemycombat") and state_machine.states.has("enemycombatidle")

## The combat state to go to when the enemy is ready to fight, after landing, an attack or a stagger:
## EnemyCombatRetreat if it wants to back off, EnemyCombat with a token, otherwise EnemyCombatIdle.
## EnemyWander for an enemy that only has that
func combat_state_name() -> String:
	# An enemy built only to roam, such as the boss's skulls, has a wander state and no combat states
	if state_machine.states.has("enemywander") and not state_machine.states.has("enemycombatidle"):
		return "enemywander"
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
		AudioManager.play_audio_at_location(global_position, windup_sound, sound_volume_db)

## Makes this enemy its boss variant (boss_variant), called by BaseRoom on the boss it spawns. Does
## nothing without one or if it already is one
func become_boss() -> void:
	if boss_variant == null or has_node(^"BossComponent"):
		return
	var boss := BossComponent.new()
	boss.name = "BossComponent"
	boss.data = boss_variant
	add_child(boss)

## How the body leaves after death, called by EnemyDeath: dissolves (see Dissolve) after delay
## seconds over time seconds, then is freed. The gargoyle overrides it to crumble
func dissolve_away(delay: float, time: float, color: Color) -> void:
	Dissolve.run(self, time, color, delay).tween_callback(queue_free)

## Removes an uncounted enemy when its room is cleared (despawn_when_room_cleared, see BaseRoom).
## The gargoyle overrides it to crumble
func despawn() -> void:
	queue_free()

func play_death_sound() -> void:
	if death_sound != SoundEffect.SOUND_EFFECT_TYPE.UNASSIGNED_SOUND:
		AudioManager.play_audio_at_location(global_position, death_sound, sound_volume_db)

func play_weapon_sound() -> void:
	if weapon_sound != SoundEffect.SOUND_EFFECT_TYPE.UNASSIGNED_SOUND:
		AudioManager.play_audio_at_location(global_position, weapon_sound, sound_volume_db)

## Seconds the enemy stands still after striking: the weapon's cooldown, so the next windup only
## starts once the weapon can attack again
func get_recovery_time() -> float:
	return weapon.get_cooldown()
