class_name CashOnHitStrategy
extends AttackStrategy

## Pays the player cash for every enemy an attack hits. Only enemies count, so the hub's training
## dummy and breakable props can't be farmed for cash. Paid flat, without the Ring of Greed's
## cash_gain (that is per kill). Used by the Crown

@export var cash_per_hit: int = 1

func modify_hit_damage(attack: Attack, target: Node3D, damage: float) -> float:
	var player := attack.get_source() as Player
	if target is Enemy and player != null:
		player.add_cash(cash_per_hit)
	return damage
