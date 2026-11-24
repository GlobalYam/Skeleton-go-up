class_name AttackGrowOnHitStrategy
extends AttackStrategy

## The attack itself grows every time it hits something: bigger and longer-lived, so an attack
## that hits several enemies gets stronger as it goes. Changes only that one attack, not the player.
## Used by the Belt

## Share of the attack's current size added per hit: 0.05 is 5% bigger
@export var size_growth: float = 0.05
## Seconds added to the attack's lifetime per hit
@export var lifetime_bonus: float = 0.1

func modify_hit_damage(attack: Attack, _target: Node3D, damage: float) -> float:
	attack.size *= 1.0 + size_growth
	attack.lifetime += lifetime_bonus
	return damage
