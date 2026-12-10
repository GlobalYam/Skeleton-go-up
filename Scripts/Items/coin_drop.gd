class_name Coin
extends Area3D

## A dropped coin, worth 1 cash. Pops up in a small arc, bounces on the ground it was dropped over, and
## then flies to the player in a slight arc. Made with drop(), normally through
## Character.drop_coins(). collect_all() collects every coin at once, such as when leaving a room

const SCENE_PATH := "res://Scenes/Items/coin_drop.tscn"
const GROUP := &"coin"

@export_group("Drop")
## Metres per second sideways as it pops out, random between the two
@export var min_pop_speed: float = 1.0
@export var max_pop_speed: float = 3.5
## Metres per second upwards as it pops out, random between the two
@export var min_pop_up_speed: float = 4.0
@export var max_pop_up_speed: float = 6.5
@export var fall_gravity: float = 22.0
## Share of its falling speed a coin keeps when it bounces. 0 for no bounce
@export_range(0.0, 0.9, 0.05) var bounce: float = 0.45
## Share of its sideways speed a coin keeps when it bounces
@export_range(0.0, 1.0, 0.05) var bounce_slide: float = 0.5
## Metres above the ground a coin bounces and rests at, so it does not sink in
@export var rest_height: float = 0.25
## Seconds before it flies to the player, random between the two so coins arrive one by one
@export var min_idle_time: float = 1.0
@export var max_idle_time: float = 1.4

@export_group("Flight")
## Metres per second towards the player, on average: it starts slow and speeds up
@export var speed: float = 20.0
## The shortest a flight takes in seconds, so the arc shows up close too
@export var min_flight_time: float = 0.25
## Height of the arc, as a share of the distance flown
@export var arc: float = 0.2
## The highest the arc gets, in metres
@export var max_arc: float = 2.0
## Metres above the player's feet it flies to
@export var target_height: float = 1.0
@export_group("")

@export_group("Sparkle")
## A ParticleEmitter that follows the coin. Empty for none
@export var sparkle: PackedScene
## A ParticleEmitter spawned once per drop, however many coins drop together. Empty for none
@export var drop_burst: PackedScene
## A ParticleEmitter spawned round the player for each coin that arrives, following them. Empty for
## none. Not for coins collected by collect_all()
@export var pickup_ring: PackedScene
@export_group("")

## The spinning coin: a camera-facing quad drawing one frame of the coin sheet, with an outline
## (coin_sprite.gdshader, coin_sprite_material.tres). It is 1.5 cells wide (0.0033 m a sheet pixel)
@onready var sprite: MeshInstance3D = $Sprite

## Frames in the coin sheet's spin (the 29th cell repeats the first) and its speed: one turn in 0.5 s
const SPIN_FRAMES := 28
const SPIN_FPS := 56.0
var _spin_time := 0.0
var _shown_frame := -1

var player: Player
## Seconds left before it flies to the player
var idle_time: float
var velocity: Vector3
## Height of the ground it bounces on, where it was dropped. Not measured, so it is approximate
var ground := 0.0
# The flight: how far along it is from 0 to 1, how long it takes, and where and how high it goes
var _flying := false
var _progress := 0.0
var _flight_time := 1.0
var _flight_start: Vector3
var _arc_height := 0.0
var _collected := false

## Drops count coins at a position, in the level. ground_height is where they bounce. Deferred: hits and deaths happen during physics
## callbacks, where no hitbox can be added
static func drop(parent: Node, at: Vector3, ground_height: float, count: int) -> void:
	if count > 0:
		_spawn.call_deferred(parent, at, ground_height, count)

