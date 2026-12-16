class_name ConditionComponent
extends Node

## Runs the conditions (ConditionData) a character has: holds each one's strategies in the
## StatsComponent as a source of its own, passes its time, runs its ticks, and when the time is up
## runs its on_expire and then starts it over (if something keeps it) or takes it off.
## Stats are rebuilt only when a condition starts or ends, and it processes only while there is one.
## Created by Character the first time a character gets a condition, so no scene needs it.
## Everything is cleared when the character dies. See docs/conditions.md

## When a condition starts. Not when it is refreshed or kept going
signal condition_applied(condition: Condition)
## When a condition ends, also when it is cleared
signal condition_ended(condition: Condition)

var _active: Array[Condition] = []
# Whether time is passing right now, so effects that count down wait for the next frame
var _passing_time := false
# Count downs for the next physics frame, each [seconds, only: ConditionData or null]
var _waiting_count_downs: Array = []

@onready var character: Character = get_parent()
@onready var stats: StatsComponent = StatsComponent.find_on(character)
@onready var health: HealthComponent = HealthComponent.find_on(character)

func _ready() -> void:
	set_physics_process(false)
	if health != null:
		health.died.connect(_on_died)

## Every condition running, oldest first
func get_active() -> Array[Condition]:
	return _active.duplicate()

## Gives the character a condition, lasting length seconds (below 0: the data's own duration).
## One of the same name already running is handled by its stacking: a refresh starts it over at
## the new length, or at the time it has left if that is longer
func apply(data: ConditionData, applier: Character = null, length := -1.0) -> void:
	if data == null or (health != null and health.is_dead()):
		return
	var running := find(data)
	if running != null and data.stacking != ConditionData.Stacking.STACK:
		if data.stacking == ConditionData.Stacking.REFRESH:
			var new_length := data.duration if length < 0.0 else length
			running.base_duration = maxf(new_length, running.get_time_left())
			running.restart()
		return
	var condition := Condition.new(data, applier, length)
	_active.append(condition)
	set_physics_process(true)
	if not data.strategies.is_empty():
		var own: Array[Strategy] = []
		for strategy in data.strategies:
			if strategy != null:
				own.append(strategy.for_instance())
		stats.add_source(condition, own, StatsComponent.Group.CONDITION)
		stats.rebuild()
	_show_visual(condition)
	condition_applied.emit(condition)

## Starts a condition that something the character holds keeps going, unless it is already running
func start_kept(data: ConditionData) -> void:
	if find(data) == null and is_kept(data):
		apply(data, character)

## Whether anything the character holds keeps this condition going
func is_kept(data: ConditionData) -> bool:
	return stats.get_strategies().any(
		func(strategy: Strategy) -> bool: return strategy.keeps_condition(data))

## The oldest running condition that counts as the same one, null if there is none
func find(data: ConditionData) -> Condition:
	for condition in _active:
		if condition.data.is_same_condition(data):
			return condition
	return null

## How many of the condition are running
func count(data: ConditionData) -> int:
	return _active.filter(
		func(condition: Condition) -> bool: return condition.data.is_same_condition(data)).size()

## Passes time for every condition at once, running every tick on the way. A condition that expires
## loses what is left over. With only, just the conditions that count as the same as it. Called from
## a condition's own effect it waits for the next physics frame, so conditions that count each other
## down can't do so endlessly
func count_down(seconds: float, only: ConditionData = null) -> void:
	if seconds <= 0.0 or _active.is_empty():
		return
	if _passing_time:
		_waiting_count_downs.append([seconds, only])
	else:
		_pass_time(seconds, only)

## Makes every condition last longer, except a boss's attack cycles (CycleData): the Staff's hit
## extends its target's conditions, and stretching the cycles held the boss's attacks back
func extend(seconds: float) -> void:
	if seconds <= 0.0:
		return
	for condition in _active:
		if condition.data is CycleData:
			continue
		condition.duration += seconds

## Runs every condition's on_death once per name, then ends them all
func _on_died() -> void:
	var done: Array[ConditionData] = []
	for condition in get_active():
		if condition.data.on_death.is_empty() \
				or done.any(func(data: ConditionData) -> bool: return data.is_same_condition(condition.data)):
			continue
		done.append(condition.data)
		for effect in condition.data.on_death:
			if effect != null:
				effect.run(character, condition)
	clear()

## Ends every condition at once, without running on_expire
func clear() -> void:
	_waiting_count_downs.clear()
	for condition in get_active():
		_remove(condition)
	stats.rebuild()

func _physics_process(delta: float) -> void:
	var waiting := _waiting_count_downs
	_waiting_count_downs = []
	_pass_time(delta)
	for count_down_now: Array in waiting:
		_pass_time(count_down_now[0], count_down_now[1])

func _pass_time(seconds: float, only: ConditionData = null) -> void:
	_passing_time = true
	var rebuild := false
	# A copy: effects can add conditions, which start next time, or clear them all
	for condition in get_active():
		if condition.ended or (only != null and not condition.data.is_same_condition(only)):
			continue
		condition.elapsed += seconds
		while not condition.ended and condition.is_tick_due():
			condition.ticks += 1
			_run(condition.data.on_tick, condition)
		if condition.ended or not condition.is_up():
			continue
		_run(condition.data.on_expire, condition)
		if condition.ended:
			continue
		if is_kept(condition.data):
			condition.restart()
		else:
			_remove(condition)
			rebuild = true
	_passing_time = false
	if rebuild:
		stats.rebuild()

func _run(effects: Array[ConditionEffect], condition: Condition) -> void:
	for effect in effects:
		# An effect can kill the holder, which ends every condition
		if effect != null and not condition.ended:
			effect.run(character, condition)

## Whether a running condition stops all damage (ConditionData.blocks_damage)
func blocks_damage() -> bool:
	for condition in _active:
		if condition.data.blocks_damage:
			return true
	return false

func _show_visual(condition: Condition) -> void:
	if condition.data.visual == null:
		return
	var node := condition.data.visual.instantiate()
	condition.visual = node as Node3D
	if condition.visual == null:
		push_warning("ConditionData: the visual's root is not a Node3D")
		node.free()
		return
	var emitter := node as ParticleEmitter
	if condition.data.visual_fits_body and emitter != null:
		emitter.area_radius = character.area_radius
	character.add_child(condition.visual)
	if condition.data.visual_fits_body:
		condition.visual.global_position = character.get_visual_center()

func _remove(condition: Condition) -> void:
	condition.ended = true
	_active.erase(condition)
	if not condition.data.strategies.is_empty():
		stats.remove_source(condition)
	if is_instance_valid(condition.visual):
		condition.visual.queue_free()
	if _active.is_empty():
		set_physics_process(false)
	condition_ended.emit(condition)

## Finds the ConditionComponent among a character's direct children, or null if it has none
static func find_on(node: Node) -> ConditionComponent:
	for child in node.get_children():
		if child is ConditionComponent:
			return child
	return null
