class_name BuffComponent
extends Node

## Runs a character's temporary buffs (BuffData): adds each one's strategies to the StatsComponent
## next to it as a source of its own, counts its time down, and removes it when the time is up.
## Stats are rebuilt only when a buff starts or ends, never on the frames between, so a running
## buff costs one subtraction per frame. Processes only while a buff is active.
## Created by Character.apply_buff() the first time a character gets a buff, so no scene needs it

## When a buff starts, once per application
signal buff_applied(buff: BuffData)
## When one application of a buff runs out
signal buff_expired(buff: BuffData)

## One application of a buff. Also the source in the StatsComponent, so every stack is its own
class ActiveBuff:
	var buff: BuffData
	var time_left: float

	func _init(from: BuffData) -> void:
		buff = from
		time_left = from.duration

var _active: Array[ActiveBuff] = []

@onready var stats: StatsComponent = StatsComponent.find_on(get_parent())

func _ready() -> void:
	set_physics_process(not _active.is_empty())

## Starts a new stack of the buff, on top of any already running
func apply(buff: BuffData) -> void:
	if buff == null:
		return
	if stats == null:
		stats = StatsComponent.find_on(get_parent())
	if stats == null:
		push_warning("BuffComponent: %s has no StatsComponent, buff not applied" % get_parent().name)
		return
	var active := ActiveBuff.new(buff)
	_active.append(active)
	stats.add_source(active, buff.strategies, StatsComponent.Group.BUFF)
	stats.rebuild()
	set_physics_process(true)
	buff_applied.emit(buff)

## How many stacks of the buff are running
func count(buff: BuffData) -> int:
	return _active.filter(func(active: ActiveBuff) -> bool: return active.buff == buff).size()

## Seconds left on the stack of the buff that runs out last, 0 if none is running
func time_left(buff: BuffData) -> float:
	var longest := 0.0
	for active in _active:
		if active.buff == buff:
			longest = maxf(longest, active.time_left)
	return longest

## Ends every running buff at once
func clear() -> void:
	if _active.is_empty():
		return
	var ended := _active.duplicate()
	for active in ended:
		stats.remove_source(active)
	_active.clear()
	stats.rebuild()
	set_physics_process(false)
	for active: ActiveBuff in ended:
		buff_expired.emit(active.buff)

func _physics_process(delta: float) -> void:
	var ended: Array[ActiveBuff] = []
	for active in _active:
		active.time_left -= delta
		if active.time_left <= 0.0:
			ended.append(active)
	if ended.is_empty():
		return
	for active in ended:
		_active.erase(active)
		stats.remove_source(active)
	# Once for every buff that ended this frame
	stats.rebuild()
	if _active.is_empty():
		set_physics_process(false)
	for active in ended:
		buff_expired.emit(active.buff)

## Finds the BuffComponent among a character's direct children, or null if it has none
static func find_on(character: Node) -> BuffComponent:
	for child in character.get_children():
		if child is BuffComponent:
			return child
	return null
