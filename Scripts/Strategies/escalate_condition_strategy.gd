class_name EscalateConditionStrategy
extends TriggerEffectStrategy

## Moves the other one involved one step along a chain of conditions: if it has steps[i], it gets
## steps[i + 1]. Only one step per trigger, the furthest one it qualifies for. The Utility belt:
## Soaked -> Frost -> Bleed -> Curse. The holder is credited, as with apply_to_target.
## The condition, effects and Only-if fields of TriggerEffectStrategy are not used

@export var steps: Array[ConditionData] = []
## Seconds each step lasts when given, by index (the first is never given), 0 for its own duration
@export var step_durations: Array[float] = []

func fire(holder: Character, other: Character) -> void:
	if holder == null or other == null or randf() > chance:
		return
	for i in range(steps.size() - 2, -1, -1):
		if steps[i] != null and steps[i + 1] != null and other.has_condition(steps[i]):
			var length := step_durations[i + 1] if i + 1 < step_durations.size() else 0.0
			other.apply_condition(steps[i + 1], holder, length if length > 0.0 else -1.0)
			return
