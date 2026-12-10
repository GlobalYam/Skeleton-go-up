class_name AttackShapeStrategy
extends AttackStrategy

## Changes an attack's lifetime and size when it spawns. Used by the Wizard hat: five times the
## lifetime, at the dagger's size

## Multiplies the attack's lifetime. 1 keeps it
@export var lifetime_multiplier: float = 1.0
## Seconds added to the lifetime after the multiplier
@export var lifetime_bonus: float = 0.0
## Sets the attack's width and length in metres, whatever the weapon. Zero keeps the weapon's size
@export var size := Vector2.ZERO

func on_spawn(attack: Attack) -> void:
	# Never gone at once: a negative bonus (from "Chaos") can only shorten it this far
	attack.lifetime = maxf(attack.lifetime * lifetime_multiplier + lifetime_bonus, 0.05)
	if not size.is_zero_approx():
		attack.size = size
