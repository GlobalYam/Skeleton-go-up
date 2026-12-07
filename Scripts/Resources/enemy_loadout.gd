class_name EnemyLoadout
extends Resource

## What a modular enemy (the lil guy) wears and holds, read by its EnemyEquipment node. The items
## are ordinary player items: they look the same as on the player, their effects go on the enemy's
## stats, and the enemy attacks with the weapon (windup_time is for enemies only)

## One of these is picked at random each time the enemy is made. Empty: no hat
@export var hats: Array[EquipmentData] = []
## Drawn in the enemy's hand. Empty: nothing held
@export var weapon: WeaponItemData
## Multiplies the colour of the enemy's whole model. The body is dark, so it mostly shows on the
## cloak. White leaves it as it is
@export var tint := Color.WHITE
## Tints the swing of the weapon this enemy holds, over the weapon's own attack_tint. White keeps
## the weapon's tint, so only set it where a held weapon should keep the enemy attack colour
@export var attack_tint := Color.WHITE
## Wild card: hats and weapon above are ignored. Each enemy gets a random head item and weapon
## from every item in the game that has enemy_allowed on, and a random tint
@export var wild_card := false
