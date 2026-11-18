class_name Attack
extends Area3D

## One attack in the level, spawned by a Weapon from its WeaponData. The weapon fills in the values
## below before adding it to the tree, then runs the attack strategies' on_spawn. See docs/combat.md

## The World collision layer, which an attack only watches when destroy_on_environment is set
const WORLD_LAYER := 1

## Seconds before the attack removes itself. Can be changed after spawning
@export var lifetime := 0.25
@export var damage := 1.0

# Set by the weapon on spawn: the character that made this attack, never damaged by it
var source: Character
# Set by the weapon on spawn: the wielder's velocity + the attack's own forward speed
var velocity := Vector3.ZERO
## Width and length in metres, hitbox and swing alike. Zero keeps the scene's own size.
## Can be changed after spawning, for example by an attack strategy
var size := Vector2.ZERO:
	set(value):
		size = value
		if is_node_ready():
			_apply_size()
## Freed on touching world geometry, for ranged attacks. Set before the attack enters the tree
var destroy_on_environment := false
## Copied from the character and the weapon on spawn, in that order. See AttackStrategy
var strategies: Array[AttackStrategy] = []
# Bodies already hit, so one attack can't damage the same target twice
var hit_bodies: Array[Node3D] = []
# Seconds since the attack spawned
var age := 0.0

@onready var swing: Sprite3D = $Swing
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
# The scene's own size, which the swing sprite is drawn for
@onready var _scene_size := Vector2(collision_shape.shape.size.x, collision_shape.shape.size.z)

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	# Every attack gets a shape of its own, so resizing one never resizes the others
	collision_shape.shape = collision_shape.shape.duplicate()
	if destroy_on_environment:
		set_collision_mask_value(WORLD_LAYER, true)
	_apply_size()

func _physics_process(delta: float) -> void:
	global_position += velocity * delta

# The swing animation is spread over the attack's lifetime, however long that is
func _process(delta: float) -> void:
	age += delta
	if age >= lifetime:
		queue_free()
		return
	var frame_count := swing.hframes * swing.vframes
	swing.frame = mini(int(age / lifetime * frame_count), frame_count - 1)

## Runs every strategy's modify_hit_damage in order, then deals what is left to the target
func on_hit(target: Node3D) -> void:
	var health := HealthComponent.find_on(target)
	if health == null:
		return
	var hit_damage := damage
	for strategy in strategies:
		hit_damage = strategy.modify_hit_damage(self, target, hit_damage)
	health.take_damage(hit_damage)

func _on_body_entered(body: Node3D) -> void:
	if _is_world(body):
		if destroy_on_environment:
			queue_free()
		return
	if body == source or body in hit_bodies:
		return
	if source.is_in_group("enemy") and body.is_in_group("enemy"):
		return
	hit_bodies.append(body)
	DebugUI.print("Hit " + body.name)
	on_hit(body)

func _is_world(body: Node3D) -> bool:
	return int(body.get("collision_layer")) & (1 << (WORLD_LAYER - 1)) != 0

# Width runs along the attack's x axis, length along its z axis (it faces -z).
# The swing sprite is turned a quarter round in the scene, so its own axes are swapped
func _apply_size() -> void:
	if size == Vector2.ZERO:
		return
	var box := collision_shape.shape as BoxShape3D
	box.size = Vector3(size.x, box.size.y, size.y)
	swing.scale = Vector3(size.y / _scene_size.y, 1.0, size.x / _scene_size.x)
