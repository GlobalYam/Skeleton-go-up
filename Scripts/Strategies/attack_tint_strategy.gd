class_name AttackTintStrategy
extends AttackStrategy

## Colours the attack's swing, over the weapon's own attack_tint. Visual only. Used by the purple
## knight helmet

@export var tint := Color(0.7, 0.35, 1.0)

func on_spawn(attack: Attack) -> void:
	attack.swing.modulate = tint
