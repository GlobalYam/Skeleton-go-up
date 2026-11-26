class_name Strategy
extends Resource

## One small thing an item, ring or buff does to whoever holds it, in the style of Bitlytic's
## Strategy-GDScript. A character keeps its strategies in its StatsComponent, see docs/stats-plan.md
## A strategy keeps no state of its own: one .tres is shared by everything that uses it


func on_added(_character: Node3D, _source: Variant) -> void:
	pass


func on_removed(_character: Node3D, _source: Variant) -> void:
	pass
