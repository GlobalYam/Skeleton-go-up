class_name AttackStyleStrategy
extends AttackStrategy

## Applies one AttackStyle to the attack. Style is visual only
@export var style: AttackStyle

func on_spawn(attack: Attack) -> void:
	attack.apply_style(style)
