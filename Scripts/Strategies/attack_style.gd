class_name AttackStyle
extends Resource


@export var style_name: String ## Inspector label

@export var priority: int ## Higher wins when several styles are active

@export var sprite_frames: SpriteFrames ## Optional 2D look

@export var animation: StringName ## Animation inside sprite_frames

@export var loop_reference_speed: float ## Same meaning as the current Attack field

@export var model_scene: PackedScene ## Optional 3D model, root must be Node3D

@export var hide_sprite: bool ## Default true when model_scene is set

@export var model_offset: Vector3 ## Local offset from the attacks center

@export var model_rotation_degrees: Vector3 ## Base rotation before facing

@export var model_scale: float ## Base scale multiplier

@export var fit_to_hitbox: bool ## Scale model with Attack.size

@export var spin_speed: float ## Degrees per second around Y

@export var bob_height: float ## Metres of vertical bob

@export var bob_speed: float ## Bob cycles per second

@export var tint: Color ## Applied to sprite and/or model overlay

@export var trail_scene: PackedScene ## Optional trail added at spawn

@export var trail_offset: Vector3 ## Trail offset from the attack center
