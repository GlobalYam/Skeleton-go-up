extends State
class_name EnemyWander

## Roams the room and never fights in melee, for enemies built only to get in the way, such as the
## boss's skulls (their attacks come from conditions). Walks to a random point on the navmesh near
## where it is, waits a moment, then picks another. Enemy.combat_state_name() sends an enemy here
## when it has this state and no combat states. See docs/enemies.md

## Furthest a new point is from where the enemy stands, in metres
@export var wander_radius := 8.0
## Nearest a new point is, as a share of wander_radius: higher makes it range further each time
@export_range(0.0, 1.0, 0.05) var min_distance_share := 0.3
## Share of the enemy's move_speed it wanders at
@export_range(0.0, 2.0, 0.05) var speed_share := 1.0
## Seconds it waits at a point before the next, picked between these
@export var pause_min := 0.2
@export var pause_max := 0.8

var enemy: Enemy
var _pause := 0.0

func enter():
	enemy = get_parent().character
	_pick_point()

func physics_update(delta: float):
	if not enemy.is_on_floor():
		enemy.velocity += enemy.get_gravity() * delta
	if _pause > 0.0:
		_pause -= delta
		enemy.velocity.x = 0.0
		enemy.velocity.z = 0.0
		if _pause <= 0.0:
			_pick_point()
		return
	if enemy.nav_agent.is_navigation_finished():
		_pause = randf_range(pause_min, pause_max)
		return
	var next: Vector3 = enemy.nav_agent.get_next_path_position()
	var direction := next - enemy.global_position
	direction.y = 0.0
	if direction.length() < 0.05:
		return
	direction = direction.normalized()
	var speed := enemy.stats.total.move_speed * speed_share
	enemy.velocity.x = direction.x * speed
	enemy.velocity.z = direction.z * speed
	enemy.face_point(enemy.global_position + direction)

# A random point on the navmesh within wander_radius, or anywhere if the closest one is too near
func _pick_point() -> void:
	var map: RID = enemy.nav_agent.get_navigation_map()
	var target := enemy.global_position
	if NavigationServer3D.map_get_iteration_id(map) != 0:
		var offset := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized()
		offset *= randf_range(wander_radius * min_distance_share, wander_radius)
		target = NavigationServer3D.map_get_closest_point(map, enemy.global_position + offset)
	enemy.nav_agent.set_target_position(target)
