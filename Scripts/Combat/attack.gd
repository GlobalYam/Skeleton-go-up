class_name Attack
extends Area3D

@export var lifetime := 0.25
@export var damage := 1.0

# Set by the weapon on spawn: the character that made this attack, never damaged by it
var source: Character
# Set by the weapon on spawn: the wielder's velocity + the attack's own forward speed
var velocity := Vector3.ZERO
# Bodies already hit, so one attack can't damage the same target twice
var hit_bodies: Array[Node3D] = []
# Seconds since the attack spawned
var age := 0.0

@onready var swing: Sprite3D = $Swing

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	get_tree().create_timer(lifetime).timeout.connect(queue_free)

func _physics_process(delta: float) -> void:
	global_position += velocity * delta

# The swing animation is spread over the attack's lifetime, however long that is
func _process(delta: float) -> void:
	age += delta
	var frame_count := swing.hframes * swing.vframes
	swing.frame = mini(int(age / lifetime * frame_count), frame_count - 1)

func _on_body_entered(body: Node3D) -> void:
	if body == source or body in hit_bodies:
		return
	if source.is_in_group("enemy") and body.is_in_group("enemy"):
		return
	hit_bodies.append(body)
	DebugUI.print("Hit " + body.name)
	var health := HealthComponent.find_on(body)
	if health:
		health.take_damage(damage)
