class_name DashLengthStrategy
extends Strategy

## Increases how far the player's dash travels. The dash keeps its speed, so a longer dash also
## lasts longer, and the player stays invulnerable for the whole dash. Read by PlayerDash when a
## dash starts, so equipping or losing the item takes effect on the next dash.

## Multiplies the normal dash distance. 1 keeps it unchanged
@export var length_multiplier: float = 1.5
## Meters added after the multiplier, for a flat increase
@export var extra_distance: float = 0.0

func apply_to_distance(distance: float) -> float:
	return distance * length_multiplier + extra_distance
