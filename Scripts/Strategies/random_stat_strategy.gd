class_name RandomStatStrategy
extends StatStrategy

## A stat change rolled anew for every holder it is given to: one stat from stats, by an amount
## between min_amount and max_amount. Only works where the holder asks for its own copy
## (Strategy.for_instance), as conditions do: "Chaos" from the Luminous Tome

@export var stats: Array[StringName] = [&"strength", &"attack_speed", &"attack_velocity"]
@export var min_amount := -1.0
@export var max_amount := 1.5
## Multiplies the rolled amount per stat, by index in stats: attack_speed is in percent, so 10
@export var scales: Array[float] = [1.0, 10.0, 1.0]

func for_instance() -> Strategy:
	var rolled := StatBonusStrategy.new()
	var usable: Array[int] = []
	for i in stats.size():
		if stats[i] in CharacterStats.stat_names():
			usable.append(i)
	if not usable.is_empty():
		var i: int = usable.pick_random()
		var scale := scales[i] if i < scales.size() else 1.0
		rolled.set(stats[i], snappedf(randf_range(min_amount, max_amount) * scale, 0.1))
	return rolled
