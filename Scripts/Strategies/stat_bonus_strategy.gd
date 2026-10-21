class_name StatBonusStrategy
extends StatStrategy

## Adds a fixed amount to one stat. Every plain item bonus is one of these

## Same names as PlayerStats.STAT_ORDER, add new stats to both
@export_enum("max_health", "move_speed", "attack", "attack_speed", "attack_size",
		"defence", "crit_chance", "crit_multi", "iframes", "life_steal") var stat: String = "max_health"
@export var amount: float = 0.0

func apply(stats: Resource) -> void:
	var key := "bonus_" + stat
	stats.set(key, stats.get(key) + amount)
