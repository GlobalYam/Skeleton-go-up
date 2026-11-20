class_name StatRollRange
extends Resource

@export var stat: StringName = &"max_health"

@export var min_value: float = 1.0
@export var max_value: float = 10.0

## 1 for whole numbers, 0.5 for half steps. Never 0; the roller clamps it.
@export var step: float = 1.0

@export var distribution: Curve

func roll(rng: RandomNumberGenerator) -> float:
	var lo := minf(min_value, max_value)
	var hi := maxf(min_value, max_value)
	var safe_step := maxf(step, 0.001)
	var steps := maxi(0, floori((hi - lo) / safe_step))
	
	var t := rng.randf()
	if distribution != null:
		t = clampf(distribution.sample(t), 0.0, 1.0)
	
	var index := clampi(roundi(t * float(steps)), 0.0, steps)
	return clampf(snappedf(lo + float(index) * safe_step, 0.001), lo, hi)

func describe() -> String:
	var label := CharacterStats.get_stat_label(stat)
	return "%s %s..%s" % [label, _number(min_value), _number(max_value)]

func _number(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) else "%.1f" % value
