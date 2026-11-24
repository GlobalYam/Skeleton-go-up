class_name EnemyScalingStrategy
extends StatStrategy

## Makes enemies stronger on later floors: adds each amount below once per floor after the first.
## Floor 1 adds nothing. BaseRoom gives every enemy in the room a copy with floors set (see
## BaseRoom._scale_enemy). Flat amounts on purpose: a player having an easy time picks elite rooms,
## which balances the run by itself

## Added to max health per floor
@export var max_health_per_floor: float = 3.0
## Added to damage per floor. Melee hits are weapon damage plus this, see Weapon.attack()
@export var attack_per_floor: float = 1.0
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
	stats.max_health += max_health_per_floor * floors
	stats.attack += attack_per_floor * floors
	stats.attack_speed += attack_speed_per_floor * floors
	stats.attack_velocity += attack_velocity_per_floor * floors
	stats.move_speed += move_speed_per_floor * floors
