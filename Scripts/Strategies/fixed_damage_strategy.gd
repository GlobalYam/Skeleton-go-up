class_name FixedDamageStrategy
extends AttackStrategy

## Pins every hit to a fixed damage, whatever the weapon's base damage, the character's attack or
## strength bonus, stat rolls or any other strategy that ran before it would make it. Critical
## hits still deal critical damage. Used by the Broken Sword, which deals 1 and only 1 from upgrades.
## Put it last in a weapon's strategies: a strategy after it can still add damage

## Damage of a normal hit
@export var damage := 1.0
## What a critical hit is multiplied by, matching Attack.on_hit's 2x
@export var crit_multiplier := 2.0

func on_spawn(attack: Attack) -> void:
	attack.damage = damage

func modify_hit_damage(attack: Attack, _target: Node3D, _damage: float) -> float:
	return damage * (crit_multiplier if attack.is_crit_hit else 1.0)
