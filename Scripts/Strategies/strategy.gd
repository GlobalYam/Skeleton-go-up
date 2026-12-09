class_name Strategy
extends Resource

## One small thing an item, ring or condition does to whoever holds it, in the style of Bitlytic's
## Strategy-GDScript. A character keeps its strategies in its StatsComponent, see docs/stats-plan.md
## A strategy keeps no state of its own: one .tres is shared by everything that uses it


func on_added(_character: Node3D, _source: Variant) -> void:
	pass


func on_removed(_character: Node3D, _source: Variant) -> void:
	pass


## Whether this strategy keeps the holder's condition going when it expires, see KeepConditionStrategy.
## Takes a ConditionData, typed Resource on purpose: naming it here would tie every item to Character
## and its autoloads, a class cycle that stops the game from compiling
func keeps_condition(_data: Resource) -> bool:
	return false

## The strategy one holder gets: itself, as strategies keep no state. One that rolls something per
## holder, such as RandomStatStrategy, returns a new copy. Asked by ConditionComponent
func for_instance() -> Strategy:
	return self
