class_name AttackStrategy
extends Strategy

## Changes one attack, when it spawns and when it hits. Held by items and rings like any strategy,
## or by a weapon in its WeaponData. The weapon copies the character's attack strategies, then its
## own, onto every attack it spawns, so an item swapped mid-swing never changes an attack in the air.
## Keeps no state: anything that changes during one attack, such as pierce left, lives on the Attack

## Called once when the attack spawns, after the weapon has filled in its own values.
## Change damage, size, speed or tint, or add nodes to the attack such as particles
func on_spawn(_attack: Attack) -> void:
	pass

## Called for each body the attack hits, before the crit is rolled. Returns the percent chance that
## this hit is a critical hit, 100 for always
func modify_crit_chance(_attack: Attack, _target: Node3D, chance: float) -> float:
	return chance

## Called for each body the attack hits, before damage is dealt. Returns the damage this target
## takes. Crits, bonus damage against a kind of enemy, execute
func modify_hit_damage(_attack: Attack, _target: Node3D, damage: float) -> float:
	return damage
