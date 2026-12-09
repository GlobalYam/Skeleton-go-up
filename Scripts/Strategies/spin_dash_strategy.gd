class_name SpinDashStrategy
extends Strategy
## Turns on the old dash look: the player spins round like a propeller for the whole dash instead of
## playing the dash animation, and faces the dash direction again when it ends. Read by PlayerDash
## when a dash starts. Childhood Joy holds one; untick enabled to switch it off

@export var enabled := true
## Radians a second, 20 as the old dash had (about 3 turns a second)
@export var spin_speed: float = 20.0
