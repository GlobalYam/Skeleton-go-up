class_name StatStrategy
extends Strategy

## Changes a stat sheet of whoever holds it, such as max health or move speed.
## Called every time the holder's stats are rebuilt from their base values, so a stat strategy
## only ever adds its change and never has to undo it
func apply(_stats: CharacterStats) -> void:
	pass
