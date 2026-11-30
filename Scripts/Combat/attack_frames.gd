class_name AttackFrames
extends SpriteFrames

## An attack animation that does not fill its frames. Attach to a SpriteFrames resource in
## Resources/AttackSprites/ to make the hitbox fit what is drawn. Plain SpriteFrames count as full

## How much of a frame's width the drawing fills: 0.57 for 32 pixels drawn in a 56 pixel frame.
## The hitbox of an attack using it is this much of the attack's size
@export_range(0.05, 1.0, 0.01) var hitbox_scale := 1.0

## The hitbox_scale of any frames, 1 for plain SpriteFrames or none
static func scale_of(frames: SpriteFrames) -> float:
	var attack_frames := frames as AttackFrames
	return attack_frames.hitbox_scale if attack_frames != null else 1.0
