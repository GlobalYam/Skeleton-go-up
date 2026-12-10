class_name ConditionEffect
extends Resource

## One thing a condition does when it ticks or expires. Keeps no state: anything that changes
## belongs on the Condition. See docs/conditions.md

func run(_holder: Character, _condition: Condition) -> void:
	pass

## Run from an item trigger on the other one involved (TriggerEffectStrategy.effects_on_other):
## the one hit, killed or who hurt. by is the item's holder. Runs run(other) unless an effect needs
## to know who it came from, such as the Reverberation-blade's wave
func run_on_other(other: Character, _by: Character) -> void:
	run(other, null)
