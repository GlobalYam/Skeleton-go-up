class_name DashCooldownStrategy
extends Strategy
## Changes the time between dashes. Read by PlayerDash when a dash starts, after move speed has
## shortened or lengthened it, so equipment changes count from the next dash

## Multiplies the cooldown. 1 keeps it
@export var multiplier: float = 1.0
## Seconds added after the multiplier, negative for a shorter cooldown
@export var extra_seconds: float = 0.0

func apply_to_cooldown(cooldown: float) -> float:
	return cooldown * multiplier + extra_seconds
