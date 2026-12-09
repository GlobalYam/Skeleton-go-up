class_name StanceDamageStrategy
extends AttackStrategy
## Every hit counts this much more towards staggering what it hits, on top of its damage, such as
## the Fez's +5. See CharacterStats.stance and HealthComponent.take_damage()

@export var stance_damage: float = 5.0

func on_spawn(attack: Attack) -> void:
	attack.stance_bonus += stance_damage
