class_name ItemEffect
extends Resource

## One thing an item does. An item lists its effects in ItemData.effects, and whoever has the
## item equipped calls the hooks below at fixed moments. An effect overrides only the hooks it needs.
## Nothing calls these hooks yet, see docs/stats-plan.md

## Changes the owner's own stats, such as max health or move speed.
## Called every time the stats are rebuilt from their base values, so an effect only ever
## adds its change and never has to undo it. Each item exists on its own, so the hook is
## called once per item and in the order the items are equipped
func modify_stats(_stats: Resource) -> void:
	pass

## Changes one attack the owner just made: its damage, size or tint, or by adding nodes to it.
## Called on every new attack, after the weapon has filled in its own values
func modify_attack(_attack: Attack) -> void:
	pass
