class_name Fireball3D
extends Area3D

## A straight-flying projectile fired by a GargoyleEnemy. The scene owns its visuals; this script
## owns the flight, the one hit and the impact. It damages the first player body it overlaps and is
## removed by the first body on the World or Player layer.
## Spawn it in the level and call launch() in the same frame, like Weapon does with Attack.

@export var speed := 10.0
## Damage applied to the player. GargoyleEnemy.attack() overwrites this with its attack stat
@export var damage := 1.0
## Seconds before an untouched fireball removes itself
@export var lifetime := 9.0
## Seconds the impact burst and light remain after the flame is hidden
@export var impact_lifetime := 0.4

var direction := Vector3.FORWARD
var source: Node3D

var _age := 0.0
var _impacted := false

@onready var visuals: Node3D = $Visuals
@onready var glow: OmniLight3D = $Glow
@onready var burst: GPUParticles3D = $Burst
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var outer_flame: MeshInstance3D = $Visuals/OuterFlame

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	monitoring = false

## Sets the flight direction and enables the projectile. The caller must already have added the
## fireball to the tree and positioned it at the muzzle.
func launch(flight_direction: Vector3, attack_damage: float, shooter: Node3D) -> void:
	direction = flight_direction.normalized()
	if direction.is_zero_approx():
		direction = Vector3.FORWARD
	# The imported flame mesh points along its local +X axis. First aim local +Z
	# at the trajectory, then rotate the mesh's +X axis onto that direction.
	var up_axis := Vector3.UP
	if absf(direction.dot(up_axis)) > 0.999:
		up_axis = Vector3.FORWARD
	var facing := Basis.looking_at(direction, up_axis, true)
	outer_flame.global_basis = facing * Basis(Vector3.UP, PI / 2.0)
	damage = attack_damage
	source = shooter
	monitoring = true

func _physics_process(delta: float) -> void:
	if _impacted:
		return
	global_position += direction * speed * delta
	_age += delta
	if _age >= lifetime:
		queue_free()

func _on_body_entered(body: Node3D) -> void:
	if _impacted or body == source:
		return
	if body.is_in_group("player"):
		var health := HealthComponent.find_on(body)
		if health:
			health.take_damage(damage, 1.0, Character.if_valid(source))
	_impact()

func _impact() -> void:
	if _impacted:
		return
	_impacted = true
	# The area and shape are changed from a physics callback, so defer the change
	set_deferred("monitoring", false)
	collision_shape.set_deferred("disabled", true)
	visuals.hide()
	if burst:
		burst.restart()
		burst.emitting = true
	if glow:
		create_tween().tween_property(glow, "light_energy", 0.0, impact_lifetime)
	get_tree().create_timer(impact_lifetime).timeout.connect(queue_free)
