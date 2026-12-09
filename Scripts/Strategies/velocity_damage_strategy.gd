class_name VelocityDamageStrategy
extends AttackStrategy

## Hits harder the faster the attack travels: bonus_damage for every speed_per_bonus metres per
## second of the attack's speed, rounded down. The weapon adds the wielder's movement to every
## attack's velocity, so running at an enemy counts by itself. Tuned so the dagger (3 m/s) swung
## while moving forward at base move speed (10 m/s) gets +1, and standing still gets nothing

## Metres per second of attack speed for each step of bonus damage
@export var speed_per_bonus: float = 12.0
## Damage added per step
@export var bonus_damage: float = 1.0
## Above 0: instead of steps, damage added per metre per second of the attack's speed, such as 0.1
## for 10% of it. The total is rounded to whole damage where all damage arrives
@export var damage_per_speed: float = 0.0

func modify_hit_damage(attack: Attack, _target: Node3D, damage: float) -> float:
	if damage_per_speed > 0.0:
		return damage + attack.velocity.length() * damage_per_speed
	if speed_per_bonus <= 0.0:
		return damage
	return damage + floorf(attack.velocity.length() / speed_per_bonus) * bonus_damage