# Untyped parent: the level may be gone by now
static func _spawn(parent: Variant, at: Vector3, ground_height: float, count: int) -> void:
	if not is_instance_valid(parent):
		return
	# Loaded here, not preloaded: the scene refers back to this script
	var scene := load(SCENE_PATH) as PackedScene
	for i in count:
		var coin := scene.instantiate() as Coin
		# Must be in the tree before setting global_position
		parent.add_child(coin)
		coin.global_position = at
		AudioManager.play_audio_at_location(coin.global_position, SoundEffect.SOUND_EFFECT_TYPE.COIN_DING)
		coin.ground = ground_height
		# In the level, not under the coin, so the last sparkles stay when it is collected
		ParticleEmitter.spawn(coin.sparkle, coin, -1.0, true)
		if i == 0:
			ParticleEmitter.spawn(coin.drop_burst, coin)

## Collects every coin in the level at once, paid together so the coin sound plays once
static func collect_all(collector: Player) -> void:
	if collector == null:
		return
	var amount := 0
	for node in collector.get_tree().get_nodes_in_group(GROUP):
		var coin := node as Coin
		if coin != null and coin._take():
			amount += 1
	if amount > 0:
		collector.add_cash(amount)

func _ready() -> void:
	add_to_group(GROUP)
	player = get_tree().get_first_node_in_group("player") as Player
	# From a random frame, so the coins of one drop don't spin in step
	_spin_time = randf() * SPIN_FRAMES / SPIN_FPS
	var sideways := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	velocity = sideways * randf_range(min_pop_speed, max_pop_speed) \
			+ Vector3.UP * randf_range(min_pop_up_speed, max_pop_up_speed)
	idle_time = randf_range(min_idle_time, max_idle_time)

func _process(delta: float) -> void:
	_spin_time += delta
	var shown := int(_spin_time * SPIN_FPS) % SPIN_FRAMES
	if shown != _shown_frame:
		_shown_frame = shown
		sprite.set_instance_shader_parameter(&"frame", float(shown))

func _physics_process(delta: float) -> void:
	if _flying:
		_fly(delta)
		return
	_fall(delta)
	idle_time -= delta
	if idle_time <= 0.0 and _can_collect():
		_start_flight()

# The pop: up in an arc, then smaller bounces until it lies still
func _fall(delta: float) -> void:
	velocity.y -= fall_gravity * delta
	global_position += velocity * delta
	var rest := ground + rest_height
	if global_position.y > rest or velocity.y > 0.0:
		return
	global_position.y = rest
	velocity.x *= bounce_slide
	velocity.z *= bounce_slide
	velocity.y *= -bounce
	# Too slow to leave the ground within a frame or so
	if velocity.y < fall_gravity * delta * 2.0:
		velocity = Vector3.ZERO

func _start_flight() -> void:
	_flying = true
	_flight_start = global_position
	var distance := global_position.distance_to(_flight_target())
	_flight_time = maxf(distance / maxf(speed, 0.1), min_flight_time)
	_arc_height = minf(distance * arc, max_arc)

# Follows the player as it goes, so a running player is always caught. Collected on arrival, also
# in the middle of a dash
func _fly(delta: float) -> void:
	if not _can_collect():
		return
	_progress = minf(_progress + delta / _flight_time, 1.0)
	# Starts slow and speeds up
	var along := _progress * _progress
	var target := _flight_target()
	var at := _flight_start.lerp(target, along)
	# Leaves flat along the ground and rises slowly. The arc is 0 at both ends and highest two
	# thirds of the way there, where 6.75 makes it 1
	at.y = lerpf(_flight_start.y, target.y, along * along) \
			+ _arc_height * 6.75 * along * along * (1.0 - along)
	global_position = at
	if _progress >= 1.0 and _take():
		ParticleEmitter.spawn(pickup_ring, player, -1.0, true)
		player.add_cash(1)

func _flight_target() -> Vector3:
	return player.global_position + Vector3.UP * target_height

# A dead player collects nothing
func _can_collect() -> bool:
	return is_instance_valid(player) and not player.health.is_dead()

# Takes the coin out of the level. False if it was already taken, so no coin pays twice
func _take() -> bool:
	if _collected or is_queued_for_deletion():
		return false
	_collected = true
	queue_free()
	return true
