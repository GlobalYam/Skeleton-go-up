class_name EnemyScalingStrategy
extends StatStrategy

## Makes enemies stronger on later floors: adds each amount below once per floor after the first.
## Floor 1 adds nothing. BaseRoom gives every enemy in the room a copy with floors set (see
## BaseRoom._scale_enemy). Health and damage grow by a percentage of the enemy's own, so a strong
## enemy stays clearly stronger than a weak one on every floor. Health and damage compound: each floor
## multiplies the last one's, so 3 floors of 25 % is x1.95 (changed 2026-12-16: adding them up made
## late floors feel the same). The boss uses its own copy (BaseRoom.boss_scaling). Added last, so it
## also multiplies an enemy's item bonuses

## Percent more max health per floor, compounding
@export var max_health_percent_per_floor: float = 40.0
## Percent more damage per floor, compounding, through the damage_percent stat
@export var damage_percent_per_floor: float = 30.0
## Percent attack speed added per floor. Shortens the weapon cooldown, not the stationary
## gargoyle's (it uses its recovery_time)
@export var attack_speed_per_floor: float = 5.0
## Metres per second added to the attack's travel per floor, which also lengthens melee reach
@export var attack_velocity_per_floor: float = 0.5
## Added to move speed per floor
@export var move_speed_per_floor: float = 0.25

## Floors after the first, set on the copy each enemy gets
var floors: int = 0

func apply(stats: CharacterStats) -> void:
	if floors <= 0:
		return
	stats.max_health *= pow(1.0 + max_health_percent_per_floor / 100.0, floors)
	stats.damage_percent += (pow(1.0 + damage_percent_per_floor / 100.0, floors) - 1.0) * 100.0
	stats.attack_speed += attack_speed_per_floor * floors
	stats.attack_velocity += attack_velocity_per_floor * floors
	stats.move_speed += move_speed_per_floor * floors
