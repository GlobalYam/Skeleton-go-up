class_name CashOnHitStrategy
extends AttackStrategy

## Drops coins from everything an attack of the player hits: enemies, pots and the training dummy. The
## dummy can be farmed for cash, which is accepted. A flat number, without the Ring of Greed's
## cash_gain (that is per kill). Used by the Crown

@export var cash_per_hit: int = 1

func modify_hit_damage(attack: Attack, target: Node3D, damage: float) -> float:
	var character := target as Character
	if character != null and attack.get_source() is Player:
		character.drop_coins(cash_per_hit)
	return damage
