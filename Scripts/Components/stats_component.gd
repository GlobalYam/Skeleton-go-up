class_name StatsComponent
extends Node

## The stats of a character or prop at runtime: its starting sheet, the strategies it holds, and the
## sheet they add up to. See docs/character-plan.md
## Each strategy is tagged with the source it came from (an item, a ring, the spawner) and a group,
## so a source or a whole group can be removed again. Strategies apply in the order their sources
## were added. Changing the sources does not touch the stats: whoever changes them calls rebuild()
## once it is done, so a swap never shows an in-between value

## Emitted once per rebuild
signal changed

## How long a source lasts: RUN until the run ends (run items, enemy floor scaling), META across
## runs (rings, weapon), CONDITION until its timer runs out (ConditionComponent). Conditions have a group of their
## own because the player's item sync removes every RUN source that is not a worn item
enum Group {
	RUN,
	META,
	CONDITION,
}

## The starting numbers. Shared between everything using the same .tres and never written to
@export var base: CharacterStats
## Stance grows in proportion to max health: an enemy with twice its base max health, from floor
## scaling or items, needs twice the damage to stagger. Turned on by every Enemy (Enemy._ready)
var stance_follows_max_health := false
## base after every held stat strategy ran: what gameplay reads. Rebuilt in place, so a reference
## to it stays valid
var total := CharacterStats.new()

# One entry per source, in the order they were added: {source, group, strategies}
var _entries: Array[Dictionary] = []


func _ready() -> void:
	rebuild()


## How much the strategies add to a stat, for the stat sheet
## Replaces stats.bonus_*
func get_bonus(key: StringName) -> float:
	return float(total.get(key)) - float(base.get(key))


## Adds the strategies of one source after everything already held. A source already held is left as it is
func add_source(source: Variant, strategies: Array[Strategy], group: Group) -> void:
	if has_source(source):
		return
	_entries.append({ "source": source, "group": group, "strategies": strategies.duplicate() })
	_notify_added(source, strategies)


func _notify_added(source: Variant, strategies: Array[Strategy]):
	var holder := get_parent() as Node3D
	if holder == null:
		return
	for strategy in strategies:
		if strategy != null:
			strategy.on_added(holder, source)


## Removes every strategy that came from this source
## (This means one source can not have only some strategies active)
func remove_source(source: Variant) -> void:
	for i in _entries.size():
		if is_same(_entries[i].source, source):
			var entry: Dictionary = _entries[i]
			_entries.remove_at(i)
			_notify_removed(entry.source, entry.strategies)
			return


func _notify_removed(source: Variant, strategies: Array[Strategy]):
	var holder := get_parent() as Node3D
	if holder == null:
		return
	for strategy in strategies:
		if strategy != null:
			strategy.on_removed(holder, source)


## Removes every source in a group, such as every run item when a run ends
func clear_group(group: Group) -> void:
	for source: Variant in get_sources(group):
		remove_source(source)


func has_source(source: Variant) -> bool:
	return _entries.any(
		func(entry: Dictionary) -> bool:
			return is_same(entry.source, source),
	)


## The sources in a group, in the order they were added
func get_sources(group: Group) -> Array:
	return _entries.filter(
		func(entry: Dictionary) -> bool:
			return entry.group == group,
	) \
			.map(
		func(entry: Dictionary) -> Variant:
			return entry.source,
	)


## Every stat strategy held, in order. except_source leaves one source out, for previewing a swap
func get_stat_strategies(except_source: Variant = null) -> Array[StatStrategy]:
	var out: Array[StatStrategy] = []
	for entry in _entries:
		if except_source != null and is_same(entry.source, except_source):
			continue
		out.append_array(stat_strategies_in(entry.strategies))
	return out


## Every strategy held, in order
func get_strategies() -> Array[Strategy]:
	var out: Array[Strategy] = []
	for entry in _entries:
		for strategy in entry.strategies:
			if strategy != null:
				out.append(strategy)
	return out


## Every attack strategy held, in order. A new list on each call, so the weapon can give every
## attack its own copy
func get_attack_strategies() -> Array[AttackStrategy]:
	var out: Array[AttackStrategy] = []
	for entry in _entries:
		for strategy in entry.strategies:
			if strategy is AttackStrategy:
				out.append(strategy)
	return out


## Rebuilds total from base and every held stat strategy, then emits changed once
func rebuild() -> void:
	total.set_meta(PerItemWornStrategy.ITEMS_META, count_items())
	apply_strategies(total, base, get_stat_strategies())
	if stance_follows_max_health and base.max_health > 0.0:
		total.stance *= total.max_health / base.max_health
	changed.emit()


## How many items are worn: sources that are items (the player's InventoryItem, an enemy's ItemData).
## Rings, conditions and floor scaling don't count. For PerItemWornStrategy
func count_items() -> int:
	return _entries.filter(
		func(entry: Dictionary) -> bool:
			return entry.source is InventoryItem or entry.source is ItemData,
	).size()


## Fills sheet with the stats of from, then runs the given stat strategies on it in order.
## Max health is rounded to a whole number at the end: health only exists as whole numbers, and
## percentage strategies such as EnemyScalingStrategy leave fractions.
## Static so the equip preview can work on a sheet of its own
static func apply_strategies(
	sheet: CharacterStats,
	from: CharacterStats,
	strategies: Array[StatStrategy],
) -> void:
	sheet.copy_from(from)
	for strategy in strategies:
		strategy.apply(sheet)
	sheet.max_health = roundf(sheet.max_health)


## The stat strategies in a list of strategies, such as an item's
static func stat_strategies_in(strategies: Array) -> Array[StatStrategy]:
	var out: Array[StatStrategy] = []
	for strategy in strategies:
		if strategy is StatStrategy:
			out.append(strategy)
	return out


## Finds the StatsComponent among a character's direct children, or null if it has none
static func find_on(character: Node) -> StatsComponent:
	for child in character.get_children():
		if child is StatsComponent:
			return child
	return null
