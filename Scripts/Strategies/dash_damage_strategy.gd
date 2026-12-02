class_name DashDamageStrategy
extends Strategy

## Deals damage to enemies the player overlaps while dashing. Each enemy is hit once per dash.
## Read by PlayerDash when a dash starts, so equipment changes take effect on the next dash.
## By default this uses the player's weapon damage.

## Multiplies the player's weapon damage. 1 keeps it unchanged
@export var damage_multiplier: float = 1.0
## Fixed damage. A value above 0 overrides the player's damage and the multiplier
@export var static_damage: float = 0.0

func apply_damage(base_damage: float) -> float:
	if static_damage > 0.0:
		return static_damage
	return base_damage * damage_multiplier
