class_name StatMultiplyStrategy
extends StatStrategy

## Multiplies one stat, such as 0.9 move speed for a 10% slow. Applied in the order the holder got
## its strategies, so it multiplies everything added before it. Two of them multiply each other:
## two 0.9 slows are 0.81. Used by the Boots' slow on enemies

@export var stat: StringName = &"move_speed"
@export var multiplier: float = 1.0

func apply(stats: CharacterStats) -> void:
	if stat in CharacterStats.stat_names():
		stats.set(stat, stats.get(stat) * multiplier)
