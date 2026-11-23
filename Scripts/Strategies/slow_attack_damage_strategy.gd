class_name SlowAttackDamageStrategy
extends AttackStrategy

## The slower the wielder attacks, the harder each hit lands: damage is multiplied by the time
## between attacks divided by reference_cooldown, clamped. With the defaults the sword (0.55 s)
## stays about the same, the mace and halberd hit up to twice as hard, and the dagger does half.
## Attack speed bonuses shorten the cooldown, so they lower the multiplier. Used by the Straw hat

## Seconds between attacks that gives exactly normal damage
@export var reference_cooldown: float = 0.55
## The lowest and highest the multiplier can be
@export var min_multiplier: float = 0.5
@export var max_multiplier: float = 2.0

func modify_hit_damage(attack: Attack, _target: Node3D, damage: float) -> float:
	if reference_cooldown <= 0.0 or attack.cooldown <= 0.0:
		return damage
	return damage * clampf(attack.cooldown / reference_cooldown, min_multiplier, max_multiplier)
