class_name AttackSpriteStrategy
extends AttackStrategy

## Changes how an attack looks when it spawns: plays another SpriteFrames animation. Leaves damage,
## size and timing alone. Used by the Wizard hat: the looping swirl.
## Whether the animation loops and its FPS are set in the SpriteFrames resource, where it can be
## previewed (Resources/AttackSprites/)

@export var sprite_frames: SpriteFrames
@export var animation: StringName = &"default"
## Looping animations: the attack speed in m/s at which the animation plays at its own FPS.
## 0 keeps the attack's (8)
@export var loop_reference_speed := 0.0

func on_spawn(attack: Attack) -> void:
	if sprite_frames != null:
		attack.set_swing_frames(sprite_frames, animation)
	if loop_reference_speed > 0.0:
		attack.loop_reference_speed = loop_reference_speed
