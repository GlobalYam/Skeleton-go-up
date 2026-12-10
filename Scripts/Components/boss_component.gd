class_name BossComponent
extends Node

## Turns its parent Enemy into a boss, from a BossData: a bigger body, a dark aura, and attack
## cycles (CycleData) run one after another as conditions on the boss, each shown on a ring timer
## on the floor under it in the cycle's colour. Added by Enemy.become_boss(). See docs/enemies.md

const RING_SCENE := preload("res://Scenes/Components/timer_ring.tscn")

var data: BossData
var enemy: Enemy
var ring: TimerRing

var _conditions: ConditionComponent
var _index := -1
var _current: Condition
var _stopped := false

func _ready() -> void:
	enemy = get_parent() as Enemy
	if enemy == null or data == null:
		push_warning("BossComponent needs an Enemy parent and a BossData")
		return
	var size := StatMultiplyStrategy.new()
	size.stat = &"body_size"
	size.multiplier = data.size_multiplier
	var health := StatMultiplyStrategy.new()
	health.stat = &"max_health"
	health.multiplier = data.health_multiplier
	var damage := StatBonusStrategy.new()
	damage.set(&"damage_percent", data.damage_percent)
	var strategies: Array[Strategy] = [size, health, damage]
	enemy.stats.add_source(&"boss", strategies, StatsComponent.Group.RUN)
	enemy.stats.rebuild()
	enemy.health.fill()
	enemy.health.died.connect(_stop)
	_add_aura()
	_add_ring()
	_conditions = enemy._get_conditions()
	_conditions.condition_ended.connect(_on_condition_ended)
	if not data.cycles.is_empty():
		get_tree().create_timer(data.start_delay, false).timeout.connect(_next_cycle)

func _process(_delta: float) -> void:
	if ring == null:
		return
	# The ring is top level, so it stays flat and its arc never turns with the boss
	ring.global_position = enemy.global_position + Vector3.UP * (enemy._feet_y + 0.05)
	ring.set_time_left(0, _current.get_time_left() if _current != null and not _current.ended else 0.0)

func _next_cycle() -> void:
	if _stopped or not is_instance_valid(enemy) or data.cycles.is_empty():
		return
	_index = (_index + 1) % data.cycles.size()
	var cycle := data.cycles[_index]
	if cycle == null:
		return
	if ring != null:
		ring.set_arc_color(0, cycle.ring_color)
	_conditions.apply(cycle, enemy)
	_current = _conditions.find(cycle)

func _on_condition_ended(condition: Condition) -> void:
	if condition == _current:
		_current = null
		_next_cycle()

func _stop() -> void:
	_stopped = true
	if ring != null:
		ring.queue_free()
		ring = null

func _add_aura() -> void:
	if data.aura == null:
		return
	var aura := data.aura.instantiate() as ParticleEmitter
	if aura == null:
		push_warning("BossComponent: the aura scene's root needs the ParticleEmitter script")
		return
	# Set before it enters the tree, where the emitter builds its material from them
	aura.tint = data.aura_tint
	aura.area_radius = data.aura_radius * data.size_multiplier
	aura.follow_target = enemy
	ParticleEmitter.level_of(enemy).add_child(aura)
	aura.global_position = enemy.global_position + aura.offset

func _add_ring() -> void:
	ring = RING_SCENE.instantiate() as TimerRing
	var arc := TimerRingArc.new()
	arc.inner = data.ring_inner
	arc.outer = data.ring_outer
	arc.min_shown = 0.0
	ring.arcs.assign([arc])
	ring.top_level = true
	enemy.add_child(ring)
	# The quad is 2 m across
	ring.scale = Vector3.ONE * data.ring_radius * data.size_multiplier
