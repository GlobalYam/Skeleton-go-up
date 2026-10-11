class_name WeaponData
extends EquipmentData

## How a weapon attacks. A weapon is an item like any other, with these values on top.
## The attack values are not read yet: the Weapon component still has its own, see docs/stats-plan.md

@export var weapon_scene: PackedScene

@export_group("Attack")
## Damage of one hit, before item effects change it
@export var damage := 1.0
## Width and length of the attack in metres, hitbox and swing alike. A spear is narrow and long
@export var attack_size := Vector2(3.0, 3.0)
## Seconds the attack stays in the level
@export var attack_lifetime := 0.25
## How far in front of the wielder the attack appears
@export var attack_distance := 1.5
## Forward speed the attack adds on top of the wielder's velocity
@export var attack_forward_speed := 1.0
## Seconds before the wielder can attack again
@export var cooldown := 0.4
## Sprite sheet of the swing
@export var swing_texture: Texture2D
## Colour the swing is tinted with, white leaves it as drawn
@export var attack_tint := Color.WHITE
