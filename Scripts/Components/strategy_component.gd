class_name StrategyComponent
extends Node

## Keeps every strategy that applies to its character. Each one is tagged with the source it came
## from (an item, a ring, the spawner) and a group (&"run" or &"meta"), so a source or a whole group
## can be removed again. Strategies apply in the order their sources were added, see docs/stats-plan.md

signal changed

# One entry per source, in the order they were added: {source, group, strategies}
var _entries: Array[Dictionary] = []

## Adds the strategies of one source after everything already held. A source already held is left as it is
func add_source(source: Variant, strategies: Array[Strategy], group: StringName) -> void:
	if has_source(source):
		return
	_entries.append({"source": source, "group": group, "strategies": strategies.duplicate()})
	changed.emit()

## Removes every strategy that came from this source
func remove_source(source: Variant) -> void:
	for i in _entries.size():
		if is_same(_entries[i].source, source):
			_entries.remove_at(i)
			changed.emit()
			return

## Removes every source in a group, such as every run item when a run ends
func clear_group(group: StringName) -> void:
	var before := _entries.size()
	_entries = _entries.filter(func(entry: Dictionary) -> bool: return entry.group != group)
	if _entries.size() != before:
		changed.emit()

func has_source(source: Variant) -> bool:
	return _entries.any(func(entry: Dictionary) -> bool: return is_same(entry.source, source))

## The sources in a group, in the order they were added
func get_sources(group: StringName) -> Array:
	return _entries.filter(func(entry: Dictionary) -> bool: return entry.group == group) \
		.map(func(entry: Dictionary) -> Variant: return entry.source)

## Every stat strategy held, in order. except_source leaves one source out, for previewing a swap
func get_stat_strategies(except_source: Variant = null) -> Array[StatStrategy]:
	var out: Array[StatStrategy] = []
	for entry in _entries:
		if except_source != null and is_same(entry.source, except_source):
			continue
		out.append_array(stat_strategies_in(entry.strategies))
	return out

## Sets every bonus_* on stats to zero, then runs each held stat strategy in order
func rebuild_stats(stats: Resource) -> void:
	apply_stats(stats, get_stat_strategies())

## Sets every bonus_* on stats to zero, then runs the given stat strategies in order.
## Static so the equip preview can work on a scratch copy of the stats
static func apply_stats(stats: Resource, strategies: Array[StatStrategy]) -> void:
	for property in stats.get_property_list():
		if String(property.name).begins_with("bonus_"):
			stats.set(property.name, 0)
	for strategy in strategies:
		strategy.apply(stats)
	stats.emit_changed()

## The stat strategies in a list of strategies, such as an item's
static func stat_strategies_in(strategies: Array) -> Array[StatStrategy]:
	var out: Array[StatStrategy] = []
	for strategy in strategies:
		if strategy is StatStrategy:
			out.append(strategy)
	return out

## Finds the StrategyComponent among a character's direct children, or null if it has none
static func find_on(character: Node) -> StrategyComponent:
	for child in character.get_children():
		if child is StrategyComponent:
			return child
	return null
