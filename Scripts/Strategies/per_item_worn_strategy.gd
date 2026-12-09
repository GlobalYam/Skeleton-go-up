class_name PerItemWornStrategy
extends StatStrategy

## Adds an amount to one stat for every item the holder wears, itself included: the Backpacks.
## Rings and conditions don't count. The count is set on the sheet by StatsComponent (ITEMS_META)

## Meta on a CharacterStats sheet: how many items its holder wears
const ITEMS_META := &"items_worn"

@export var stat: StringName = &"strength"
@export var per_item := 1.0

func apply(stats: CharacterStats) -> void:
	if stat in CharacterStats.stat_names():
		stats.set(stat, float(stats.get(stat)) + per_item * int(stats.get_meta(ITEMS_META, 0)))
