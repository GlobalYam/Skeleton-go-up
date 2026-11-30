class_name KeepConditionStrategy
extends Strategy

## Gives the holder a condition and keeps it going: every time it expires it starts over, for as
## long as anything the holder has keeps a condition of that name. Once nothing does, it runs out
## one last time. Used for auras, such as the Stinky Shirt's

@export var condition: ConditionData

func on_added(character: Node3D, _source: Variant) -> void:
	var holder := character as Character
	if holder != null and condition != null:
		# Deferred: strategies are added in the middle of an equipment change
		holder.start_kept_condition.call_deferred(condition)

func keeps_condition(data: Resource) -> bool:
	return condition != null and condition.is_same_condition(data as ConditionData)
