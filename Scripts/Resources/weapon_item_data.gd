class_name WeaponItemData
extends EquipmentData

## A main hand item: the only kind of item the Hand slot accepts. While held, its weapon replaces
## the character's innate attack (see Weapon.innate). Other held items, such as the Bottle, are
## plain EquipmentData for the OFF_HAND slot and never touch attacks. See docs/combat.md

## The weapon this item attacks with
@export var weapon: WeaponData
