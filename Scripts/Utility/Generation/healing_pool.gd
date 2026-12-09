class_name HealingPool
extends Area3D

## Heals the player while they stand inside, until they are at full health. The heals grow the longer
## the player stays, so a big health pool late in a run fills quickly too. Stepping out starts over.
## Put it on an Area3D with a CollisionShape3D child, such as the pools in the treasure room.
## It only sees the player: its collision mask is set to the Player layer on ready. See docs/run-generation.md

## Health added by the first heal
@export var heal_amount := 1.0
## Each heal after the first adds this many times the previous one, such as 1.25 for 25 % more
## every tick: 1, 1, 2, 2, 2, 3, 4, 5, 6, 7, 9 ... (rounded)
@export var ramp_per_tick := 1.25
## Seconds between heals. The first heal happens as soon as the player steps in
@export var tick_interval := 0.5

const PLAYER_LAYER := 2

var _player: Player
var _time_to_next := 0.0
# What the next heal adds, before rounding
var _next_amount := 0.0

func _ready() -> void:
	collision_layer = 0
	collision_mask = PLAYER_LAYER
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _physics_process(delta: float) -> void:
	if _player == null:
		return
	if not is_instance_valid(_player):
		_player = null
		return
	_time_to_next -= delta
	if _time_to_next > 0.0:
		return
	_time_to_next = tick_interval
	if _player.health != null:
		_player.health.heal(_next_amount)
		_next_amount *= ramp_per_tick

func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		_player = body
		_time_to_next = 0.0
		_next_amount = heal_amount

func _on_body_exited(body: Node3D) -> void:
	if body == _player:
		_player = null
